defmodule Backend.LiveAngular do
  @moduledoc """
  Host configuration for the authenticated LiveAngular playground.
  """

  alias Phoenix.LiveAngular.Registry

  @spec registry() :: {:ok, Registry.t()} | {:error, atom()}
  def registry do
    Registry.new(
      %{"counter" => Backend.LiveAngular.Counter},
      authorization: Backend.LiveAngular.Authorization,
      limits: [
        max_payload_bytes: 64_000,
        max_state_bytes: 64_000,
        max_event_payload_bytes: 16_000,
        max_events_per_window: 60,
        event_window_ms: 60_000
      ]
    )
  end
end
