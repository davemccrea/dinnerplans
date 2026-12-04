---
id: TASK-22
title: Keep only buying amounts in Claude's ingredient rows
status: done
assignee: []
created_date: '2026-12-04 11:53'
updated_date: '2026-12-04 11:53'
labels:
  - quick
dependencies: []
type: feature
ordinal: 19000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The app lists ingredients to build Bring! shopping lists; recipes live in the links and files. So Claude's rows (title suggestions and tidied pastes) should carry an amount only where it helps buying, and none for cupboard ingredients.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Both prompts share one rule: an amount only where it helps decide how much to buy (fresh produce, meat, fish, dairy by weight, volume or count, e.g. '400 g mince', '2 onions'); none for cupboard ingredients like flour, sugar, oil, spices, salt
- [x] #2 Suggestions give buying amounts for 4 servings; tidied pastes take them from the recipe
- [x] #3 Amount style stays as before (short, metric where converted, tsk/msk in Swedish)
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The shared system prompt in DinnerPlans.Claude says the rows are for buying: amounts only for fresh produce, meat, fish and dairy; none for cupboard ingredients or 'to taste'. Suggestions scale those to 4 servings; tidied pastes take them from the recipe.
<!-- SECTION:FINAL_SUMMARY:END -->
