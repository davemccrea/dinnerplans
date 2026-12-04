---
id: TASK-26
title: Estimate a meal's calories and macros per serving with Claude
status: done
updated_date: '2026-12-04 22:55'
assignee: []
created_date: '2026-12-04 22:33'
labels:
  - spec
dependencies: []
references:
  - lib/dinner_plans/claude.ex
  - lib/dinner_plans/kitchen/meal.ex
  - lib/dinner_plans_web/live/meal_live/form.ex
  - lib/dinner_plans_web/live/week_live.ex
modified_files:
  - lib/dinner_plans/claude.ex
  - lib/dinner_plans/kitchen/meal.ex
  - lib/dinner_plans/kitchen/changes/nutrition_input.ex
  - lib/dinner_plans_web/components/core_components.ex
  - lib/dinner_plans_web/live/meal_live/form.ex
  - lib/dinner_plans_web/live/meal_live/show.ex
  - priv/repo/migrations/20261204203649_meal_nutrition_estimates.exs
  - lib/dinner_plans_web/live/meal_live/index.ex
  - priv/gettext/sv/LC_MESSAGES/default.po
type: feature
ordinal: 23000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
To check meals against goals like "fiber-rich", each meal gets a per-serving estimate of calories, protein, carbs, fat and fiber. Claude works it out from the meal's ingredients in a background job after save. Because the meal's ingredient amounts often cover leftovers (dinner for 2 plus lunch the next day), each meal has its own **Serves** count, which is the divisor for per-serving figures. The figures are an LLM estimate, so they must always look like one: shown with ≈ and labelled "Estimated by Claude", never as precise nutrition data.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Meal has a `serves` attribute (1–24). New meals default to the household's servings, and the meal form has a Serves input
- [x] #2 Meal stores nullable per-serving estimates: kcal, protein_g, carbs_g, fat_g, fiber_g, and when it was estimated
- [x] #3 Saving a meal whose ingredients or serves changed queues an AshOban job that asks Claude (claude-opus-5-5, low effort, structured output, same Req client as DinnerPlans.Claude) for per-serving numbers from the ingredients, amounts and serves count. Title and tag edits keep the estimate (their job finds nothing to do)
- [x] #4 While an estimate is pending or stale, the old numbers are cleared and nothing is shown. A failed or refused call retries through Oban and never blocks or breaks the save
- [x] #5 A meal with no ingredients gets no estimate and no call. Without ANTHROPIC_API_KEY the call fails, so after three tries the meal is left without numbers
- [x] #6 The meal page/form shows "≈ 620 kcal · 35 g protein · 60 g carbs · 22 g fat · 9 g fiber per serving", with an "Estimated by Claude" caption and a tooltip saying the figures are approximate
- [x] #7 The week view shows no estimates; they're on the meal page (dropped from the week list on review)
- [x] #8 A one-off backfill estimates every existing meal that has ingredients and no estimate yet
- [x] #9 Tests cover: the job writes the numbers from a stubbed Claude response, only ingredient/serves changes queue it, and the UI shows the ≈ and "Estimated by Claude" marking
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Meal gets `serves` (1–24; the migration sets existing meals to their household's size) and nullable per-serving kcal/protein/carbs/fat/fiber. The NutritionInput change writes the ingredient rows Claude is asked about to `nutrition_input` on create/update; when they or Serves change, it clears the old estimate atomically. Claude does no arithmetic: it gives each row's grams and its nutrition per 100 g as bought (structured output, name first so each row is named before its numbers), and DinnerPlans.Claude sums them and divides by Serves; a 0 kcal total counts as a failed call. Saving runs the AshOban `:estimate_nutrition` trigger, and an hourly scheduler catches anything without an estimate. That includes meals from before this change, which build their input in the job. Three tries, then `:give_up_nutrition` marks the meal so it isn't retried until its ingredients change. A meal with no ingredients is marked done without a call. The `<.nutrition>` component shows "≈ … kcal · … g protein · … g fiber" with Claude's sparkles (full form adds carbs, fat and an "Estimated by Claude, per serving" caption) on the meal page (a card with kcal, macros and a calorie-split bar; a placeholder while Claude works, which opening the page starts) and under Serves on the edit form. The week view leaves them out. The meals list sorts by Fewest calories, Most protein or Most protein per calorie (g per 100 kcal; meals without an estimate last), showing the sorted value on each row.
<!-- SECTION:FINAL_SUMMARY:END -->
