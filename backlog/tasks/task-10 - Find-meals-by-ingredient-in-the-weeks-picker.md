---
id: TASK-10
title: Find meals by ingredient in the week's picker
status: done
assignee: []
created_date: '2026-12-03 12:58'
updated_date: '2026-12-03 13:00'
labels:
  - spec
  - family
dependencies: []
priority: medium
type: feature
ordinal: 7200
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The week's meal picker search finds meals by their ingredients as well as their titles. For example, "chick" finds Chicken curry and any meal with chicken thighs.

**Why:** It answers "what can I make with what's in the fridge?" while planning.

## Decisions (grilled 2026-12-03)

- **Same search box:** the picker's existing box matches a meal's title or any of its ingredient names. No new box is added, and the Meals page doesn't get one.
- **Matching:** case-insensitive and partial, as title search is today.
- **Several words must all match:** "chicken rice" finds meals where each word matches the title or one of the ingredients, such as a meal with both chicken and rice. Title searches like "green curry" still work.
- **Rows don't say which ingredient matched.**
- When TASK-8's tag chips arrive, they narrow this search the same way.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Typing part of an ingredient's name in the picker lists meals that use it
- [x] #2 Each typed word must match the meal's title or one of its ingredients
- [x] #3 Title search still works as before, including multi-word titles
- [x] #4 An empty search still lists every meal A–Z
<!-- AC:END -->
