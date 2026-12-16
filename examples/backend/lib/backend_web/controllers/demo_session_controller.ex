defmodule BackendWeb.DemoSessionController do
  use BackendWeb, :controller

  @doc "Creates the fixed local demo session used by the authenticated socket."
  def create(conn, _params) do
    conn
    |> fetch_session()
    |> put_session(:demo_user_id, 7)
    |> json(%{authenticated: true})
  end
end
