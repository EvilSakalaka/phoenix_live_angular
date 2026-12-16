# LiveAngular
A proposed server-driven state framework for Phoenix and Angular. Two independently publishable libraries in one repository. Not yet a verified production framework.

## Repository
- `packages/phoenix_live_angular`: Elixir Mix library
- `packages/angular`: Angular workspace, `projects/live-angular` library
- `examples/backend`: Phoenix host application
- `examples/frontend`: Angular counter demo consuming the local built library
- `docs/`: architecture and implementation guidance
- `protocol/`: wire contract

Start with [AGENTS.md](AGENTS.md) and [TASKS](docs/TASKS.md). Architecture: [ARCHITECTURE](docs/ARCHITECTURE.md). Package names and MIT license are provisional; do not publish without verification.
Release verification and current limitations: [RELEASE_READINESS](docs/RELEASE_READINESS.md).

## Baseline checks
From `packages/phoenix_live_angular`: `mix deps.get`, `mix format --check-formatted`, `mix compile --warnings-as-errors`, `mix test`.
From `packages/angular`: `npm ci` if lockfile exists, otherwise inspect setup; `npx ng build live-angular`; inspect configured test target and run non-watch tests.
From playground backend: `mix deps.get`, `mix test`, `mix phx.server` when ready. The host should use a local path dependency to the Elixir library. Document actual demo commands after implementation. No Node runtime is required in production for a static Angular build.

For the production-style local demo, run
`powershell -ExecutionPolicy Bypass -File .\scripts\build-demo.ps1` from the
repository root, then start `examples/backend` and open
`http://localhost:4000/angular/`. Development uses `examples/frontend` with
`npm.cmd start` and its Phoenix websocket proxy.
