defmodule Phoenix.LiveAngular.S2View do
  use Phoenix.LiveAngular

  @impl true
  def mount(_params, _context, socket), do: {:ok, socket}

  @impl true
  def handle_event(_name, _payload, socket), do: {:noreply, socket}
end
