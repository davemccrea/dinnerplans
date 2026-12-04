---
id: TASK-23
title: 'Mark ingredients as pantry, unticked on the week''s shopping list'
status: done
assignee: []
created_date: '2026-12-04 11:53'
updated_date: '2026-12-04 11:56'
labels: []
dependencies: []
type: feature
ordinal: 20000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Flour, oil, spices and the like come up in most meals but are rarely bought, so the weekly list fills with items to untick by hand. A 'pantry' flag (Swedish 'skafferi') per ingredient, the opposite of a staple, keeps them on the list but unticked.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 An ingredient can be marked pantry; marking it pantry unmarks it as a staple and the other way round
- [x] #2 The Staples page has a Pantry section with the same add box and rows (shop, remove) as staples
- [x] #3 Each item in the week's shopping list has a pantry toggle in its menu
- [x] #4 Pantry items from the week's dinners show at the end of their shop's group, unticked, with a 'pantry' badge; ticking one sends it like any other item
- [x] #5 Wording is translated into Swedish (Skafferi)
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Like any unticked item, a pantry item left unticked when the week is sent isn't offered again that week unless its amount changes (SentWeek snapshots the whole list). Ticking it later in the week needs that rule revisited.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Ingredient gets a pantry flag (migration), exclusive with staple via set_staple/set_pantry changes, plus :pantry read and add_pantry. ShoppingList marks items pantry? and sorts them last in their shop; the week view keeps 'toggled' ids and derives what's skipped, so pantry items start unticked. Each item's menu toggles pantry; the Staples page has a Pantry section sharing one list component with staples. Swedish: Skafferi.
<!-- SECTION:FINAL_SUMMARY:END -->
