defmodule Phoenix.LiveAngular.S3Authorization do
  @behaviour Phoenix.LiveAngular.Authorization

  @impl true
  def authorize_join(_view_module, "counter", %{}, %{data: %{user_id: 7}}), do: :ok
  def authorize_join(_view_module, _view_key, _params, _context), do: {:error, :unauthorized}

  @impl true
  def authorize_event(_view_module, "counter", "increment", %{}, _socket, _context), do: :ok
  def authorize_event(_view_module, "counter", "reply", %{}, _socket, _context), do: :ok

  def authorize_event(_view_module, _view_key, _event_name, _payload, _socket, _context),
    do: {:error, :unauthorized}
end
