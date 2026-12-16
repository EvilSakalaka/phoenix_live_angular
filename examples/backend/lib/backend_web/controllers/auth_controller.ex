defmodule BackendWeb.AuthController do
  use BackendWeb, :controller

  alias Backend.Accounts
  alias BackendWeb.Auth

  def csrf(conn, _params) do
    token = Plug.CSRFProtection.get_csrf_token()

    conn
    |> put_session("_csrf_token", Plug.CSRFProtection.dump_state())
    |> json(%{csrf_token: token})
  end

  def me(conn, _params) do
    case Auth.current_user(conn) do
      nil -> json(conn, %{authenticated: false, user: nil})
      user -> json(conn, %{authenticated: true, user: user_payload(user)})
    end
  end

  def register(conn, %{"email" => email, "password" => password}) do
    case Accounts.register_user(%{email: email, password: password}) do
      {:ok, user} ->
        conn
        |> Auth.put_current_user(user)
        |> json(%{authenticated: true, user: user_payload(user)})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "registration_failed", fields: errors(changeset)})
    end
  end

  def register(conn, _params), do: invalid_payload(conn)

  def login(conn, %{"email" => email, "password" => password}) do
    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        conn
        |> Auth.put_current_user(user)
        |> json(%{authenticated: true, user: user_payload(user)})

      {:error, :invalid_credentials} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "invalid_credentials"})
    end
  end

  def login(conn, _params), do: invalid_payload(conn)

  def logout(conn, _params) do
    conn
    |> Auth.clear_current_user()
    |> json(%{authenticated: false})
  end

  defp invalid_payload(conn) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "invalid_payload"})
  end

  defp user_payload(user), do: %{id: user.id, email: user.email}

  defp errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Enum.reduce(opts, message, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
