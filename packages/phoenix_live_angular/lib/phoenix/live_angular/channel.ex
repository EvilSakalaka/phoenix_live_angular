defmodule Phoenix.LiveAngular.Channel do
  @moduledoc """
  Generic Phoenix Channel runtime for one LiveAngular view process.

  The host Phoenix socket must assign `:live_angular_registry` and a trusted
  `%Phoenix.LiveAngular.Context{}` under `:live_angular_context` before join.
  """

  use Phoenix.Channel

  alias Phoenix.LiveAngular.{Context, Limits, Protocol, Registry, Socket, State}

  @impl true
  def join(topic, payload, transport_socket) do
    with {:ok, %{view_key: view_key}} <- Protocol.validate_topic(topic),
         {:ok, join_payload} <- Protocol.validate_join(payload),
         {:ok, registry} <- registry_from(transport_socket),
         {:ok, limits} <- registry_limits(registry),
         :ok <- Limits.check_payload(payload, limits),
         {:ok, context} <- context_from(transport_socket),
         {:ok, view_module} <- Registry.fetch(registry, view_key),
         :ok <- Registry.authorize_join(registry, view_key, join_payload, context),
         {:ok, view_socket} <- mount(view_module, view_key, join_payload, context),
         {:ok, state} <- public_state(view_socket, limits) do
      reply = snapshot(view_socket, state)

      {:ok, reply, put_runtime_assigns(transport_socket, view_module, view_socket)}
    else
      {:error, reason} -> {:error, client_error(reason)}
    end
  end

  @impl true
  def handle_in("la:event", payload, transport_socket) do
    with {:ok, event} <- Protocol.validate_event(payload),
         {:ok, registry} <- registry_from(transport_socket),
         {:ok, limits} <- registry_limits(registry),
         :ok <- Limits.check_payload(payload, limits),
         {:ok, rate_state} <- consume_event(limits, transport_socket),
         {:ok, context} <- context_from(transport_socket),
         {:ok, view_module} <- runtime_module(transport_socket),
         {:ok, view_socket} <- runtime_view_socket(transport_socket),
         :ok <-
           Registry.authorize_event(
             registry,
             view_socket.view_id,
             event["name"],
             event["payload"],
             view_socket,
             context
           ),
         {:ok, callback_result} <- invoke_event(view_module, event, view_socket),
         {:ok, committed_socket, changed?} <- commit_callback(view_socket, callback_result.socket),
         {:ok, _state} <- public_state(committed_socket, limits),
         {:ok, reply_result} <- validate_reply_result(callback_result.result) do
      transport_socket = put_runtime_assigns(transport_socket, view_module, committed_socket)
      transport_socket = put_rate_state(transport_socket, rate_state)
      transport_socket = maybe_push_snapshot(transport_socket, committed_socket, changed?)
      reply = event_reply(event["id"], committed_socket, reply_result)
      {:reply, {:ok, reply}, transport_socket}
    else
      {:error, reason} -> {:reply, {:error, client_error(reason)}, transport_socket}
    end
  end

  def handle_in("la:resync", payload, transport_socket) do
    with {:ok, resync} <- Protocol.validate_resync(payload),
         {:ok, registry} <- registry_from(transport_socket),
         {:ok, limits} <- registry_limits(registry),
         :ok <- Limits.check_payload(payload, limits),
         {:ok, rate_state} <- consume_event(limits, transport_socket),
         {:ok, view_socket} <- runtime_view_socket(transport_socket),
         :ok <- validate_epoch(resync.epoch, view_socket.epoch),
         {:ok, state} <- public_state(view_socket, limits) do
      reply = snapshot(view_socket, state)
      {:reply, {:ok, reply}, put_rate_state(transport_socket, rate_state)}
    else
      {:error, reason} -> {:reply, {:error, client_error(reason)}, transport_socket}
    end
  end

  def handle_in(_event, _payload, transport_socket),
    do: {:reply, {:error, client_error(:unknown_event)}, transport_socket}

  @impl true
  def handle_info(message, transport_socket) do
    with {:ok, view_module} <- runtime_module(transport_socket),
         {:ok, view_socket} <- runtime_view_socket(transport_socket),
         {:ok, registry} <- registry_from(transport_socket),
         {:ok, limits} <- registry_limits(registry),
         {:ok, callback_result} <- invoke_info(view_module, message, view_socket),
         {:ok, committed_socket, changed?} <- commit_callback(view_socket, callback_result.socket),
         {:ok, _state} <- public_state(committed_socket, limits),
         {:ok, info_result} <- validate_reply_result(callback_result.result) do
      transport_socket = put_runtime_assigns(transport_socket, view_module, committed_socket)

      transport_socket =
        maybe_push_info_result(transport_socket, info_result, callback_result.reply?)

      transport_socket = maybe_push_snapshot(transport_socket, committed_socket, changed?)
      {:noreply, transport_socket}
    else
      {:error, :not_joined} -> {:noreply, transport_socket}
      {:error, _reason} -> {:stop, :shutdown, transport_socket}
    end
  end

  @impl true
  def terminate(reason, transport_socket) do
    with {:ok, view_module} <- runtime_module(transport_socket),
         {:ok, view_socket} <- runtime_view_socket(transport_socket) do
      safe_terminate(view_module, reason, view_socket)
    else
      _ -> :ok
    end

    :ok
  end

  defp mount(view_module, view_key, params, %Context{} = context) when is_map(params) do
    view_socket = %Socket{view_id: view_key, epoch: epoch(), context: context}

    case safe_mount(view_module, params, context, view_socket) do
      {:ok, %Socket{} = mounted} ->
        {:ok,
         %{mounted | view_id: view_key, epoch: view_socket.epoch, version: 0, context: context}}

      {:ok, _} ->
        {:error, :invalid_callback_return}

      {:error, _} ->
        {:error, :mount_failed}
    end
  end

  defp safe_mount(view_module, params, context, view_socket) do
    view_module.mount(params, context, view_socket)
  rescue
    _ -> {:error, :mount_failed}
  catch
    _, _ -> {:error, :mount_failed}
  end

  defp invoke_event(view_module, %{"name" => name, "payload" => payload}, view_socket) do
    result =
      try do
        view_module.handle_event(name, payload, view_socket)
      rescue
        _ -> {:error, :callback_failed}
      catch
        _, _ -> {:error, :callback_failed}
      end

    case result do
      {:noreply, %Socket{} = socket} ->
        {:ok, %{result: %{}, socket: socket, reply?: false}}

      {:reply, reply, %Socket{} = socket} when is_map(reply) ->
        {:ok, %{result: reply, socket: socket, reply?: true}}

      {:error, reason} ->
        {:error, reason}

      _ ->
        {:error, :invalid_callback_return}
    end
  end

  defp invoke_info(view_module, message, view_socket) do
    result =
      if function_exported?(view_module, :handle_info, 2) do
        try do
          view_module.handle_info(message, view_socket)
        rescue
          _ -> {:error, :callback_failed}
        catch
          _, _ -> {:error, :callback_failed}
        end
      else
        {:noreply, view_socket}
      end

    case result do
      {:noreply, %Socket{} = socket} ->
        {:ok, %{result: %{}, socket: socket, reply?: false}}

      {:reply, reply, %Socket{} = socket} when is_map(reply) ->
        {:ok, %{result: reply, socket: socket, reply?: true}}

      {:error, reason} ->
        {:error, reason}

      _ ->
        {:error, :invalid_callback_return}
    end
  end

  defp safe_terminate(view_module, reason, view_socket) do
    if function_exported?(view_module, :terminate, 2) do
      try do
        view_module.terminate(reason, view_socket)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end
    else
      :ok
    end
  end

  defp commit_callback(%Socket{} = current, %Socket{} = callback_socket) do
    candidate = %{
      callback_socket
      | view_id: current.view_id,
        epoch: current.epoch,
        version: current.version,
        context: current.context
    }

    case State.commit(current, candidate.public) do
      {:ok, committed} ->
        {:ok, %{committed | private: candidate.private}, committed.public != current.public}

      {:error, _} = error ->
        error
    end
  end

  defp validate_reply_result(reply) do
    case State.validate(reply) do
      {:ok, normalized} when is_map(normalized) -> {:ok, normalized}
      _ -> {:error, :invalid_reply}
    end
  end

  defp maybe_push_snapshot(transport_socket, _view_socket, false), do: transport_socket

  defp maybe_push_snapshot(transport_socket, view_socket, true) do
    {:ok, state} = State.snapshot(view_socket)
    :ok = push(transport_socket, "la:snapshot", snapshot(view_socket, state))
    transport_socket
  end

  defp maybe_push_info_result(transport_socket, _result, false), do: transport_socket

  defp maybe_push_info_result(transport_socket, result, true) do
    :ok = push(transport_socket, "la:effect", %{"name" => "handle_info", "payload" => result})
    transport_socket
  end

  defp snapshot(%Socket{} = view_socket, state) do
    %{
      "protocol" => Protocol.version(),
      "epoch" => view_socket.epoch,
      "version" => view_socket.version,
      "state" => state
    }
  end

  defp event_reply(id, view_socket, result) do
    %{
      "id" => id,
      "epoch" => view_socket.epoch,
      "version" => view_socket.version,
      "result" => result
    }
  end

  defp put_runtime_assigns(transport_socket, view_module, view_socket) do
    transport_socket
    |> Phoenix.Socket.assign(:live_angular_view_module, view_module)
    |> Phoenix.Socket.assign(:live_angular_view_socket, view_socket)
  end

  defp put_rate_state(transport_socket, rate_state),
    do: Phoenix.Socket.assign(transport_socket, :live_angular_rate_state, rate_state)

  defp consume_event(limits, %Phoenix.Socket{assigns: assigns}) do
    Limits.consume_event(limits, Map.get(assigns, :live_angular_rate_state))
  end

  defp registry_limits(%Registry{limits: %Limits{} = limits}), do: {:ok, limits}
  defp registry_limits(%Registry{}), do: {:error, :invalid_limits}

  defp public_state(view_socket, limits) do
    with {:ok, state} <- State.snapshot(view_socket),
         :ok <- Limits.check_public_state(state, limits) do
      {:ok, state}
    end
  end

  defp validate_epoch(nil, _current), do: :ok
  defp validate_epoch(epoch, epoch), do: :ok
  defp validate_epoch(_requested, _current), do: {:error, :stale_epoch}

  defp registry_from(%Phoenix.Socket{assigns: assigns}) do
    case Map.get(assigns, :live_angular_registry) do
      %Registry{} = registry -> {:ok, registry}
      _ -> {:error, :missing_registry}
    end
  end

  defp context_from(%Phoenix.Socket{assigns: assigns}) do
    case Map.get(assigns, :live_angular_context) do
      %Context{} = context -> {:ok, context}
      _ -> {:error, :missing_context}
    end
  end

  defp runtime_module(%Phoenix.Socket{assigns: %{live_angular_view_module: module}})
       when is_atom(module),
       do: {:ok, module}

  defp runtime_module(_), do: {:error, :not_joined}

  defp runtime_view_socket(%Phoenix.Socket{
         assigns: %{live_angular_view_socket: %Socket{} = socket}
       }),
       do: {:ok, socket}

  defp runtime_view_socket(_), do: {:error, :not_joined}

  defp epoch, do: "epoch-" <> Integer.to_string(System.unique_integer([:positive]))

  defp client_error(:unauthorized), do: %{code: "unauthorized"}
  defp client_error(:unknown_view), do: %{code: "unknown_view"}
  defp client_error(:unsupported_protocol), do: %{code: "unsupported_protocol"}
  defp client_error(:invalid_payload), do: %{code: "invalid_payload"}
  defp client_error(:invalid_event), do: %{code: "invalid_payload"}
  defp client_error(:invalid_join), do: %{code: "invalid_payload"}
  defp client_error(:invalid_params), do: %{code: "invalid_payload"}
  defp client_error(:invalid_callback_return), do: %{code: "internal_error"}
  defp client_error(:mount_failed), do: %{code: "internal_error"}
  defp client_error(:callback_failed), do: %{code: "internal_error"}
  defp client_error(:invalid_reply), do: %{code: "internal_error"}
  defp client_error(:not_joined), do: %{code: "internal_error"}
  defp client_error(:invalid_resync), do: %{code: "invalid_payload"}
  defp client_error(:invalid_epoch), do: %{code: "invalid_payload"}
  defp client_error(:stale_epoch), do: %{code: "stale_epoch"}
  defp client_error(:payload_too_large), do: %{code: "payload_too_large"}
  defp client_error(:state_too_large), do: %{code: "state_too_large"}
  defp client_error(:rate_limited), do: %{code: "rate_limited"}
  defp client_error(_), do: %{code: "internal_error"}
end
