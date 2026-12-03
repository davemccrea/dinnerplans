---
id: TASK-5
title: Run Easymeals on the home server over Tailscale
status: ready-for-agent
assignee: []
created_date: '2026-12-03 07:53'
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
- [ ] #1 docker compose up starts the app and Postgres on the home server
- [ ] #2 The app is reachable from a phone on the tailnet
<!-- AC:END -->
