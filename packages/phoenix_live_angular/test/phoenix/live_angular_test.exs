defmodule Phoenix.LiveAngularTest do
  use ExUnit.Case

  test "provides the view state helpers" do
    socket = %Phoenix.LiveAngular.Socket{}
    socket = Phoenix.LiveAngular.assign(socket, :count, 0)

    assert {:ok, %{"count" => 0}} = Phoenix.LiveAngular.public_state(socket)
  end
end
