defmodule BackendWeb.Auth do
  import Plug.Conn

  alias Backend.Accounts

  def current_user(conn) do
    case get_session(conn, :user_id) do
      user_id when is_integer(user_id) -> Accounts.get_user(user_id)
      _ -> nil
    end
  end

  def put_current_user(conn, user) do
    conn
    |> put_session(:user_id, user.id)
    |> assign(:current_user, user)
  end

  def clear_current_user(conn), do: configure_session(conn, drop: true)
end
