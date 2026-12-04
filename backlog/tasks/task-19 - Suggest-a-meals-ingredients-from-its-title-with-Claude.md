---
id: TASK-19
title: Suggest a meal's ingredients from its title with Claude
status: done
assignee: []
created_date: '2026-12-04 11:30'
updated_date: '2026-12-04 11:39'
labels: []
dependencies: []
modified_files:
  - lib/dinner_plans/claude.ex
  - lib/dinner_plans_web/live/meal_live/form.ex
  - config/runtime.exs
  - config/test.exs
  - docker-compose.yml
  - .env.example
  - test/dinner_plans_web/live/meal_live_test.exs
type: feature
ordinal: 16000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
For meals cooked from memory there's no list to paste. A button on the meal form sends the title (and the account's known Bring! ingredient names) to the Claude API via Req and adds the suggested ingredients as ordinary editable rows, before anything is saved.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A 'Suggest ingredients for <title>' button shows on the meal form when the title is filled and there are no ingredient rows, and only when ANTHROPIC_API_KEY is set
- [x] #2 Clicking it asks claude-opus-5-5 (low effort, structured output) via Req for ingredients with amounts for 4 servings, in the account's language, preferring the household's known names
- [x] #3 The button shows a spinner while waiting and the form stays usable
- [x] #4 Suggestions become ordinary editable rows with the same matching, 'new' badges and 'Did you mean' hints as typed ones; nothing is saved until Save
- [x] #5 A failed call or a refusal shows a 'Couldn't suggest ingredients, try again' flash and changes nothing
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
DinnerPlans.Claude calls the Messages API through Req (claude-opus-5-5, low effort, JSON-schema output, server-side refusal fallback). The meal form shows 'Suggest ingredients for <title>' for a titled meal with no rows when ANTHROPIC_API_KEY is set; suggestions become editable rows via start_async, failures flash an error. docker-compose passes ANTHROPIC_API_KEY through.
<!-- SECTION:FINAL_SUMMARY:END -->
