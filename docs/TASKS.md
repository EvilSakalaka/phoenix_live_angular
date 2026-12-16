# Implementation backlog
All tasks unverified; inspect existing work first. Complete in order unless dependencies require otherwise.

- [x] A0 Audit scaffold, versions, git status, baseline checks; record failures.
- [x] S1 View Socket, State helpers, behaviour and unit tests.
- [x] S2 Registry, trusted host context, explicit authorization contract and protocol validation.
- [x] S3 Generic Channel join/mount/event/reply/snapshot; test isolation and private exclusion.
- [x] S4 handle_info, PubSub, leave/crash, resync and limits; channel tests.
- [x] C1 Angular package metadata, shared Phoenix connection manager, unique topics.
- [x] C2 Ref API, Signals, event promises, DestroyRef, status and reconnect handling; unit tests.
- [x] D1 Phoenix playground counter with authenticated demo socket and local library dependency.
- [x] D2 Angular demo in existing workspace or existing frontend; consume local built library without publishing.
- [x] D3 Static production hosting and dev proxy; document exact commands.
- [x] T1 Real browser integration and security acceptance tests from TESTING.md.
- [x] R1 Verify all checks, document versions, remaining limitations and release readiness. No publication.

## Verified progress

- 2026-12-16: A0 and S1 verified. Server `mix.bat format --check-formatted`,
  `mix.bat compile --warnings-as-errors`, and `mix.bat test` pass (5 tests).
  The playground `mix.bat deps.get` and `mix.bat test` pass (2 tests). Angular
  `npm.cmd ci`, `npx.cmd ng build live-angular`, and `npm.cmd test -- --watch=false`
  pass (1 test file, 1 test). Initial PowerShell `mix`/`npm` shim execution was
  blocked by execution policy; checks were rerun with direct shims and local
  temp/cache paths. `npm ci` reports 16 audit findings (15 moderate, 1 high);
  no dependency upgrade was made.
- 2026-12-16: S2 verified. Server `mix.bat format --check-formatted`,
  `mix.bat compile --warnings-as-errors`, and `mix.bat test` pass (9 tests).
  The registry is allowlist-only, authorization defaults to deny-all, trusted
  context is private, and protocol v1 join/event/topic validation rejects
  unsupported versions, unsafe keys, malformed identifiers, and invalid JSON
  values.
- 2026-12-16: S3 verified. Server `mix.bat format --check-formatted`,
  `mix.bat compile --warnings-as-errors`, and `mix.bat test` pass (13 tests).
  The generic channel now performs validated joins, mounts, event authorization,
  serial callback execution, native replies, full snapshots, and process-local
  state isolation without exposing private state or trusted context.
- 2026-12-16: S4 verified. Server `mix.bat format --check-formatted`,
  `mix.bat compile --warnings-as-errors`, and `mix.bat test` pass (18 tests).
  `handle_info`/PubSub updates, resync with epoch checks, terminate cleanup,
  crash termination, payload/state bounds, and event rate limiting are covered
  by Phoenix ChannelTest fixtures.

For each task: inspect, implement, test, report. Mark complete only with evidence. Stop and ask on architectural conflicts.

- 2026-12-16: D1 verified. The Phoenix playground now uses the local
  `phoenix_live_angular` path dependency, an authenticated session-backed
  `/live-angular` socket, an allowlisted `counter` view and explicit join/event
  authorization. Backend `mix.bat format --check-formatted`,
  `mix.bat compile --warnings-as-errors`, and `mix.bat test` pass (5 tests).
- 2026-12-16: D2 verified. `examples/frontend` is an Angular 22 demo that
  consumes the production-built `@live-angular/core` through a local `file:`
  dependency, bootstraps the signed demo session, and renders the server
  counter through the Signals ref API. Frontend `ng test --watch=false` and
  production `ng build` pass (1 test).
- 2026-12-16: D3 verified. The Angular build can be copied into the Phoenix
  host's `priv/static/angular` directory with `scripts/build-demo.ps1` and is
  served at `/angular/`. The SPA fallback is limited to HTML navigation, while
  missing assets and API paths remain 404s; the development proxy remains
  available through `examples/frontend/proxy.conf.json`.
- 2026-12-16: T1 verified. `scripts/t1-acceptance.ps1` exercises the real
  Phoenix HTTP session and websocket transport, rejects socket connections
  without CSRF, validates join/event/snapshot correlation, and checks that
  private session/context data is absent from responses and frames. Browser
  checks cover two independent tabs and disconnect/reconnect behavior; the
  frontend README records the exact manual steps.
- 2026-12-16: R1 verified. Library, backend, Angular, demo build, repository
  hygiene and real transport acceptance checks pass. Actual runtime/dependency
  versions and the local-demo-only readiness decision are recorded in
  `docs/RELEASE_READINESS.md`; no package publication or remote push was done.
