# Server implementation
Use `Phoenix.LiveAngular` behaviour, `Socket` (view state), `State`, `Registry`, `Channel`, `Protocol`; host-owned Phoenix.Socket transport. Optional transport helper later. Avoid naming collision with Phoenix.Socket. Registry is a host-configured map of string keys to modules, not a dynamic atom registry.

Callbacks: mount(params, trusted_context, socket) -> {:ok, socket} | {:error, reason}; handle_event(name, payload, socket) -> {:noreply, socket} | {:reply, map, socket}; optional handle_info/2 and terminate/2. Define defaults or explicitly check optional callbacks. Provide assign/2, assign/3, update/3, assign_private/3, delete/2. State.commit compares public state once per successful callback; private-only changes do not increment version. Initial mount sets version 0. Validate DTO before committing; runtime owns epoch, version and view identity. Never serialize socket itself. Reject invalid callback returns safely; unexpected exceptions may terminate only the channel and must not leak internals. Do not promise rollback of external side effects.

Host registers `channel "la:*", Phoenix.LiveAngular.Channel`. Authenticate connect; derive context on server; authorize view before mount. Require explicit event authorization policy (default deny). Use native join reply for initial snapshot. All events and handle_info changes use same commit path. Send snapshot only on public change; native reply even on no-op. Use PubSub subscriptions in mount. Unknown internal messages handled safely. Do not depend on terminate for critical cleanup. Long-running domain work belongs to supervised application services.

For the generic channel, the host Phoenix socket must assign the validated
`%Phoenix.LiveAngular.Registry{}` as `:live_angular_registry` and a server-created
`%Phoenix.LiveAngular.Context{}` as `:live_angular_context` before the join. The
channel stores its selected view module and process-local view socket in
transport assigns; neither private state nor trusted context is included in
join replies, snapshots, or event replies.

`Phoenix.LiveAngular.Registry.new/2` accepts a `:limits` keyword with
`max_payload_bytes` (default 64,000), `max_public_state_bytes` (default
256,000), and `max_events_per_second` (default 60). The runtime rejects values
above its hard safety ceilings, applies the payload and public-state bounds to
joins/events/snapshots, and returns `rate_limited`, `payload_too_large`, or
`state_too_large` without exposing callback details.

Test with ExUnit and Phoenix.ChannelTest in a minimal host fixture. No DB needed for counter demo. Validate JSON encoding using configured serializer; reject non-JSON values, ambiguous keys and oversized payloads. Runtime should never send raw exception reasons to clients.
