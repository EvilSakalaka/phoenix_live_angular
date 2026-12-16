defmodule BackendWeb.LiveAngularSocketTest do
  use ExUnit.Case
  import Phoenix.ChannelTest

  @endpoint BackendWeb.Endpoint

  setup do
    email = "socket-#{System.os_time(:nanosecond)}@example.com"
    {:ok, user} = Backend.Accounts.register_user(%{email: email, password: "password123"})
    %{user: user}
  end

  test "requires the signed user session and joins the allowlisted counter", %{user: user} do
    assert :error =
             connect(BackendWeb.LiveAngularSocket, %{}, connect_info: %{session: %{}})

    assert {:ok, socket} =
             connect(BackendWeb.LiveAngularSocket, %{},
               connect_info: %{session: %{user_id: user.id}}
             )

    assert {:ok, reply, channel_socket} =
             subscribe_and_join(
               socket,
               Phoenix.LiveAngular.Channel,
               "la:counter:demo",
               %{"protocol" => 1, "params" => %{}}
             )

    assert reply["state"] == %{"count" => 0}

    ref =
      push(channel_socket, "la:event", %{
        "id" => "increment-1",
        "name" => "increment",
        "payload" => %{}
      })

    assert_push("la:snapshot", %{"state" => %{"count" => 1}})
    assert_reply(ref, :ok, %{"id" => "increment-1", "version" => 1})
  end

  test "rejects an unauthorized counter event", %{user: user} do
    assert {:ok, socket} =
             connect(BackendWeb.LiveAngularSocket, %{},
               connect_info: %{session: %{user_id: user.id}}
             )

    {:ok, _reply, channel_socket} =
      subscribe_and_join(
        socket,
        Phoenix.LiveAngular.Channel,
        "la:counter:demo",
        %{"protocol" => 1, "params" => %{}}
      )

    ref =
      push(channel_socket, "la:event", %{
        "id" => "unknown-1",
        "name" => "unknown",
        "payload" => %{}
      })

    assert_reply(ref, :error, %{code: "unauthorized"})
  end
end
