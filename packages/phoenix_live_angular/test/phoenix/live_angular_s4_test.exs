defmodule Phoenix.LiveAngular.S4Test do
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
      Registry.new(%{"counter" => Phoenix.LiveAngular.S4View},
        authorization: Phoenix.LiveAngular.S3Authorization
      )

    socket =
      socket(Phoenix.LiveAngular.S3Socket, "user-7", %{
        live_angular_registry: registry,
        live_angular_context:
          Context.new(%{
            user_id: 7,
            pubsub: Phoenix.LiveAngular.TestPubSub,
            test_pid: self()
          })
      })

    %{socket: socket, registry: registry}
  end

  test "handle_info forwards PubSub state changes as snapshots", %{socket: socket} do
    {:ok, _reply, _channel_socket} = join_counter(socket)

    :ok =
      Phoenix.PubSub.broadcast(
        Phoenix.LiveAngular.TestPubSub,
        "live-angular-s4",
        {:counter_update, 5}
      )

    assert_push("la:snapshot", %{"version" => 1, "state" => %{"count" => 5}})
  end

  test "resync replies with the current full snapshot and rejects stale epochs", %{socket: socket} do
    {:ok, reply, channel_socket} = join_counter(socket)
    epoch = reply["epoch"]

    ref = push(channel_socket, "la:resync", %{"epoch" => epoch})

    assert_reply(ref, :ok, %{
      "protocol" => 1,
      "epoch" => ^epoch,
      "version" => 0,
      "state" => %{"count" => 0}
    })

    stale_ref = push(channel_socket, "la:resync", %{"epoch" => "old-epoch"})
    assert_reply(stale_ref, :error, %{code: "stale_epoch"})
  end

  test "leave invokes terminate and channel process cleanup is observable", %{socket: socket} do
    {:ok, _reply, channel_socket} = join_counter(socket)
    Process.unlink(channel_socket.channel_pid)
    monitor_ref = Process.monitor(channel_socket.channel_pid)
    ref = leave(channel_socket)

    assert_reply(ref, :ok)
    assert_receive {:terminated, {:shutdown, :left}}
    assert_receive {:DOWN, ^monitor_ref, :process, _, _reason}
  end

  test "callback crash stops the channel and invokes terminate", %{socket: socket} do
    {:ok, _reply, channel_socket} = join_counter(socket)
    Process.unlink(channel_socket.channel_pid)
    monitor_ref = Process.monitor(channel_socket.channel_pid)
    send(channel_socket.channel_pid, :crash)

    assert_receive {:terminated, :shutdown}
    assert_receive {:DOWN, ^monitor_ref, :process, _, :shutdown}
  end

  test "rate, payload and public state limits fail closed", %{socket: _socket} do
    {:ok, limited_registry} =
      Registry.new(%{"counter" => Phoenix.LiveAngular.S4View},
        authorization: Phoenix.LiveAngular.S3Authorization,
        limits: [max_events_per_second: 1, max_payload_bytes: 100]
      )

    limited_socket =
      socket(Phoenix.LiveAngular.S3Socket, "user-7", %{
        live_angular_registry: limited_registry,
        live_angular_context:
          Context.new(%{user_id: 7, pubsub: Phoenix.LiveAngular.TestPubSub, test_pid: self()})
      })

    {:ok, _reply, channel_socket} = join_counter(limited_socket)

    first_ref =
      push(channel_socket, "la:event", %{"id" => "one", "name" => "increment", "payload" => %{}})

    assert_push("la:snapshot", %{"version" => 1})
    assert_reply(first_ref, :ok)

    second_ref =
      push(channel_socket, "la:event", %{"id" => "two", "name" => "increment", "payload" => %{}})

    assert_reply(second_ref, :error, %{code: "rate_limited"})

    large_ref =
      push(channel_socket, "la:event", %{
        "id" => "large",
        "name" => "increment",
        "payload" => %{"value" => String.duplicate("x", 100)}
      })

    assert_reply(large_ref, :error, %{code: "payload_too_large"})

    {:ok, tiny_registry} =
      Registry.new(%{"counter" => Phoenix.LiveAngular.S4View},
        authorization: Phoenix.LiveAngular.S3Authorization,
        limits: [max_public_state_bytes: 1]
      )

    tiny_socket =
      socket(Phoenix.LiveAngular.S3Socket, "user-7", %{
        live_angular_registry: tiny_registry,
        live_angular_context:
          Context.new(%{user_id: 7, pubsub: Phoenix.LiveAngular.TestPubSub, test_pid: self()})
      })

    assert {:error, %{code: "state_too_large"}} = join_counter(tiny_socket)
  end

  defp join_counter(socket) do
    subscribe_and_join(socket, Phoenix.LiveAngular.Channel, "la:counter:s4", %{
      "protocol" => 1,
      "params" => %{}
    })
  end
end
