defmodule BackendWeb.LiveAngularSocket do
  use Phoenix.Socket

  require Logger

  alias Phoenix.LiveAngular.Context
  alias Backend.Accounts

  channel("la:*", Phoenix.LiveAngular.Channel)

  @impl true
  def connect(_params, socket, %{session: session}) do
    case authenticated_user(session) do
      {:ok, user_id} ->
        case Backend.LiveAngular.registry() do
          {:ok, registry} ->
            Logger.info("LiveAngular socket connected", user_id: user_id)

            {:ok,
             socket
             |> Phoenix.Socket.assign(:live_angular_registry, registry)
             |> Phoenix.Socket.assign(:live_angular_context, Context.new(%{user_id: user_id}))}

          {:error, reason} ->
            Logger.error(
              "LiveAngular socket refused: registry unavailable reason=#{inspect(reason)}"
            )

            :error
        end

      {:error, reason} ->
        Logger.warning(
          "LiveAngular socket refused: authentication failed " <>
            "reason=#{inspect(reason)} session_keys=#{inspect(session_keys(session))}"
        )

        :error
    end
  end

  def connect(_params, _socket, connect_info) do
    Logger.warning(
      "LiveAngular socket refused: session connect_info missing " <>
        "connect_info_keys=#{inspect(keys(connect_info))}"
    )

    :error
  end

  @impl true
  def id(%Phoenix.Socket{assigns: %{live_angular_context: %Context{data: %{user_id: user_id}}}}),
    do: "live-angular:user:#{user_id}"

  def id(_socket), do: nil

  defp authenticated_user(session) when is_map(session) do
    case Map.get(session, :user_id) || Map.get(session, "user_id") do
      user_id when is_integer(user_id) ->
        if Accounts.get_user(user_id), do: {:ok, user_id}, else: {:error, :unknown_user}

      _ ->
        {:error, :missing_or_invalid_user_id}
    end
  end

  defp authenticated_user(_), do: {:error, :invalid_session}

  defp session_keys(session) when is_map(session), do: keys(session)
  defp session_keys(_session), do: []

  defp keys(value) when is_map(value) do
    value
    |> Map.keys()
    |> Enum.map(&to_string/1)
    |> Enum.sort()
  end

  defp keys(_value), do: []
end
