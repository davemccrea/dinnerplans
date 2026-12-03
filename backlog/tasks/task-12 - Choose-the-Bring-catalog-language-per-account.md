---
id: TASK-12
title: Choose the Bring! catalog language per account
status: ready-for-agent
assignee: []
created_date: '2026-12-03 13:04'
labels:
  - spec
  - family
dependencies:
  - TASK-11
priority: low
type: feature
ordinal: 10000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Each account sees Bring! item names in its own language.

**Why:** Friends who use Bring! in another language, such as German, would otherwise see English item names that don't match their own lists.

## Decisions (grilled 2026-12-03)

- **Only Bring! item names change.** The app's own text stays English, with no gettext translations.
- **Default:** a new account starts in the language from its Bring! user settings if Bring! gives one, otherwise en-GB.
- **Settings has a language picker** listing the locales Bring! publishes catalogs for. Changing it syncs the catalog again in that language. Meals keep their ingredients, because items are keyed by Bring!'s language-neutral key, and `Ingredient.names` is already a map keyed by locale.
- The `x-bring-country` header follows the chosen locale instead of always being GB.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A new account's catalog is in its Bring! language, or en-GB when Bring! gives none
- [ ] #2 Changing the language in Settings shows every ingredient in the new language, and existing meals keep their ingredients
- [ ] #3 The app's own text stays English
<!-- AC:END -->
