---
id: TASK-25
title: Send a meal's details to Bring! exactly as written
status: done
assignee: []
created_date: '2026-12-04 15:40'
updated_date: '2026-12-04 15:42'
labels:
  - spec
dependencies: []
references:
  - lib/dinner_plans/kitchen/shopping_list.ex
  - lib/dinner_plans/kitchen/ingredient_line.ex
  - lib/dinner_plans/claude.ex
modified_files:
  - lib/dinner_plans/claude.ex
  - lib/dinner_plans/kitchen/ingredient_line.ex
  - lib/dinner_plans/kitchen/shopping_list.ex
  - >-
    priv/repo/migrations/20261204154138_clear_spoonful_meal_ingredient_details.exs
  - test/dinner_plans/ingredient_line_test.exs
  - test/dinner_plans_web/live/shopping_list_test.exs
type: refactor
ordinal: 22000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A meal's details answer one question: how much to buy. The recipe lives in the meal's links and files.

Today details mean two things: the meal stores recipe amounts ("1 tbsp") and the shopping list silently drops the ones `IngredientLine.spoonful?/1` recognises (TASK-21). The filter only matches whole strings, so "2 tbsp, chopped", "1 msk (15 g)", "a pinch", "efter behov" still reach Bring!, and a smarter pattern is just more guessing.

Simpler rule: what's on the meal is what goes to Bring!. Clean spoon amounts once, on the way in (paste parsing; Claude's rows already follow the buying rule from TASK-22), and send details untouched. Anything the paste misses is visible on the meal and the user deletes it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The shopping list and Bring! get a meal row's details exactly as stored; no send-time filter
- [x] #2 Pasting ingredient lines leaves the amount empty where spoonful?/1 matches; the name is kept
- [x] #3 Existing meal rows whose details match spoonful?/1 are cleared once
- [x] #4 Details from several meals for one ingredient are still joined with ' + '
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Grilled 2026-12-04: drop spoon amounts at paste (parse_all); one-off migration clears spoonful details on existing rows; an empty meal detail still clears the Bring! note (no new protection); Claude's rows rely on the prompt alone.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
ShoppingList no longer filters details: a meal row's details go to Bring! as stored. IngredientLine.parse_all/1 leaves a pasted line's amount empty when spoonful?/1 matches (parse/1 is unchanged). A one-off migration clears spoonful details on existing meal rows. Claude's rows rely on the TASK-22 prompt; an empty detail still clears the Bring! note.

Claude's prompt no longer offers "1 tbsp"/"1 msk" as an amount style, since its rows now reach Bring! as written.
<!-- SECTION:FINAL_SUMMARY:END -->
