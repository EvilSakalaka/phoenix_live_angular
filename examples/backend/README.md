# Backend

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

The playground uses Phoenix's session-based authentication with a SQLite
database. The JSON endpoints under `/api/auth` provide CSRF bootstrap,
registration, login, logout and current-user lookup. The authenticated Phoenix
socket at `/live-angular` uses the same session cookie. The allowlisted
`counter` view accepts `increment` and `reset` events.

Run `mix setup` to create and migrate `backend_dev.db`. Passwords are stored as
salted PBKDF2-SHA256 hashes using OTP crypto primitives.

The backend uses the local `phoenix_live_angular` path dependency declared in
`mix.exs`; no package publishing is required.

Ready to run in production? Please [check our deployment guides](https://phoenix.hexdocs.pm/deployment.html).

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://phoenix.hexdocs.pm/overview.html
* Docs: https://phoenix.hexdocs.pm
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
