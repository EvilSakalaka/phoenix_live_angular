# LiveAngular demo frontend

This is the D2 Angular demo for the authenticated Phoenix playground.

## Local development

From the repository root:

```text
cd packages/angular
npm.cmd run build -- --configuration production
cd ../../examples/frontend
npm.cmd install
npm.cmd start
```

In a second terminal, start the backend:

```text
cd examples/backend
mix.bat phx.server
```

Open `http://localhost:4200`. The app has a public landing page and navigation,
registration and login forms, and protected Counter and About pages. It first
bootstraps a CSRF token and current session through `/api/auth`, then connects
to `/live-angular` through the official Phoenix client used by
`@live-angular/core`.

The Angular development server proxies `/api` to `http://localhost:4000` and
enables websocket forwarding for the Phoenix socket.

The frontend consumes the library from
`../../packages/angular/dist/live-angular` using a local `file:` dependency;
publishing is not required. Rebuild the library after changing it.

The demo uses SQLite-backed Phoenix session authentication. It is still a
development integration and is not a production identity provider.

## T1 acceptance checks

With the backend running on port 4000, run the real HTTP and Phoenix websocket
acceptance checks from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\t1-acceptance.ps1
```

The script verifies CSRF-protected socket authentication, the initial join
snapshot, an increment reply, and that private session/context data is absent
from HTTP and websocket payloads.

For browser acceptance, open `http://localhost:4000/angular/` in two tabs and
verify that each tab has its own counter, increment/reset work, and no private
fields appear in browser network frames. Stop the backend and confirm both
tabs show `disconnected`; restart it and confirm both reconnect and receive a
fresh snapshot. A backend restart intentionally remounts in-memory state, so
the counter may return to zero.

## Production-style Phoenix hosting

To build the Angular library and copy the hashed production files into the
Phoenix host's `priv/static/angular` directory, run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-demo.ps1
```

Then start the backend and open `http://localhost:4000/angular/`. Phoenix
serves static assets directly and uses the Angular shell only for HTML
navigation under `/angular/`; missing assets and API paths remain 404s. The
generated files are ignored by git. Re-run the script after frontend or
library changes.
