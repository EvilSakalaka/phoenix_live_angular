# LiveAngular — Architecture and implementation specification

Status: proposed v0.1 design; not an implemented or tested library. Intended as a Codex project brief.

## 1. Goal and scope
Build a reusable server-driven state framework with Angular rendering and Phoenix Channels transport. Preserve LiveView-like mount, assigns, events and process isolation without depending on phoenix_live_view, HEEx, DOM patching or REST endpoints for view actions. HTTP remains necessary for application assets, authentication and optional conventional endpoints.

Proposed packages: `phoenix_live_angular` (namespace `Phoenix.LiveAngular`) and `@live-angular/core`. Names and MIT licensing are provisional; verify package availability and ownership conventions before publication. Use a monorepo. No Phoenix or Angular forks. Use compatible stable dependency versions, pinned in lockfiles after checking official documentation.

## 2. Architecture
Angular component → Angular adapter (Signals, dependency injection, lifecycle) → framework-neutral TypeScript transport/state core → official Phoenix JS client → Phoenix Endpoint / Socket / Channel → LiveAngular runtime → application/domain services.

One shared socket per Angular application instance; one channel process per mounted view instance. No extra GenServer in MVP. Channel owns view state; domain state and persistence belong to application services. Channel termination releases subscriptions and resources. A disconnected channel is not a durable session. No guarantee that terminate runs on abrupt process death.

## 3. Repository
```text
live-angular/
  packages/phoenix_live_angular/{lib,test,mix.exs}
  packages/angular/{src,package.json}
  protocol/{specification.md,fixtures/}
  examples/counter/
  docs/
  README.md
  LICENSE
```

## 4. Proposed Elixir API
```elixir
defmodule Demo.Counter do
  use Phoenix.LiveAngular
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :count, 0)}
  end
  def handle_event("increment", _payload, socket) do
    {:noreply, update(socket, :count, &(&1 + 1))}
  end
end
```
Callbacks: mount/3, handle_event/3, optional handle_info/2, optional terminate/2. Define behaviour and default implementations; document return contracts. Support `{:reply, json_map, socket}` for event replies, `{:noreply, socket}` otherwise. Invalid returns fail safely. Use a custom view socket struct, separate from Phoenix.Socket, with public state, private state, authenticated context, view ID and version. `assign/3`, `update/3`, `assign_private/3`, `push_event/3` (queued until successful callback) are proposed helpers. Prefer explicit public DTOs; never serialize the whole socket. Public state values must be JSON-safe; reject invalid values before committing a state transition. Private state is never serialized.

Endpoint integration (proposed): `socket "/live-angular", MyAppWeb.LiveAngularSocket, websocket: [...]`. Host socket uses Phoenix.Socket and registers `channel "la:*", Phoenix.LiveAngular.Channel`; host supplies authentication and an explicit allowlist mapping view keys to modules. Never resolve arbitrary module names or create atoms from client input. Angular Router owns routing; Phoenix serves SPA entry on explicitly allowed paths. Router macros are optional later, not required for MVP.

## 5. Proposed Angular API
```typescript
// app.config.ts
provideLiveAngular({ endpoint: '/live-angular' })
// component, inside Angular injection context
private live = injectLiveAngular<CounterState>('counter');
count = this.live.select('count'); // Signal<number | undefined> until ready
increment() { this.live.pushEvent('increment', {}); }
```
Expose readonly state signal, typed select, status signal (connecting, ready, disconnected, error, closed), pushEvent returning a promise with reply or typed failure, and server event subscription with cleanup. Use DestroyRef for channel leave and listener disposal. Connection manager owns one shared Phoenix Socket; do not disconnect it on individual component destruction. Each view instance gets a unique topic suffix; use a stable instance ID during automatic rejoin. No Angular Router dependency in core. Separate local UI state from authoritative server state. No optimistic mutations in MVP.

## 6. Wire protocol v1
Use native Phoenix join, leave, reply and heartbeat rather than duplicating transport messages. Topic `la:<view_key>:<instance_id>`; validate lengths, syntax and authorization. Join payload: `{protocol:1, params:{}}`. Join success: `{protocol:1, epoch:"opaque-server-id", version:0, state:{count:0}}`. Each new mount generates a fresh epoch. Reject unsupported protocol versions explicitly.

Client event `la:event`: `{id:"unique-request-id", name:"increment", payload:{}}`. Reply via native Phoenix push reply: `{id, epoch, version, result:{}}` or sanitized error `{code,message}`. Reply version identifies committed state; promise success does not imply patch has already been applied. Do not automatically replay mutations after timeout/disconnect; report outcome unknown. Application-level idempotency is needed for durable operations.

