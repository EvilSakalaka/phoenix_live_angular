defmodule Phoenix.LiveAngular.Limits do
  @moduledoc """
  Bounded resource limits enforced by the channel runtime.
  """

  @max_payload_bytes 1_000_000
  @max_public_state_bytes 4_000_000
  @max_events_per_second 10_000

  @enforce_keys [:max_payload_bytes, :max_public_state_bytes, :max_events_per_second]
  defstruct [:max_payload_bytes, :max_public_state_bytes, :max_events_per_second]

  @type t :: %__MODULE__{
          max_payload_bytes: pos_integer(),
          max_public_state_bytes: pos_integer(),
          max_events_per_second: pos_integer()
        }

  @spec new(keyword() | t()) :: {:ok, t()} | {:error, :invalid_limits}
  def new(opts \\ [])

  def new(%__MODULE__{} = limits), do: validate(limits)

  def new(opts) when is_list(opts) do
    limits = %__MODULE__{
      max_payload_bytes: Keyword.get(opts, :max_payload_bytes, 64_000),
      max_public_state_bytes: Keyword.get(opts, :max_public_state_bytes, 256_000),
      max_events_per_second: Keyword.get(opts, :max_events_per_second, 60)
    }

    validate(limits)
  end

  def new(_), do: {:error, :invalid_limits}

  @spec check_payload(term(), t()) :: :ok | {:error, :payload_too_large}
  def check_payload(payload, %__MODULE__{max_payload_bytes: max_bytes}) do
    if :erlang.external_size(payload) <= max_bytes, do: :ok, else: {:error, :payload_too_large}
  end

  @spec check_public_state(term(), t()) :: :ok | {:error, :state_too_large}
  def check_public_state(state, %__MODULE__{max_public_state_bytes: max_bytes}) do
    if :erlang.external_size(state) <= max_bytes, do: :ok, else: {:error, :state_too_large}
  end

  @spec consume_event(t(), {integer(), non_neg_integer()} | nil) ::
          {:ok, {integer(), pos_integer()}} | {:error, :rate_limited}
  def consume_event(%__MODULE__{}, nil) do
    {:ok, {now_ms(), 1}}
  end

  def consume_event(%__MODULE__{max_events_per_second: max_events}, {started_at, count}) do
    now = now_ms()

    if now - started_at >= 1_000 do
      {:ok, {now, 1}}
    else
      if count < max_events, do: {:ok, {started_at, count + 1}}, else: {:error, :rate_limited}
    end
  end

  defp validate(%__MODULE__{} = limits) do
    if valid_limit?(limits.max_payload_bytes, @max_payload_bytes) and
         valid_limit?(limits.max_public_state_bytes, @max_public_state_bytes) and
         valid_limit?(limits.max_events_per_second, @max_events_per_second),
       do: {:ok, limits},
       else: {:error, :invalid_limits}
  end

  defp valid_limit?(value, max), do: is_integer(value) and value > 0 and value <= max
  defp now_ms, do: System.monotonic_time(:millisecond)
end
