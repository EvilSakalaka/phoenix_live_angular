defmodule Backend.LiveAngular.Counter do
  @moduledoc "Authenticated playground counter view."

  use Phoenix.LiveAngular

  alias Phoenix.LiveAngular.Context

  @impl true
  def mount(_params, %Context{data: %{user_id: user_id}}, socket) do
    {:ok,
     socket
     |> assign(:count, 0)
     |> assign_private(:authenticated_user_id, user_id)}
  end

  @impl true
  def handle_event("increment", %{}, socket), do: {:noreply, update(socket, :count, &(&1 + 1))}

  def handle_event("reset", %{}, socket),
    do: {:reply, %{"reset" => true}, assign(socket, :count, 0)}
end
