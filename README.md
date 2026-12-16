# LiveAngular

LiveAngular is a server-driven state framework for Phoenix and Angular. Angular
owns rendering and routing; Phoenix Channels owns transport, authorization and
one isolated process per mounted server view.

This repository contains two libraries and a runnable demo:

- `packages/phoenix_live_angular` — Elixir/Phoenix runtime;
- `packages/angular` — the `@live-angular/core` Angular library;
- `examples/backend` — Phoenix host application;
- `examples/frontend` — Angular counter demo;
- `protocol` — versioned wire contract;
- `docs` — architecture, security, testing and release notes.

> Status: verified local demo and internal milestone. This is not yet a
> production-ready framework and no package has been published.

## Contents

- [English](#english)
- [Magyar](#magyar)

---

# English

## Concepts and design rules

LiveAngular provides a server-side callback lifecycle and explicit JSON-safe
public state for Angular applications that use Phoenix. Angular receives state
snapshots through Signals and remains responsible for rendering, routing and
local UI state.

The project is intentionally not Phoenix LiveView. It does not use
`phoenix_live_view`, HEEx, DOM patching, a custom WebSocket transport or REST
endpoints for view actions.

The important rules are:

- The official Phoenix JavaScript client owns the WebSocket transport.
- One shared Phoenix socket is used per Angular application.
- Each mounted view has one Phoenix Channel process and one unique topic.
- Public state is explicit JSON-safe data.
- Private state and authenticated context never appear in snapshots or replies.
- Authorization is host-owned and deny-by-default.
- Protocol v1 uses full snapshots; patch delivery is deferred to v0.2.
- Mutations are not automatically replayed after disconnect.

## Quick start: local Phoenix demo

### Requirements

The verified environment was:

- Erlang/OTP 29, erts 17.0.5;
- Elixir 1.20.4;
- Node.js 24.23.0;
- npm 11.21.3;
- Phoenix 1.8.19;
- Angular 22.3.3 and TypeScript 6.0.3.

On Windows, use `mix.bat` and `npm.cmd` below. On macOS/Linux, use `mix` and
`npm`. Lockfiles are authoritative for dependency resolution.

### Build and serve the production-style demo

From the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-demo.ps1
```

The script builds `@live-angular/core`, builds the Angular demo, and copies the
hashed browser files to `examples/backend/priv/static/angular`.

Start Phoenix in a second terminal:

```powershell
cd examples/backend
mix.bat phx.server
```

Open <http://localhost:4000/angular/>. The root route `/` is not a demo page;
the Angular application is served under `/angular/`.

Stop the server with `Ctrl+C`. If an Erlang child keeps port 4000 open on
Windows, inspect and stop the exact listener:

```powershell
Get-NetTCPConnection -LocalPort 4000 -State Listen |
  Select-Object LocalAddress,LocalPort,OwningProcess
Stop-Process -Id <listener-pid> -Force
```

### Run the transport acceptance test

Keep the backend running on port 4000, then run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\t1-acceptance.ps1
```

The script verifies CSRF-protected socket authentication, unauthorized view
joins, malformed payload rejection, event reply/snapshot correlation, and the
absence of private session/context data from HTTP and WebSocket frames.

For browser acceptance, open `/angular/` in two tabs. Each tab must have an
independent counter. Test increment, reset, server stop, disconnected status,
server restart and reconnect. A restart intentionally remounts in-memory state,
so a counter may return to zero.

## Development workflows

### Elixir library

```powershell
cd packages/phoenix_live_angular
mix.bat deps.get
mix.bat format --check-formatted
mix.bat compile --warnings-as-errors
mix.bat test
```

The tests cover state helpers, public/private separation, registry and
authorization, channel lifecycle, event replies, PubSub, resync, limits, rate
limiting and cleanup.

### Angular library

```powershell
cd packages/angular
npm.cmd ci
npm.cmd test -- --watch=false
npm.cmd run build -- --configuration production
```

The generated package is written to `packages/angular/dist/live-angular` and
exports the library's ref and transport APIs.

### Phoenix playground backend

```powershell
cd examples/backend
mix.bat deps.get
mix.bat format --check-formatted
mix.bat compile --warnings-as-errors
mix.bat test
mix.bat phx.server
```

The backend uses a local path dependency to the Elixir library. It exposes
SQLite-backed `/api/auth` registration/login/session endpoints, the
authenticated `/live-angular` socket and an allowlisted `counter` view.

### Angular development server

Build the library first, then start the frontend:

```powershell
cd packages/angular
npm.cmd run build -- --configuration production

cd ..\..\examples\frontend
npm.cmd install
npm.cmd start
```

Open <http://localhost:4200>. The Angular dev server proxies the session
endpoint and Phoenix WebSocket connection to port 4000. Start the backend in a
separate terminal. Rebuild the library after changing it; the demo consumes it
through a local `file:` dependency and does not require publishing.

## Server library usage

A view exposes mount and event callbacks. Conceptually:

```elixir
defmodule MyApp.CounterView do
  use Phoenix.LiveAngular

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:count, 0)
     |> assign_private(:internal_token, "never sent to the browser")}
  end

  def handle_event("increment", _payload, socket) do
    {:noreply, update(socket, :count, &(&1 + 1))}
  end

  def handle_event("reset", _payload, socket) do
    {:noreply, assign(socket, :count, 0)}
  end
end
```

The host must explicitly map a client view key such as `counter` to a trusted
module. Never resolve arbitrary module names or create atoms from client input.
Authorize both the join and every sensitive event.

The wire event shape is:

```json
{"id":"request-1","name":"increment","payload":{}}
```

Replies contain a sanitized result or error. Snapshots contain protocol,
epoch, version and public state only; private assigns, trusted context and
implementation details are excluded.

## Angular library usage

```typescript
interface CounterState {
  readonly count: number;
}

readonly live = injectLiveAngular<CounterState>('counter');
readonly count = this.live.select('count');

increment(): void {
  void this.live.pushEvent('increment').catch(() => undefined);
}
```

The ref exposes Signals and lifecycle helpers:

- `select(key)` reads a state field;
- `status()` reports connection state;
- `connected()` indicates whether events can be sent;
- `error()` exposes the latest sanitized client error;
- `pushEvent(name, payload?)` returns a promise for the Phoenix reply.

Angular dependency injection and `DestroyRef` handle cleanup. Destroying a
component leaves its channel but does not disconnect the shared application
socket. A disconnect can make an event result unknown; mutations are not queued
or replayed automatically.

## Protocol and lifecycle

Protocol v1 topics have the form `la:<view_key>:<instance_id>`. The normal
lifecycle is:

1. authenticate the socket and validate its origin;
2. authorize and join the allowlisted view;
3. run `mount` and return the initial snapshot;
4. process events serially in the channel process;
5. validate and commit public state, then emit a snapshot and reply;
6. process PubSub/server messages through the same validation path;
7. on disconnect, mark the client disconnected and let Phoenix rejoin;
8. on rejoin, replace state with a new epoch and fresh snapshot;
9. on Angular destruction, leave the channel and dispose listeners.

The view process is not durable. Persistence and long-running jobs belong in
application services. Slow external work should not block a channel
indefinitely.

## Security model

Treat every browser as untrusted. The host application is responsible for
socket authentication, origin checks, TLS in production, trusted context,
join/event authorization, expiry/revocation policy and suitable transport,
payload, state, active-view and event-rate limits.

The runtime rejects malformed protocol data, unsafe keys such as `__proto__`,
`constructor` and `prototype`, invalid JSON values, oversized payloads and
unauthorized operations. Errors and telemetry must not expose credentials or
private state.

The demo uses a local SQLite-backed development identity and permissive
development origin settings. It is not a production identity provider.

## Testing and release verification

See [docs/RELEASE_READINESS.md](docs/RELEASE_READINESS.md) for the complete
verification record. The latest verified results are:

- 18 Elixir library tests;
- 9 Phoenix backend tests;
- 7 Angular library tests;
- 1 Angular demo test;
- successful production builds and demo packaging;
- 5 real HTTP/WebSocket T1 acceptance checks.

From the repository root:

```powershell
git diff --check
git status --short
```

There is currently no CI pipeline, automated Playwright suite, package
publication workflow or production deployment configuration.

## Documentation map

| Document | Purpose |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Repository rules and workflow |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Architecture and lifecycle |
| [docs/SECURITY.md](docs/SECURITY.md) | Threat model and security requirements |
| [docs/TESTING.md](docs/TESTING.md) | Test layers and acceptance criteria |
| [docs/TASKS.md](docs/TASKS.md) | Verified milestones |
| [docs/RELEASE_READINESS.md](docs/RELEASE_READINESS.md) | Versions, checks and limitations |
| [protocol/SPECIFICATION.md](protocol/SPECIFICATION.md) | Normative wire protocol |
| [examples/backend/README.md](examples/backend/README.md) | Phoenix playground |
| [examples/frontend/README.md](examples/frontend/README.md) | Angular demo |

## Current limitations

The project is suitable for local development and architectural evaluation,
not production deployment. Open areas include production authentication,
origin/TLS configuration, CI, browser E2E automation, observability,
load-testing, package release workflows, durable application state and the
v0.2 patch protocol.

---

# Magyar

## Mi ez a projekt?

A LiveAngular egy Phoenix és Angular alapú, szerver által vezérelt
állapotkezelő framework. Az Angular felel a renderelésért és a routingért, a
Phoenix Channels pedig a transportért, az autorizációért és a view-nkénti
izolált szerverfolyamatért.

A repository két libraryt és egy futtatható demót tartalmaz:

- `packages/phoenix_live_angular` — Elixir/Phoenix runtime;
- `packages/angular` — az `@live-angular/core` Angular library;
- `examples/backend` — Phoenix host alkalmazás;
- `examples/frontend` — Angular counter demo;
- `protocol` — verziózott wire contract;
- `docs` — architektúra, biztonság, tesztelés és release dokumentáció.

> Aktuális állapot: lokális demo és belső milestone szinten ellenőrzött. Nem
> production-ready framework, és nincs publikált package.

## Alapelvek

A LiveAngular szerveroldali callback-életciklust és explicit, JSON-safe publikus
állapotot ad Angular alkalmazásokhoz, amelyek Phoenixet használnak. Az Angular
Signals snapshotokat kap, és ezekből renderel.

Nem Phoenix LiveView: nincs `phoenix_live_view`, HEEx, DOM patching, saját
WebSocket transport vagy view actionökhöz használt REST endpoint.

Fő szabályok:

- A hivatalos Phoenix JavaScript kliens kezeli a WebSocket transportot.
- Egy Angular alkalmazásnak egy közös Phoenix socketje van.
- Minden mountolt view saját Phoenix Channel processzt és topicot kap.
- A publikus state explicit és JSON-safe.
- A private state és az autentikált context soha nem kerül wire-ra.
- Az authorization host-owned és alapértelmezésben tiltó.
- A protocol v1 teljes snapshotokat használ; a patch v0.2-es feladat.
- Disconnect után a mutationök automatikusan nem kerülnek újraküldésre.

## Gyors indítás

### Környezet

Az ellenőrzött környezet: Erlang/OTP 29, Elixir 1.20.4, Node.js 24.23.0,
npm 11.21.3, Phoenix 1.8.19, Angular 22.3.3 és TypeScript 6.0.3.

Windows alatt a példákban `mix.bat` és `npm.cmd` szerepel. macOS/Linux alatt
ezek helyett `mix` és `npm` használható.

### Production-style lokális demo

A repository gyökeréből:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-demo.ps1
```

A script felépíti az Angular libraryt és a demót, majd a hash-elt fájlokat ide
teszi: `examples/backend/priv/static/angular`.

Backend indítása másik terminálban:

```powershell
cd examples/backend
mix.bat phx.server
```

Nyisd meg: <http://localhost:4000/angular/>. A `/` route nem demo oldal; az
Angular alkalmazás `/angular/` alatt érhető el.

Leállítás: `Ctrl+C`. Ha Windows alatt egy Erlang child tovább foglalja a 4000-es
portot, az exact listenert kell megkeresni és leállítani:

```powershell
Get-NetTCPConnection -LocalPort 4000 -State Listen |
  Select-Object LocalAddress,LocalPort,OwningProcess
Stop-Process -Id <listener-pid> -Force
```

### T1 acceptance

Futó backend mellett, a repository gyökeréből:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\t1-acceptance.ps1
```

A script ellenőrzi a CSRF-védett socketet, az unauthorized join elutasítását,
a hibás payloadot, az authorized event/snapshot folyamatot és azt, hogy private
session/context adat nem jelenik meg a HTTP vagy WebSocket üzenetekben.

Böngészős acceptance-hez nyisd meg az `/angular/` oldalt két tabban. A taboknak
független counterrel kell rendelkezniük. Ellenőrizd az incrementet, resetet,
a backend leállításakor a `disconnected` állapotot, majd az újraindítás utáni
reconnectet. Restart után a memóriabeli state nullára állhat.

## Fejlesztői workflow

### Elixir library

```powershell
cd packages/phoenix_live_angular
mix.bat deps.get
mix.bat format --check-formatted
mix.bat compile --warnings-as-errors
mix.bat test
```

### Angular library

```powershell
cd packages/angular
npm.cmd ci
npm.cmd test -- --watch=false
npm.cmd run build -- --configuration production
```

A generált package helye: `packages/angular/dist/live-angular`.

### Phoenix backend

```powershell
cd examples/backend
mix.bat deps.get
mix.bat format --check-formatted
mix.bat compile --warnings-as-errors
mix.bat test
mix.bat phx.server
```

A backend lokális path dependencyként használja a Phoenix libraryt, és a
`/api/auth`, `/live-angular` valamint az allowlistelt `counter` view részeit
adja.

### Angular dev server

```powershell
cd packages/angular
npm.cmd run build -- --configuration production

cd ..\..\examples\frontend
npm.cmd install
npm.cmd start
```

Nyisd meg: <http://localhost:4200>. A dev proxy a session endpointot és a
Phoenix WebSocket kapcsolatot a 4000-es portra továbbítja. A library módosítása
után újra kell buildelni; publish nem szükséges.

## A libraryk használata

Egy server view mount és event callbackeket biztosít:

```elixir
defmodule MyApp.CounterView do
  use Phoenix.LiveAngular

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:count, 0)
     |> assign_private(:internal_token, "never sent to the browser")}
  end

  def handle_event("increment", _payload, socket) do
    {:noreply, update(socket, :count, &(&1 + 1))}
  end
end
```

A host explicit allowlistben rendeljen egy `counter` view keyt megbízható
modulhoz. Kliens inputból nem szabad tetszőleges modult vagy atomot létrehozni.
Joinkor és minden érzékeny eventnél authorization szükséges.

Az Angular oldalon a view ref Signals-alapú:

```typescript
interface CounterState {
  readonly count: number;
}

readonly live = injectLiveAngular<CounterState>('counter');
readonly count = this.live.select('count');

increment(): void {
  void this.live.pushEvent('increment').catch(() => undefined);
}
```

A ref főbb API-elemei: `select(key)`, `status()`, `connected()`, `error()` és
`pushEvent(name, payload?)`. Az Angular dependency injection és `DestroyRef`
kezeli a cleanupot. A component destroy-ja elhagyja a saját channelt, de nem
bontja le a közös application socketet.

## Biztonság és korlátok

A böngészőt mindig untrusted kliensként kell kezelni. A host felelőssége az
authentication, origin check, production TLS, trusted context, join/event
authorization, lejárat-visszavonás és a megfelelő limitek beállítása.

A runtime elutasítja a hibás protokolladatot, az unsafe kulcsokat (`__proto__`,
`constructor`, `prototype`), az invalid JSON értékeket, a túl nagy payloadot és
az unauthorized műveleteket. A demo fix fejlesztői identityt és permissive
development origin beállítást használ, ezért nem production authentication.

## További dokumentáció és státusz

- [AGENTS.md](AGENTS.md) — repository szabályok;
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — architektúra és lifecycle;
- [docs/SECURITY.md](docs/SECURITY.md) — threat model;
- [docs/TESTING.md](docs/TESTING.md) — tesztelési stratégia;
- [docs/TASKS.md](docs/TASKS.md) — verified milestone-ok;
- [docs/RELEASE_READINESS.md](docs/RELEASE_READINESS.md) — checkek, verziók és korlátok;
- [protocol/SPECIFICATION.md](protocol/SPECIFICATION.md) — wire protocol;
- [examples/backend/README.md](examples/backend/README.md) — Phoenix playground;
- [examples/frontend/README.md](examples/frontend/README.md) — Angular demo.

A projekt jelenleg lokális fejlesztésre és architekturális értékelésre alkalmas,
nem production deploymentre. A fő további területek: production authentication,
CI, browser E2E, observability, load testing, package release workflow, durable
application state és a v0.2 patch protocol.

## License and publication / Licenc és publikálás

Package names, licensing and publication conventions are provisional. Do not
publish to Hex or npm, deploy to production or push a remote branch without an
explicit project decision and release review.

A package nevek, a licencelés és a publikálási konvenciók ideiglenesek. Hex/npm
publikálás, production deployment vagy remote push csak külön release review és
explicit döntés után történhet.
