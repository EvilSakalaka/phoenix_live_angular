defmodule Phoenix.LiveAngular do
  @moduledoc """
  Behaviour and state helpers for LiveAngular view modules.
  """

  alias Phoenix.LiveAngular.{Socket, State}

  @callback mount(params :: map(), trusted_context :: term(), socket :: Socket.t()) ::
              {:ok, Socket.t()} | {:error, term()}
  @callback handle_event(name :: String.t(), payload :: map(), socket :: Socket.t()) ::
              {:noreply, Socket.t()} | {:reply, map(), Socket.t()}
  @callback handle_info(message :: term(), socket :: Socket.t()) ::
              {:noreply, Socket.t()} | {:reply, map(), Socket.t()}
  @callback terminate(reason :: term(), socket :: Socket.t()) :: term()

  @optional_callbacks handle_info: 2, terminate: 2

  defmacro __using__(_opts) do
    quote do
      @behaviour Phoenix.LiveAngular
      import Phoenix.LiveAngular, only: [assign: 3, assign_private: 3, delete: 2, update: 3]
    end
  end

  @spec assign(Socket.t(), atom() | String.t(), term()) :: Socket.t()
  def assign(%Socket{} = socket, key, value),
    do: %{socket | public: Map.put(socket.public, key, value)}

  @spec assign_private(Socket.t(), atom() | String.t(), term()) :: Socket.t()
  def assign_private(%Socket{} = socket, key, value),
    do: %{socket | private: Map.put(socket.private, key, value)}

  @spec update(Socket.t(), atom() | String.t(), (term() -> term())) :: Socket.t()
  def update(%Socket{} = socket, key, fun) when is_function(fun, 1),
    do: assign(socket, key, fun.(Map.get(socket.public, key)))

  @spec delete(Socket.t(), atom() | String.t()) :: Socket.t()
  def delete(%Socket{} = socket, key), do: %{socket | public: Map.delete(socket.public, key)}

  @spec commit(Socket.t(), map()) :: {:ok, Socket.t()} | {:error, :invalid_public_state}
  def commit(%Socket{} = socket, public), do: State.commit(socket, public)

  @spec public_state(Socket.t()) :: {:ok, map()} | {:error, :invalid_public_state}
  def public_state(%Socket{} = socket), do: State.snapshot(socket)
end
