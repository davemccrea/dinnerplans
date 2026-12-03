---
id: TASK-7
title: Plan an optional lunch on any day of the week
status: done
assignee: []
created_date: '2026-12-03 11:35'
updated_date: '2026-12-03 12:28'
labels:
  - spec
  - family
  - wontfix
dependencies:
  - TASK-6
priority: medium
type: feature
ordinal: 7000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Any day can have a lunch planned as well as its dinner.

**Why:** The family sometimes wants to plan lunches too, and buy for them in the same weekly shop.

## Decisions (grilled 2026-12-03)

- This reverses TASK-3's "one dinner per day; no other meal slots".
- Lunch is **optional per day**. Lunch and dinner are two identical rows under each day: a small label, then the meal or "+ Add", and a × to clear it.
- Lunches come from the **same meal list** as dinners, through the same picker.
- Lunch ingredients go on the **shopping list** like dinners, and each lunch gets its own chip in Shop so it can be left out.
- The **Tonight** card and the "Week sorted" moment stay about **dinner** only.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Any day can be given a lunch, changed or cleared, without affecting its dinner
- [x] #2 Planned lunches' ingredients are on the week's shopping list, and each lunch can be left out from the Shop step
- [x] #3 Tonight and Week sorted still count dinners only
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Each planned meal has a `slot` (lunch or dinner, default dinner), unique per date and slot. The shopping list skips planned meals by id instead of by date, so a lunch and a dinner on the same day can be left out separately. The migration only drops the old one-per-date index; existing plans become dinners.

**Reverted 2026-12-03:** back to one dinner a day, as TASK-3 decided. Lunches made every day two rows long for something that might only be used now and then. The removal migration deletes any planned lunches. The feature can be restored from commit 6fe62cb if wanted later.
<!-- SECTION:NOTES:END -->
