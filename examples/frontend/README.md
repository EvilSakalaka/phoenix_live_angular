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

Open `http://localhost:4200`. The app first calls `/demo/session` to establish
the signed local demo session, then connects to `/live-angular` through the
official Phoenix client used by `@live-angular/core`.

The Angular development server proxies both paths to `http://localhost:4000`
and enables websocket forwarding for the Phoenix socket.

The frontend consumes the library from
`../../packages/angular/dist/live-angular` using a local `file:` dependency;
publishing is not required. Rebuild the library after changing it.

This demo uses the fixed local `user_id: 7` backend session from D1 and is not
production authentication.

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
