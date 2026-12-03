# Easymeals

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

People sign in with their Bring! email and password; each Bring! account gets its own meals, plan and staples. Only emails in `ALLOWED_EMAILS` (comma-separated) may sign in: copy `.env.example` to `.env` and add yours (`just dev` loads it). To invite someone, add their Bring! email and restart the app.

## Running on the home server

The server must be on the tailnet with Docker installed.

1. Clone the repo, copy `.env.example` to `.env` and fill in every value. Make `SECRET_KEY_BASE` with `mix phx.gen.secret` (or `openssl rand -base64 48`). `PHX_HOST` is the server's MagicDNS name, e.g. `homeserver.tail1234.ts.net`.
2. `docker compose up -d --build` builds the app, starts Postgres and runs migrations.
3. `tailscale serve --bg 4000` publishes the app on `https://<PHX_HOST>` to the tailnet only. The container port is bound to the server's localhost, so nothing else can reach it.
4. Open `https://<PHX_HOST>` on a phone on the tailnet and sign in with your Bring! account. Signing in syncs your Bring! lists.

To update: `git pull && docker compose up -d --build`. There are no backups yet; the data lives in the `db` Docker volume.

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://phoenix.hexdocs.pm/overview.html
* Docs: https://phoenix.hexdocs.pm
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
