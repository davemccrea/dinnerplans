---
id: TASK-21
title: Leave spoonful amounts off the Bring! list
status: in-progress
assignee: []
created_date: '2026-12-04 11:43'
updated_date: '2026-12-04 11:45'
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
- [x] #5 Both Claude prompts write amounts the same short way (tsp/tbsp, Swedish tsk/msk/krm/nypa) and leave 'to taste' empty
<!-- AC:END -->
