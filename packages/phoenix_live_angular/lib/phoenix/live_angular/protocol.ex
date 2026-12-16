defmodule Phoenix.LiveAngular.Protocol do
  @moduledoc """
  Validation for client-controlled LiveAngular v1 protocol data.
  """

  @protocol_version 1
  @max_view_key_length 100
  @max_instance_id_length 100
  @max_event_name_length 100
  @max_request_id_length 128
  @max_topic_length 255
  @max_depth 20
  @unsafe_keys ["__proto__", "constructor", "prototype"]

  @spec version() :: pos_integer()
  def version, do: @protocol_version

  @spec validate_join(term()) :: {:ok, map()} | {:error, atom()}
  def validate_join(%{"protocol" => @protocol_version, "params" => params}) when is_map(params) do
    if valid_client_value?(params, 0), do: {:ok, params}, else: {:error, :invalid_params}
  end

  def validate_join(%{"protocol" => protocol}) when is_integer(protocol),
    do: {:error, :unsupported_protocol}

  def validate_join(_), do: {:error, :invalid_join}

  @spec validate_event(term()) :: {:ok, map()} | {:error, atom()}
  def validate_event(%{"id" => id, "name" => name, "payload" => payload})
      when is_binary(id) and is_binary(name) and is_map(payload) do
    with :ok <- validate_request_id(id),
         :ok <- validate_event_name(name),
         true <- valid_client_value?(payload, 0) do
      {:ok, %{"id" => id, "name" => name, "payload" => payload}}
    else
      false -> {:error, :invalid_payload}
      {:error, reason} -> {:error, reason}
    end
  end

  def validate_event(_), do: {:error, :invalid_event}

  @spec validate_resync(term()) :: {:ok, %{epoch: String.t() | nil}} | {:error, atom()}
  def validate_resync(%{} = payload) when map_size(payload) == 0, do: {:ok, %{epoch: nil}}

  def validate_resync(%{"epoch" => epoch}) when is_binary(epoch) do
    case validate_identifier(epoch, 128, :invalid_epoch) do
      :ok -> {:ok, %{epoch: epoch}}
      {:error, _} = error -> error
    end
  end

  def validate_resync(_), do: {:error, :invalid_resync}

  @spec validate_topic(term()) ::
          {:ok, %{view_key: String.t(), instance_id: String.t()}} | {:error, atom()}
  def validate_topic(topic) when is_binary(topic) and byte_size(topic) <= @max_topic_length do
    case String.split(topic, ":", parts: 3) do
      ["la", view_key, instance_id] ->
        with :ok <- validate_view_key(view_key),
             :ok <- validate_instance_id(instance_id) do
          {:ok, %{view_key: view_key, instance_id: instance_id}}
        end

      _ ->
        {:error, :invalid_topic}
    end
  end

  def validate_topic(_), do: {:error, :invalid_topic}

  @spec validate_view_key(term()) :: :ok | {:error, atom()}
  def validate_view_key(value),
    do: validate_identifier(value, @max_view_key_length, :invalid_view_key)

  @spec validate_instance_id(term()) :: :ok | {:error, atom()}
  def validate_instance_id(value),
    do: validate_identifier(value, @max_instance_id_length, :invalid_instance_id)

  @spec validate_event_name(term()) :: :ok | {:error, atom()}
  def validate_event_name(value),
    do: validate_identifier(value, @max_event_name_length, :invalid_event_name)

  defp validate_request_id(value),
    do: validate_identifier(value, @max_request_id_length, :invalid_request_id)

  defp validate_identifier(value, max_length, error)
       when is_binary(value) and byte_size(value) > 0 and byte_size(value) <= max_length do
    if Regex.match?(~r/^[A-Za-z0-9][A-Za-z0-9._~-]*$/u, value), do: :ok, else: {:error, error}
  end

  defp validate_identifier(_, _, error), do: {:error, error}

  defp valid_client_value?(_value, depth) when depth > @max_depth, do: false
  defp valid_client_value?(value, _depth) when is_nil(value) or is_boolean(value), do: true

  defp valid_client_value?(value, _depth) when is_integer(value) or is_float(value),
    do: value == value

  defp valid_client_value?(value, _depth) when is_binary(value), do: true

  defp valid_client_value?(value, depth) when is_list(value) do
    Enum.all?(value, &valid_client_value?(&1, depth + 1))
  end

  defp valid_client_value?(value, depth) when is_map(value) do
    Enum.all?(value, fn {key, item} ->
      is_binary(key) and key not in @unsafe_keys and valid_client_value?(item, depth + 1)
    end)
  end

  defp valid_client_value?(_, _), do: false
end
