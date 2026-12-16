# Backend

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

The D1 playground exposes an authenticated Phoenix socket at `/live-angular`.
For local development, first create the signed demo session with
`GET /demo/session`; the browser client in D2 will do this before opening the
socket. The allowlisted `counter` view accepts `increment` and `reset` events.

The backend uses the local `phoenix_live_angular` path dependency declared in
`mix.exs`; no package publishing is required.

Ready to run in production? Please [check our deployment guides](https://phoenix.hexdocs.pm/deployment.html).

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://phoenix.hexdocs.pm/overview.html
* Docs: https://phoenix.hexdocs.pm
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
