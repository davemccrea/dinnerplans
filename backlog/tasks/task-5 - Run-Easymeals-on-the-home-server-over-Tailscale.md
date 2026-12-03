---
id: TASK-5
title: Run Easymeals on the home server over Tailscale
status: ready-for-human
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 08:16'
labels:
  - spec
  - family
dependencies: []
priority: medium
type: chore
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Easymeals runs on the home server, reachable by the family's phones over Tailscale.

**Why:** The app is only useful once it's on everyone's phone, not on a laptop.

## Decisions (grilled 2026-12-03)

- Docker Compose: the app from Phoenix's generated Dockerfile (`mix phx.gen.release --docker`) plus its own Postgres container.
- Reached over Tailscale only; no login in the app.
- Bring! credentials and the secret key base come from env vars.
- No backups for now (decided 2026-12-03).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 docker compose up starts the app and Postgres on the home server
- [ ] #2 The app is reachable from a phone on the tailnet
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
<!-- COMMENTS:END -->
