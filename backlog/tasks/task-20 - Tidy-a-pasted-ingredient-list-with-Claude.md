---
id: TASK-20
title: Tidy a pasted ingredient list with Claude
status: done
assignee: []
created_date: '2026-12-04 11:40'
updated_date: '2026-12-04 11:41'
labels: []
dependencies:
  - TASK-18
  - TASK-19
type: feature
ordinal: 17000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Recipe sites' lists carry prep notes ('spooned into measuring cup…', '(see note)', 'for brushing on finished naans'), so the plain parser's rows need hand cleanup. With an API key set, a multi-line paste goes to Claude, which returns bare shopping names in the account's language with the recipe's own amounts.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 With ANTHROPIC_API_KEY set, pasting two or more lines sends them to Claude; each ingredient becomes a row in the pasted order
- [x] #2 Names are bare shopping names in the account's language, preferring the household's known Bring! names; prep notes, '(see note)', '(optional)', 'for serving' and 'heaping' are dropped; optional ingredients are kept
- [x] #3 Amounts keep the recipe's quantity and unit (no metric conversion or rescaling)
- [x] #4 While Claude works, the hint under the list shows a spinner and 'Tidying your list…'; the form stays usable
- [x] #5 Without a key, or if the call fails, the plain parser adds the rows, so a paste is never lost
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
A multi-line paste with ANTHROPIC_API_KEY set goes to Claude.tidy_ingredients/3 (same client and prompt base as suggestions); the text waits in the :pasted assign until Claude answers, and the plain IngredientLine parser adds rows if it can't. The list hint shows 'Tidying your list…' meanwhile.
<!-- SECTION:FINAL_SUMMARY:END -->
