defmodule BackendWeb.AuthControllerTest do
  use BackendWeb.ConnCase

  test "registers, identifies and logs out a user", %{conn: conn} do
    email = "auth-#{System.os_time(:nanosecond)}@example.com"
    csrf_conn = get(conn, "/api/auth/csrf")
    csrf_token = json_response(csrf_conn, 200)["csrf_token"]

    registered =
      recycle(csrf_conn)
      |> put_req_header("x-csrf-token", csrf_token)
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/register", %{email: email, password: "password123"})

    assert %{"authenticated" => true, "user" => %{"email" => ^email}} =
             json_response(registered, 200)

    assert json_response(get(recycle(registered), "/api/auth/me"), 200)["authenticated"] == true

    logged_out = post(recycle(registered), "/api/auth/logout", %{})
    assert json_response(logged_out, 200)["authenticated"] == false
  end

  test "rejects invalid credentials", %{conn: conn} do
    csrf_conn = get(conn, "/api/auth/csrf")
    csrf_token = json_response(csrf_conn, 200)["csrf_token"]

    response =
      recycle(csrf_conn)
      |> put_req_header("x-csrf-token", csrf_token)
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/login", %{email: "missing@example.com", password: "wrongpass"})

    assert json_response(response, 401)["error"] == "invalid_credentials"
  end
end
