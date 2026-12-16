defmodule BackendWeb.DemoSessionController do
  use BackendWeb, :controller

  @doc "Creates the fixed local demo session used by the authenticated socket."
  def create(conn, _params) do
    csrf_token = Plug.CSRFProtection.get_csrf_token()

    conn
    |> fetch_session()
    |> put_session(:demo_user_id, 7)
    |> put_session("_csrf_token", Plug.CSRFProtection.dump_state())
    |> json(%{authenticated: true, csrf_token: csrf_token})
  end
end
