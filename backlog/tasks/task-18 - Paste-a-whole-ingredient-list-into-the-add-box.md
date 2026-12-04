---
id: TASK-18
title: Paste a whole ingredient list into the add box
status: done
assignee: []
created_date: '2026-12-04 11:25'
updated_date: '2026-12-04 11:30'
labels: []
dependencies: []
modified_files:
  - lib/dinner_plans/kitchen/ingredient_line.ex
  - lib/dinner_plans_web/live/meal_live/form.ex
  - test/dinner_plans/ingredient_line_test.exs
  - test/dinner_plans_web/live/meal_live_test.exs
type: feature
ordinal: 15000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Filling in ingredients one per Enter is the biggest pain when adding a meal. Most lists are copied from a recipe page, so pasting several lines into the "Add ingredient" box should add one row per line, splitting the amount ("400 g") from the name ("mince") and matching names to known Bring! ingredients.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Pasting text with more than one line into the add box adds one ingredient row per non-blank line, in order; a one-line paste behaves as typing does today
- [x] #2 A leading quantity and optional unit becomes the amount: '400 g mince' → '400 g' + 'mince'; '½ tsk salt', '2 dl grädde', '1-2 cloves garlic', '1 egg' (amount '1'); a line with no leading number has no amount
- [x] #3 Bullets, checkboxes and list numbers ('- ', '• ', '* ', '▢ ', '1. ') are stripped first
- [x] #4 Names go through the same matching as typed ones: known names/aliases map to the Bring! name, others show the 'new' badge and 'Did you mean…?' hint
- [x] #5 No heading rows are made from a paste
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Pasting two or more lines into the Add ingredient box adds a row per non-blank line. IngredientLine.parse_all/1 strips bullets and list numbers and splits a leading number + unit (Swedish and English) into the amount; names go through the same known-name matching as typed ones.
<!-- SECTION:FINAL_SUMMARY:END -->
