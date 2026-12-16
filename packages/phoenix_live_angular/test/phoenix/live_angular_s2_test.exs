defmodule Phoenix.LiveAngular.S2Test do
  use ExUnit.Case, async: true

  alias Phoenix.LiveAngular.{Context, Protocol, Registry}

  test "registry resolves only configured string keys and defaults to deny all" do
    assert {:ok, registry} = Registry.new(%{"counter" => Phoenix.LiveAngular.S2View})
    assert {:ok, Phoenix.LiveAngular.S2View} = Registry.fetch(registry, "counter")
    assert {:error, :unknown_view} = Registry.fetch(registry, "Phoenix.LiveAngular.S2View")

    context = Context.new(%{user_id: 7})
    assert {:error, :unauthorized} = Registry.authorize_join(registry, "counter", %{}, context)
  end

  test "registry uses explicit host authorization for joins and events" do
    assert {:ok, registry} =
             Registry.new(%{"counter" => Phoenix.LiveAngular.S2View},
               authorization: Phoenix.LiveAngular.S2Authorization
             )

    context = Context.new(%{user_id: 7})
    assert :ok = Registry.authorize_join(registry, "counter", %{}, context)
    assert :ok = Registry.authorize_event(registry, "counter", "increment", %{}, nil, context)

    assert {:error, :unauthorized} =
             Registry.authorize_event(registry, "counter", "reset", %{}, nil, context)
  end

  test "protocol validates v1 join and event payloads without accepting unsafe keys" do
    assert {:ok, %{}} = Protocol.validate_join(%{"protocol" => 1, "params" => %{}})

    assert {:error, :unsupported_protocol} =
             Protocol.validate_join(%{"protocol" => 2, "params" => %{}})

    assert {:ok, _} =
             Protocol.validate_event(%{"id" => "req-1", "name" => "increment", "payload" => %{}})

    assert {:error, :invalid_payload} =
             Protocol.validate_event(%{
               "id" => "req-1",
               "name" => "increment",
               "payload" => %{"__proto__" => %{}}
             })
  end

  test "protocol validates topic and identifiers" do
    assert {:ok, %{view_key: "counter", instance_id: "instance-1"}} =
             Protocol.validate_topic("la:counter:instance-1")

    assert {:error, :invalid_instance_id} = Protocol.validate_topic("la:counter:instance:extra")
    assert {:error, :invalid_event_name} = Protocol.validate_event_name("increment/now")
  end
end
