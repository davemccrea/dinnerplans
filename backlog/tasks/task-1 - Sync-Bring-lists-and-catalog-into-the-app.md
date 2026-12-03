---
id: TASK-1
title: Sync Bring! lists and catalog into the app
status: done
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 08:21'
labels:
  - spec
  - family
dependencies: []
modified_files:
  - lib/easymeals/bring/client.ex
  - lib/easymeals/kitchen.ex
  - lib/easymeals/kitchen/bring_list.ex
  - lib/easymeals/kitchen/ingredient.ex
  - lib/easymeals/kitchen/sync_bring.ex
  - lib/easymeals_web/live/settings_live.ex
  - lib/easymeals_web/components/layouts.ex
  - lib/easymeals/application.ex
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
- [x] #1 Settings lists every Bring! list and saves the chosen default
- [x] #2 Sync runs at start, daily via Oban and on Sync now
- [x] #3 Ingredients exist for the en-GB Bring! catalog, keyed by Bring! key
- [x] #4 A list deleted in Bring! disappears and its ingredients fall back to the default
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Verified: the en-GB catalog at web.getbring.com/locale/catalog.en-GB.json keys items by German itemId (e.g. `Ananas` → Pineapple).

Not verified: the authenticated endpoints (POST /rest/v2/bringauth, GET /rest/bringusers/{uuid}/lists, PUT /rest/v2/bringlists/{uuid}/items). There were no credentials, so they follow the open-source bring-api libraries and are tested against a Req.Test stub.

Shape: domain `Easymeals.Kitchen` with `BringList` (Bring! uuid as the primary key, a `default` flag) and `Ingredient` (`key`, `names` map per locale, `custom_name`, `store_list_id` where nil means the default list; the FK nilifies when a list is deleted). The `:sync` generic action runs from a Task at app start, an AshOban schedule at 04:00 daily and the Settings page's Sync now. When no list is the default, sync makes the first list the default.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-03 08:07

---

Left for David: put BRING_EMAIL and BRING_PASSWORD in `.env`, run `just dev`, open /settings and press Sync now. Check the lists appear and pick Lidl as the default. If Bring! rejects the login or list calls, the client is in lib/easymeals/bring/client.ex.

---

author: @claude
created: 2026-12-03 08:21

---

Verified against the real account on 2026-12-03: login and list reads work. Sync stored Lidl (default) and Home, plus 370 en-GB catalog ingredients.

---
<!-- COMMENTS:END -->
