# DinnerPlans

Plan the week's dinners and send what you need to your Bring! shopping list.

Sign in with a Bring! account. Each account has its own meals, week plan and staples. Only emails listed in `ALLOWED_EMAILS` can sign in.

## Develop

Needs Elixir, Postgres and [just](https://github.com/casey/just).

```sh
cp .env.example .env   # add your Bring! email to ALLOWED_EMAILS
mix setup
just dev               # http://localhost:4000
```

`just` lists the other commands. Run `mix precommit` before committing.

## Deploy (home server)

Needs Docker and a Cloudflare Tunnel.

1. In Cloudflare Zero Trust, create a tunnel with a public hostname (e.g. `dinnerplans.example.com`) pointing to `http://app:4000`.
2. On the server:

```sh
cp .env.example .env   # fill in every value; SECRET_KEY_BASE from `mix phx.gen.secret`,
                       # PHX_HOST is the public hostname, TUNNEL_TOKEN from the tunnel
docker compose up -d --build
```

Open `https://<PHX_HOST>`.

Deploy from your machine: `just deploy` (bumps the version, tags, pushes and updates the server). On the server itself: `just update` (or `git pull && docker compose up -d --build` without just)

There are no backups. Data lives in the `db` Docker volume.

To invite someone, add their Bring! email to `ALLOWED_EMAILS` and restart.
