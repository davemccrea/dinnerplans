---
id: TASK-1
title: Sync Bring! lists and catalog into the app
status: ready-for-agent
assignee: []
created_date: '2026-12-03 07:53'
labels:
  - spec
  - family
dependencies: []
priority: high
type: feature
ordinal: 1000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The app knows the family's Bring! lists and Bring!'s item catalog, and Settings says which list is the default.

**Why:** Every other feature keys ingredients and shops off Bring!: ingredients are Bring! catalog items so they land in Bring! with the right icon, and each one goes to a shop's list.

## Decisions (grilled 2026-12-03)

- Stack: add AshPostgres, and Oban through AshOban.
- Bring! is reached through its unofficial API with Req. Email and password live in env vars (`BRING_EMAIL`, `BRING_PASSWORD`), never in the database.
- A Settings page has a "Sync now" button and a radio choice of default list (Lidl). Every synced list is a store option; no "use as store" checkbox for now.
- Sync runs at app start, daily through an AshOban cron trigger, and on "Sync now". It fetches the lists and the catalog.
- A list deleted in Bring! disappears on the next sync; ingredients pointing at it fall back to the default list.
- Ingredients are Bring! catalog items, identified by their Bring! key, with display names stored per language. v1 loads UK English (en-GB) only; Swedish is a later second catalog download plus a gettext file.
- Each ingredient has one store list, shared across all meals, defaulting to the default list.
- Custom ingredients (not in the catalog, e.g. "Gochujang") are allowed; they have no key and keep their typed name in every language.
- No page for managing ingredients.
- All UI text goes through gettext from day one.

## To verify while building

- That Bring! keys catalog items by a German key (e.g. `Zwiebeln`) translated per list language, as the open-source libraries suggest, and which endpoints serve the lists and the en-GB catalog.

**Risk:** the API and catalog are unofficial; if Bring! changes them, sync breaks.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Settings lists every Bring! list and saves the chosen default
- [ ] #2 Sync runs at start, daily via Oban and on Sync now
- [ ] #3 Ingredients exist for the en-GB Bring! catalog, keyed by Bring! key
- [ ] #4 A list deleted in Bring! disappears and its ingredients fall back to the default
<!-- AC:END -->