Server event `la:patch` (v0.2): `{epoch, base:0, version:1, set:{count:1}, unset:[]}`. Top-level replacement only; nested objects and arrays are replaced wholesale. Distinguish null from deletion. Apply atomically if epoch and base match; ignore stale duplicates; resync on gaps. No-op changes do not increment version. MVP uses `la:snapshot` instead of patches, with full public state and monotonically increasing version. Server-driven changes from handle_info use the same path. Server event `la:effect`: `{name,payload}` for non-state notifications, not durable delivery. `la:resync` requests a fresh snapshot through a native reply. Reject invalid message shapes, overlapping set/unset keys and unsafe object keys. Never merge untrusted objects into prototypes.

## 7. Lifecycle and reconnection
1. Authenticate socket and validate origin/session or short-lived signed token according to host configuration.
2. Join topic; validate protocol, params, limits and view authorization; run mount once per successful channel join.
3. Return initial snapshot; mark client ready only after applying it.
4. Process events serially in channel mailbox; validate authorization and payload per event; compute new state, validate public DTO, commit and emit snapshot/patch then reply.
5. PubSub or other messages call handle_info and follow same state pipeline.
6. On disconnect mark UI stale, reject pending requests with unknown outcome where applicable, do not queue mutations. Phoenix client rejoins; new epoch and snapshot replace old state. Discard old-epoch messages. Prevent stale callbacks after destruction.
7. On component destruction leave channel, unsubscribe, clean up. Persistent domain jobs must be supervised independently of views.

## 8. Security and operational requirements
Fail closed on authentication and authorization. Authorize joins and each sensitive event; never trust client role, ID, or state. Host integration must define revocation/expiry policy and disconnect affected sockets. TLS in production; explicit origin checks; secure session/token transport; avoid tokens in logs. No arbitrary Elixir execution or client-selected modules. Limit payload bytes, nesting, active views per socket/user, event rate and public state size; enforce transport limits before decoding where possible. Avoid leaking secrets through errors, snapshots, effects or telemetry. Validate public DTOs and reject dangerous keys (`__proto__`, `constructor`, `prototype`). Slow database/IO work can block a channel; delegate long jobs to supervised application processes. Monitor mailbox size, channel counts, event latency, reconnects, payload size and failures. Avoid unbounded queues. Do not assume process isolation alone provides security or resource isolation.

## 9. Milestones and acceptance criteria
### v0.1 — vertical slice
Implement allowlisted view registration, authenticated demo socket, channel runtime, callbacks, public/private state, full snapshots, event replies, Angular Signals adapter and cleanup. Example counter runs in a real browser. Two tabs have independent counters; two components share one socket but separate channel processes; server PubSub update reaches UI; private state never appears on wire; unauthorized joins/events fail; destroyed component leaves; reconnect remounts and replaces state. Add README with exact setup commands and dependency versions.
### v0.2 — synchronization
Top-level patch engine, epoch/version checks, resync, timeout behavior, limits, telemetry. Tests for duplicates, missing patches, stale epoch, null/deletion, malformed payload and disconnect during event. Benchmark snapshot versus patch for representative data before adding deeper diff.
### v0.3 — developer experience
Typed event contracts, optional schema/type generation, router helpers, testing utilities and documentation. Evaluate optimistic updates, nested patches and retained views only after measuring real requirements.

## 10. Testing strategy
Elixir ExUnit unit tests for state and lifecycle; Phoenix.ChannelTest for auth, events and channel isolation. TypeScript unit tests for state application and lifecycle; Angular tests for signals and destruction; browser end-to-end tests with real Phoenix server for reconnect, multiple views and authorization. Shared JSON protocol fixtures must pass in both languages. CI runs format, compile, tests and build. Never claim tests pass unless executed. Load-test realistic channel counts and mailbox growth before production adoption.

## 11. Codex implementation instructions
Start with a minimal runnable vertical slice, not all roadmap features. Inspect current Phoenix Channels and Angular Signals APIs and choose supported dependency versions. Implement Elixir library and test host first, then Angular library and counter example, then integration tests. Keep public API small and document deviations from this proposal. Do not add LiveView, REST view-action endpoints, custom WebSocket transport, NgRx, custom router or persistent view processes in v0.1. Commit protocol fixtures alongside both implementations. Report commands executed, test results, unresolved blockers and security limitations. Do not publish packages or deploy to production without approval.

## 12. Open decisions
Package name availability, licensing/namespace conventions, exact dependency versions, host authentication integration, production rate limits and public state size budgets, type generation approach, and whether view instances should ever survive transport loss. Proposed defaults above are design choices, not validated performance claims. Existing related projects should be reviewed before expanding scope.


## Refinements
The actual scaffold paths in README take precedence over the earlier proposed tree. Angular Router owns navigation; no Phoenix view route macro is required. A host socket registers the generic channel. Separate view socket struct from transport socket. LiveAngular.Component (shared process) is deferred; ordinary Angular components need no server process. HTTP static serving is host-owned in MVP; optional library helpers later. The initial join snapshot starts at version 0 regardless of mount assignments. The protocol document is normative for wire details.
