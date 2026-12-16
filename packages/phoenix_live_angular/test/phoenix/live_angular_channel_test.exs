defmodule Phoenix.LiveAngular.ChannelTest do
  use ExUnit.Case
  import Phoenix.ChannelTest

  alias Phoenix.LiveAngular.{Context, Registry}

  @endpoint Phoenix.LiveAngular.TestEndpoint

  setup do
    Application.put_env(:phoenix_live_angular, Phoenix.LiveAngular.TestEndpoint,
      pubsub_server: Phoenix.LiveAngular.TestPubSub
    )

    start_supervised!({Phoenix.PubSub, name: Phoenix.LiveAngular.TestPubSub})

    start_supervised!(
      {Phoenix.LiveAngular.TestEndpoint,
       [pubsub_server: Phoenix.LiveAngular.TestPubSub, server: false]}
    )

    {:ok, registry} =
      Registry.new(%{"counter" => Phoenix.LiveAngular.S3View},
        authorization: Phoenix.LiveAngular.S3Authorization
      )

    socket =
      socket(Phoenix.LiveAngular.S3Socket, "user-7", %{
        live_angular_registry: registry,
        live_angular_context: Context.new(%{user_id: 7})
      })

    %{socket: socket}
  end

  test "joins, mounts once, returns version zero and excludes private state", %{socket: socket} do
    assert {:ok, reply, _channel_socket} =
             subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:one", %{
               "protocol" => 1,
               "params" => %{}
             })

    assert reply["protocol"] == 1
    assert reply["version"] == 0
    assert reply["state"] == %{"count" => 0}
    refute Map.has_key?(reply["state"], "secret")
  end

  test "serial event commits public state, pushes snapshot and replies natively", %{
    socket: socket
  } do
    {:ok, _reply, channel_socket} =
      subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:one", %{
        "protocol" => 1,
        "params" => %{}
      })

    ref =
      push(channel_socket, "la:event", %{
        "id" => "request-1",
        "name" => "increment",
        "payload" => %{}
      })

    assert_push("la:snapshot", %{"version" => 1, "state" => %{"count" => 1}})
    assert_reply(ref, :ok, %{"id" => "request-1", "version" => 1, "result" => %{}})
  end

  test "two joined instances have independent state", %{socket: socket} do
    {:ok, _, first} =
      subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:first", %{
        "protocol" => 1,
        "params" => %{}
      })

    {:ok, _, second} =
      subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:second", %{
        "protocol" => 1,
        "params" => %{}
      })

    ref = push(first, "la:event", %{"id" => "request-1", "name" => "increment", "payload" => %{}})
    assert_push("la:snapshot", %{"version" => 1, "state" => %{"count" => 1}})
    assert_reply(ref, :ok, _reply)
    refute_receive %Phoenix.Socket.Broadcast{event: "la:snapshot"}

    ref = push(second, "la:event", %{"id" => "request-2", "name" => "reply", "payload" => %{}})
    assert_reply(ref, :ok, %{"result" => %{"ok" => true}})
  end

  test "unauthorized join and malformed event fail closed", %{socket: socket} do
    denied_socket =
      socket(Phoenix.LiveAngular.S3Socket, "user-8", %{
        live_angular_registry:
          elem(
            Registry.new(%{"counter" => Phoenix.LiveAngular.S3View},
              authorization: Phoenix.LiveAngular.S3Authorization
            ),
            1
          ),
        live_angular_context: Context.new(%{user_id: 8})
      })

    assert {:error, %{code: "unauthorized"}} =
             subscribe_and_join(
               denied_socket,
               Phoenix.LiveAngular.Channel,
               "la:counter:denied",
               %{"protocol" => 1, "params" => %{}}
             )

    {:ok, _, channel_socket} =
      subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:one", %{
        "protocol" => 1,
        "params" => %{}
      })

    ref =
      push(channel_socket, "la:event", %{
        "id" => "request-1",
        "name" => "increment",
        "payload" => %{"__proto__" => %{}}
      })

    assert_reply(ref, :error, %{code: "invalid_payload"})
  end
end
