defmodule BackendWeb.FrontendControllerTest do
  use BackendWeb.ConnCase, async: true

  test "serves the Angular shell at the root path", %{conn: conn} do
    response_conn = get(conn, "/")

    assert response_conn.status == 200
  end

  test "does not turn a missing frontend asset into the shell", %{conn: conn} do
    response_conn = get(conn, "/angular/missing.js")

    assert response_conn.status == 404
  end

  test "does not turn an API request into the shell", %{conn: conn} do
    response_conn = conn |> put_req_header("accept", "application/json") |> get("/missing-api")

    assert response_conn.status == 404
  end
end
