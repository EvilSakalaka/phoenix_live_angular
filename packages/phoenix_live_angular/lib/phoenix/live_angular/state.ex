defmodule Phoenix.LiveAngular.State do
  @moduledoc """
  Validation and commit helpers for a view's public state.
  """

  alias Phoenix.LiveAngular.Socket

  @unsafe_keys ["__proto__", "constructor", "prototype"]

  @doc "Returns a normalized, JSON-safe public DTO or an error."
  @spec validate(term()) :: {:ok, term()} | {:error, :invalid_public_state}
  def validate(value), do: validate_value(value)

  @doc "Commits public state and increments the version only on a change."
  @spec commit(Socket.t(), map()) :: {:ok, Socket.t()} | {:error, :invalid_public_state}
  def commit(%Socket{} = socket, public) when is_map(public) do
    with {:ok, normalized} <- validate(public),
         false <- normalized == normalize_or_invalid(socket.public) do
      {:ok, %{socket | public: public, version: socket.version + 1}}
    else
      true -> {:ok, socket}
      {:error, _} = error -> error
    end
  end

  def commit(%Socket{}, _), do: {:error, :invalid_public_state}

  @doc "Returns the public state in a JSON object shape."
  @spec snapshot(Socket.t()) :: {:ok, map()} | {:error, :invalid_public_state}
  def snapshot(%Socket{public: public}) do
    case validate(public) do
      {:ok, normalized} when is_map(normalized) -> {:ok, normalized}
      _ -> {:error, :invalid_public_state}
    end
  end

  defp normalize_or_invalid(value) do
    case validate(value) do
      {:ok, normalized} -> normalized
      {:error, _} -> :invalid_public_state
    end
  end

  defp validate_value(value) when is_nil(value) or is_boolean(value) or is_integer(value),
    do: {:ok, value}

  defp validate_value(value) when is_float(value), do: validate_float(value)
  defp validate_value(value) when is_binary(value), do: {:ok, value}

  defp validate_value(value) when is_list(value) do
    Enum.reduce_while(value, {:ok, []}, fn item, {:ok, acc} ->
      case validate_value(item) do
        {:ok, normalized} -> {:cont, {:ok, [normalized | acc]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> reverse_list_result()
  end

  defp validate_value(value) when is_map(value) do
    Enum.reduce_while(value, {:ok, %{}}, fn {key, item}, {:ok, acc} ->
      with {:ok, normalized_key} <- normalize_key(key),
           {:ok, normalized_item} <- validate_value(item) do
        {:cont, {:ok, Map.put(acc, normalized_key, normalized_item)}}
      else
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp validate_value(_), do: {:error, :invalid_public_state}

  defp validate_float(value) do
    if value == value, do: {:ok, value}, else: {:error, :invalid_public_state}
  end

  defp normalize_key(key) when is_atom(key), do: normalize_key(Atom.to_string(key))
  defp normalize_key(key) when is_binary(key) and key not in @unsafe_keys, do: {:ok, key}
  defp normalize_key(_), do: {:error, :invalid_public_state}

  defp reverse_list_result({:ok, list}), do: {:ok, Enum.reverse(list)}
  defp reverse_list_result(error), do: error
end
