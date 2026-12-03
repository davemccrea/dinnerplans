---
id: TASK-3
title: Plan a dinner for each day of the week
status: done
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 08:12'
labels:
  - spec
  - family
dependencies:
  - TASK-2
priority: high
type: feature
ordinal: 3000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The family picks one dinner for each day of a Monday to Sunday week and can page back and forward through weeks.

**Why:** Deciding the week's dinners once, in one place, is the point of the app and what the shopping list is built from.

## Decisions (grilled 2026-12-03)

- One dinner per day; no other meal slots.
- Weeks run Monday to Sunday, paged with previous/next; past weeks are kept.
- A day's meal is chosen from a plain searchable list of meals. No random suggestions or "had this recently" warnings.
- No accounts: everyone on the tailnet can plan.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Each day of a Monday-Sunday week can be given a meal from a searchable list
- [x] #2 Previous and next weeks can be opened and keep their plans
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
`PlannedDay` holds one row per date, unique on date, with `meal_id` nilified when the meal is deleted. The week page is now `/` (`WeekLive`, `?week=<any date in the week>`); the generated PageController is gone. Tapping a day opens a bottom sheet with a search box over all meals, filtered in memory, and a Clear button. "Today" uses UTC, which is fine for a family in one timezone.
<!-- SECTION:NOTES:END -->
