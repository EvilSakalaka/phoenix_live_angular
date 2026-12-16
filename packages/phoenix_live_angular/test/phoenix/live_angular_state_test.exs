defmodule Phoenix.LiveAngular.StateTest do
  use ExUnit.Case, async: true

  alias Phoenix.LiveAngular.{Socket, State}

  test "assign helpers keep public and private state separate" do
    socket = %Socket{view_id: "counter"}
    socket = Phoenix.LiveAngular.assign(socket, :count, 1)
    socket = Phoenix.LiveAngular.assign_private(socket, :token, "secret")

    assert socket.public == %{count: 1}
    assert socket.private == %{token: "secret"}
    assert {:ok, %{"count" => 1}} = State.snapshot(socket)
  end

  test "commit increments once for a public change and not for a no-op" do
    socket = %Socket{public: %{count: 0}}
    assert {:ok, changed} = State.commit(socket, %{count: 1})
    assert changed.version == 1
    assert {:ok, unchanged} = State.commit(changed, %{count: 1})
    assert unchanged.version == 1
  end

  test "rejects non JSON values and dangerous object keys" do
    assert {:error, :invalid_public_state} = State.validate(%{pid: self()})
    assert {:error, :invalid_public_state} = State.validate(%{"__proto__" => %{}})
  end

  test "normalizes nested atom keys without creating atoms" do
    assert {:ok, %{"items" => [%{"name" => "one"}]}} =
             State.validate(%{items: [%{name: "one"}]})
  end
end
