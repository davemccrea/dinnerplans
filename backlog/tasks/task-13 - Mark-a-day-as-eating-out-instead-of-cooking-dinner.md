---
id: TASK-13
title: Mark a day as eating out instead of cooking dinner
status: done
assignee: []
created_date: '2026-12-03 15:27'
updated_date: '2026-12-03 15:30'
labels:
  - spec
  - family
dependencies:
  - TASK-3
  - TASK-6
priority: medium
type: feature
ordinal: 11000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A day's dinner can be "Eating out" instead of a meal.

**Why:** Some nights nobody cooks at home. The plan should say so, rather than leave the day looking unplanned.

## Decisions (grilled 2026-12-03)

- "Eating out" is a fixed option at the **top of the meal picker**, above the meal list. The day row then reads "Eating out", with the usual × to clear it.
- It is **not a meal**: it doesn't appear in the Meals list or in last-cooked stats, and it adds nothing to the shopping list.
- A night out **counts as planned** for the 7/7 progress and the "Week sorted" moment.
- The **Tonight** card shows "Eating out" with no recipe links or files.
- **No note** (e.g. a restaurant name) for now.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Any day's dinner can be set to Eating out from the picker, then changed to a meal or cleared
- [x] #2 A night out counts toward the planned count and Week sorted, and adds nothing to the shopping list
- [x] #3 Tonight shows Eating out when tonight is a night out
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
A planned day has an `eating_out` flag (default false) alongside its nullable meal. Planning a meal or clearing the day upserts it back to false. In the week view a day's dinner is a meal, `:eating_out` or nil, so the planned count and Week sorted pick it up unchanged. The shopping list already skips days without a meal. Set it with `Kitchen.plan_day!(date, nil, %{eating_out: true}, scope: _)`: an optional positional argument would swallow the keyword opts.
<!-- SECTION:NOTES:END -->
