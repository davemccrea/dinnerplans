---
id: TASK-4
title: 'Send the week''s shopping list to Bring!, each item to its shop''s list'
status: ready-for-agent
assignee: []
created_date: '2026-12-03 07:53'
labels:
  - spec
  - family
dependencies:
  - TASK-1
  - TASK-3
priority: high
type: feature
ordinal: 4000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
One button on the week view sends the week's merged shopping list to Bring!, each item to its own shop's list.

**Why:** Typing the week's ingredients into Bring! by hand is the chore this app exists to remove. At the shop we tick off in Bring! what we already have.

## Decisions (grilled 2026-12-03)

- The week view shows the shopping list grouped by store: the ingredients of every planned meal, merged by ingredient, with amounts joined as text ("1 + 2"). No unit maths.
- Each item has a store picker; a change is remembered for that ingredient everywhere.
- Everything is sent; nothing is ticked off in the app (the family ticks off in Bring! at the cupboard).
- "Send to Bring!" sends each item by its Bring! key (custom items by name) with the amount as the specification, to its store's list.
- The send runs directly while you wait, not through Oban.
- Pressing again overwrites amounts on items already on the list; it doesn't duplicate them.
- If the send fails, show an error and the list as copyable text to paste into Bring! by hand.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The week view shows merged ingredients grouped by store
- [ ] #2 Changing an item's store is remembered for that ingredient
- [ ] #3 Send to Bring! adds every item to its store's list
- [ ] #4 A failed send shows an error and the list as copyable text
<!-- AC:END -->
