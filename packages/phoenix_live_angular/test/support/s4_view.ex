defmodule Phoenix.LiveAngular.S4View do
  use Phoenix.LiveAngular

  @impl true
  def mount(_params, context, socket) do
    :ok = Phoenix.PubSub.subscribe(context.data.pubsub, "live-angular-s4")

    {:ok,
     socket
     |> assign(:count, 0)
     |> assign_private(:secret, "never-wire")}
  end

  @impl true
  def handle_event("increment", %{}, socket), do: {:noreply, update(socket, :count, &(&1 + 1))}

  @impl true
  def handle_info({:counter_update, count}, socket), do: {:noreply, assign(socket, :count, count)}
  def handle_info(:crash, _socket), do: raise("intentional test crash")

  @impl true
  def terminate(reason, socket), do: send(socket.context.data.test_pid, {:terminated, reason})
end
