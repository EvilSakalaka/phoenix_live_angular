defmodule Phoenix.LiveAngular.S3View do
  use Phoenix.LiveAngular

  @impl true
  def mount(_params, _context, socket) do
    {:ok,
     socket
     |> assign(:count, 0)
     |> assign_private(:secret, "never-wire")}
  end

  @impl true
  def handle_event("increment", %{}, socket), do: {:noreply, update(socket, :count, &(&1 + 1))}
  def handle_event("reply", %{}, socket), do: {:reply, %{"ok" => true}, socket}
end
