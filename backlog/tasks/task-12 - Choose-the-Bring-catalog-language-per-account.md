---
id: TASK-12
title: Choose English or Swedish for the app and Bring! items per account
status: done
assignee: []
created_date: '2026-12-03 13:04'
updated_date: '2026-12-04 09:29'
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
Each account picks English or Swedish. The choice sets both the app's own text and the Bring! item names.

**Why:** Swedish-speaking family and friends want the app and their ingredients in Swedish, matching their Bring! lists.

## Decisions (grilled 2026-12-03, revised 2026-12-04)

- **The choice is per account**, made in Settings, and sets both the app text (gettext `en` / `sv`) and the Bring! catalog names. It replaces the 2026-12-03 decision that the app text stays English.
- **Only English (en-GB) and Swedish (sv-SE)** are offered, not every Bring! catalog.
- **Default:** a new account starts in Swedish if its Bring! user locale is Swedish, otherwise en-GB. A returning account keeps its choice.
- Sync stores both catalogs' names in `Ingredient.names`, so switching language needs no extra fetch. Meals keep their ingredients, because items are keyed by Bring!'s language-neutral key.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A new account starts in its Bring! language (Swedish), or en-GB otherwise
- [x] #2 Settings switches between English and Svenska; the app text and every ingredient name change, and existing meals keep their ingredients
<!-- AC:END -->
