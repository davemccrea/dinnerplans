---
id: TASK-21
title: Leave spoonful amounts off the Bring! list
status: done
assignee: []
created_date: '2026-12-04 11:43'
updated_date: '2026-12-04 11:50'
labels: []
dependencies: []
type: feature
ordinal: 18000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
'Sugar / 1 tbsp' is the recipe's quantity, but on a shopping list it's noise. The meal keeps the amount; the shopping list (and so Bring!) leaves out amounts measured in spoons or pinches.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Spoon and pinch amounts in English and Swedish (tsp/tbsp/teaspoon(s)/tablespoon(s), pinch(es), dash(es), drop(s), tsk/msk/krm, tesked(ar), matsked(ar), kryddmått, nypa/nypor, skvätt, droppe/droppar) and 'to taste'/'efter smak' are left off the shopping list and Bring!; the ingredient itself still goes
- [x] #2 The meal keeps the amount as written
- [x] #3 Grams, dl, counts, cups and other amounts still go along, joined with ' + ' as before
- [x] #4 The paste parser and the spoonful check share one unit list
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
ShoppingList leaves amounts that IngredientLine.spoonful?/1 recognises (English and Swedish spoon, pinch, dash and drop units, 'to taste'/'efter smak') off the list and Bring!; meals keep them. The paste parser and the check share one unit list.
<!-- SECTION:FINAL_SUMMARY:END -->
