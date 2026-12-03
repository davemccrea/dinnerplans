---
id: TASK-5
title: Reach Easymeals from anywhere through a Cloudflare Tunnel
status: ready-for-agent
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 13:04'
labels:
  - spec
  - family
dependencies:
  - TASK-11
priority: medium
type: chore
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Easymeals runs on the home server and friends and family reach it at a subdomain of David's Cloudflare domain, from any phone.

**Why:** The app is only useful once it's on everyone's phone, and friends shouldn't have to join the tailnet.

## Decisions (grilled 2026-12-03)

- Docker Compose: the app from Phoenix's generated Dockerfile (`mix phx.gen.release --docker`) plus its own Postgres container. (Done.)
- Bring! credentials and the secret key base come from env vars. (Superseded by TASK-11: Bring! credentials are per account.)
- No backups for now.
- **Revised 2026-12-03:** the "no login, Tailscale only" decision is replaced. TASK-11 adds sign-in, and this task depends on it so the app is never public without a login.
- **A `cloudflared` container in `compose.yml`** runs a named tunnel to `app:4000`, using a tunnel token from `.env`. Nothing is opened on the router. There's no Cloudflare Access in front: the app's sign-in is the only gate.
- **The tunnel replaces `tailscale serve` for the app.** `PHX_HOST` is the tunnel hostname, so LiveView's origin check needs only that host. Tailscale stays for SSH.
- Creating the tunnel and its public hostname in the Cloudflare dashboard is David's job; the README says how.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 docker compose up starts the app and Postgres on the home server
- [ ] #2 docker compose up also starts cloudflared from a tunnel token in .env, and the README explains creating the tunnel and hostname and drops the tailscale serve step
- [ ] #3 The app is reachable and signs in from a phone off the tailnet, LiveView included
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Generated with `mix phx.gen.release --docker`. `compose.yml` runs the app (migrate, then server) and `postgres:17` with a named volume. The app port is bound to 127.0.0.1 (`PORT`, default 4000), and `tailscale serve --bg 4000` publishes it over HTTPS to the tailnet. This matches the generated prod url (https, port 443, `PHX_HOST`), so LiveView's origin check passes. Checked on David's Mac with throwaway values: the image builds, migrations run, and /, /meals, /meals/new, /settings and the CSS return 200. Bring!'s login answered 400 to fake credentials, so the endpoint exists. Steps are in the README.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-03 08:16

---

Left for David: on the home server, follow README → Running on the home server (fill .env, `docker compose up -d --build`, `tailscale serve --bg 4000`), then open https://<PHX_HOST> on a phone on the tailnet (AC #2).

---

author: @claude
created: 2026-12-03 13:04

---

Reworked after grilling on 2026-12-03: Cloudflare Tunnel instead of Tailscale, after TASK-11 adds accounts. Once the compose and README changes land, AC #3 is David's: create the tunnel in the dashboard, put its token in .env, and check from a phone on mobile data.

---
<!-- COMMENTS:END -->
