---
id: TASK-4
title: 'Send the week''s shopping list to Bring!, each item to its shop''s list'
status: done
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 08:23'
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
- [x] #1 The week view shows merged ingredients grouped by store
- [x] #2 Changing an item's store is remembered for that ingredient
- [x] #3 Send to Bring! adds every item to its store's list
- [x] #4 A failed send shows an error and the list as copyable text
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
`Easymeals.Kitchen.ShoppingList` merges the week's rows by ingredient (amounts joined with " + "), groups them by `store_list || default list` and sends one batch PUT per list (`/v2/bringlists/{uuid}/items`, operation TO_PURCHASE, itemId = Bring! key or custom name, spec = amount). It stops at the first failing list; the error box shows the reason and a read-only textarea with the whole list. The store picker saves `store_list_id` on the ingredient. Tested against the Req.Test stub only.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-03 08:13

---

Left for David: with real Bring! credentials, plan a couple of meals, press Send to Bring! and check in the Bring! app that the items land on the right lists with their amounts and catalog icons. Then press it again and check amounts are overwritten, not duplicated.

---

author: @claude
created: 2026-12-03 08:23

---

Verified against the real account on 2026-12-03: two sends of Zwiebeln "1 + 2" and a custom "Easymeals test" to Lidl left exactly one of each on the list with its amount. The batch PUT works and repeating it overwrites rather than duplicates. The test items are still on Lidl for David to remove.

---
<!-- COMMENTS:END -->
