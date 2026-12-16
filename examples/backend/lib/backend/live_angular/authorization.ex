defmodule Backend.LiveAngular.Authorization do
  @behaviour Phoenix.LiveAngular.Authorization

  alias Phoenix.LiveAngular.Context

  @impl true
  def authorize_join(_view_module, "counter", %{}, %Context{data: %{user_id: user_id}})
      when is_integer(user_id),
      do: :ok

  def authorize_join(_view_module, _view_key, _params, _context), do: {:error, :unauthorized}

  @impl true
  def authorize_event(_view_module, "counter", event_name, %{}, _socket, %Context{
        data: %{user_id: user_id}
      })
      when event_name in ["increment", "reset"] and is_integer(user_id),
      do: :ok

  def authorize_event(_view_module, _view_key, _event_name, _payload, _socket, _context),
    do: {:error, :unauthorized}
end
