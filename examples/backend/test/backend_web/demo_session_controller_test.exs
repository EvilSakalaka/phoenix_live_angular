defmodule BackendWeb.DemoSessionControllerTest do
  use BackendWeb.ConnCase, async: true

  test "creates the local demo session", %{conn: conn} do
    response_conn = get(conn, "/demo/session")
    response = json_response(response_conn, 200)

    assert response["authenticated"] == true
    assert is_binary(response["csrf_token"])
    assert get_session(fetch_session(response_conn), :demo_user_id) == 7
  end
end
