defmodule Phoenix.LiveAngular.Context do
  @moduledoc """
  Trusted, host-created context passed to view callbacks.

  The context is intentionally not part of the public view socket state and is
  never serialized by the protocol.
  """

  @enforce_keys [:data]
  defstruct [:data]

  @type t :: %__MODULE__{data: term()}

  @spec new(term()) :: t()
  def new(data), do: %__MODULE__{data: data}
end
