# Angular dependency map

Status: verified static dependency map, 2026-12-17.

This document covers the reusable Angular library and the `examples/frontend`
demo. It separates TypeScript module imports from Angular dependency-injection
providers because an import cycle and an `NG0200` DI cycle are different
failures.

## 1. Package-level graph

```mermaid
flowchart LR
  Demo["examples/frontend"] --> Core["@live-angular/core"]
  Demo --> Angular["Angular 22.3.3"]
  Core --> Angular
  Core --> Phoenix["phoenix JS client"]
  Backend["Phoenix backend :4000"] -. "HTTP /api + websocket /live-angular" .-> Demo
```

The frontend uses a local `file:` dependency that resolves to
`packages/angular/dist/live-angular`. `npm ls @angular/core --all` reports one
deduplicated Angular 22.3.3 instance in the demo.

## 2. Library module graph

```mermaid
flowchart TD
  Public["public-api.ts"] --> Marker["live-angular.ts"]
  Public --> Transport["live-angular-transport.ts"]
  Public --> Ref["live-angular-ref.ts"]
  Ref --> Transport
  Transport --> Phoenix["phoenix.Socket"]
  Marker --> Angular["@angular/core"]
  Transport --> Angular
  Ref --> Angular
```

Static result: no TypeScript import cycle exists in the library. The only
library back-edge is the intentional `Ref -> Transport` dependency so a view
reference can use the shared connection manager.

## 3. Demo module graph

```mermaid
flowchart TD
  Main["main.ts"] --> Config["app.config.ts"]
  Main --> App["app.component.ts"]
  Main --> Routes["app.routes.ts"]
  Config --> Auth["auth.service.ts"]
  Config --> Core["provideLiveAngular()"]
  App --> Auth
  App --> Router["Angular Router"]
  Routes --> Guard["auth.guard.ts"]
  Routes --> Home["home-page"]
  Routes --> Login["login-page"]
  Routes --> Register["register-page"]
  Routes --> Counter["counter-page"]
  Routes --> About["about-page"]
  Guard --> Auth
  Login --> Auth
  Register --> Auth
  Counter --> Core
```

Static result: no demo TypeScript import cycle exists. `AuthService` is a leaf
dependency from the demo's perspective; it does not import routing,
`app.config.ts`, or LiveAngular.

## 4. Angular DI graph

This is the relevant provider graph, not an ES module graph:

```mermaid
flowchart TD
  Bootstrap["Application bootstrap"] --> AppConfig["appConfig"]
  AppConfig --> AuthInitializer["provideAppInitializer"]
  AuthInitializer --> AuthService["AuthService"]
  AppConfig --> LAProviders["provideLiveAngular(config)"]
  LAProviders --> ConfigToken["LIVE_ANGULAR_CONFIG"]
  LAProviders --> Manager["LiveAngularConnectionManager"]
  Manager --> ConfigToken
  Manager --> PhoenixSocket["Phoenix Socket"]
  Counter["CounterPageComponent"] --> Manager
  Counter --> DestroyRef["DestroyRef"]
  Counter --> Ref["LiveAngularRef"]
  Ref --> Manager
```

Expected provider invariant:

```text
LiveAngularConnectionManager -> LIVE_ANGULAR_CONFIG -> plain config value
```

There must be no provider path from `LIVE_ANGULAR_CONFIG` or the manager back
to `CounterPageComponent`, `AppComponent`, `AuthService`, or the router.

## 5. Current cycle finding

The static import graph and the package graph do not contain a cycle. The
reported `NG0200` therefore cannot be explained by a normal TypeScript import
cycle. It is a runtime Angular DI/provider-resolution problem involving the
`LiveAngularConnectionManager` token.

The next diagnostic should run the production provider configuration in an
actual bootstrapped application and inspect the resolved provider records. In
particular, verify that:

1. `provideLiveAngular()` is registered exactly once;
2. no component, test override, or environment provider registers the manager
   a second time;
3. the loaded `@live-angular/core` bundle is the same build as
   `packages/angular/dist/live-angular`;
4. the manager provider resolves a plain config value and does not call
   `inject()` from a deferred callback.

The map deliberately does not claim that the runtime issue is fixed. It narrows
the problem from module imports to Angular provider registration and runtime
bundle loading.
