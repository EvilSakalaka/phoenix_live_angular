# R1 release readiness

Status: verified local milestone, not a production release and not published.

## Verification

The following checks passed on 2026-12-16:

| Area | Checks | Result |
| --- | --- | --- |
| Elixir library | `mix.bat format --check-formatted`, `mix.bat compile --warnings-as-errors`, `mix.bat test` | 18 tests passed |
| Phoenix demo backend | The same three Mix checks | 9 tests passed |
| Angular library | `npm.cmd test -- --watch=false`, production build | 3 files / 7 tests passed |
| Angular demo | `ng test --watch=false`, production build | 1 test passed; 328.68 kB initial bundle |
| Demo packaging | `scripts/build-demo.ps1` | Angular output copied to `examples/backend/priv/static/angular` |
| T1 transport acceptance | `scripts/t1-acceptance.ps1` against a running Phoenix server | 5 acceptance checks passed |
| Repository hygiene | `git diff --check` | Passed |

The Mix checks require a writable temporary directory in this Windows
environment because the configured user temp path is a file. The verification
used the repository-local `.tmp-r1-mix` directory and removed it afterwards.

## Actual tool and dependency versions

- Windows runtime: Erlang/OTP 29 (erts 17.0.5), Elixir 1.20.4, Node.js 24.23.0, npm 11.21.3.
- Phoenix 1.8.19, Bandit 1.16.0, Phoenix PubSub 2.4.1, Plug 1.20.6, WebSock 0.5.4.
- Angular 22.3.3, Angular CLI/build 22.3.1, TypeScript 6.0.3, RxJS 7.8.2, Vitest 4.1.12, jsdom 28.1.0.
- The demo consumes `@live-angular/core` from the local production build; it is not an npm registry dependency.

## Readiness decision

The repository is ready for a repeatable local demo and internal milestone
handoff. It is not ready for production deployment or publication.

Remaining limitations and follow-ups:

- The demo uses local SQLite-backed registration/session authentication; it is not a production identity provider or account-recovery flow.
- Development origin settings are permissive. A deployment must configure allowed origins, TLS and the real authentication boundary.
- View state is in memory. Backend restart or reconnect starts from a fresh snapshot; there is no persistence or automatic mutation replay.
- Protocol v1 currently sends full snapshots; patch delivery is deferred.
- Browser two-tab and disconnect/reconnect behavior is a manual acceptance flow. The repository has no automated Playwright/browser runner; the scripted T1 check covers the real HTTP/WebSocket transport and security assertions.
- There is no CI/release packaging or registry publication workflow yet. No Hex or npm package was published during R1.
- `npm ls` reports the local generated `file:` package as `invalid` because the built package has its generated `0.0.1` version while the workspace source is not a registry installation; the demo build and tests still pass.
- Windows Phoenix development may show the symlink warning unless the terminal is permitted to create symlinks.

No remote push, package publication or dependency upgrade was performed.
