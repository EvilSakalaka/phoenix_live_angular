defmodule Backend.LiveAngular.Authorization do
  @behaviour Phoenix.LiveAngular.Authorization

  alias Phoenix.LiveAngular.Context

  @impl true
  def authorize_join(_view_module, "counter", %{}, %Context{data: %{user_id: 7}}), do: :ok
  def authorize_join(_view_module, _view_key, _params, _context), do: {:error, :unauthorized}

  @impl true
  def authorize_event(_view_module, "counter", event_name, %{}, _socket, %Context{
        data: %{user_id: 7}
      })
      when event_name in ["increment", "reset"],
      do: :ok

  def authorize_event(_view_module, _view_key, _event_name, _payload, _socket, _context),
    do: {:error, :unauthorized}
end
