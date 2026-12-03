---
id: TASK-2
title: 'Keep the family''s meals with ingredients, links and recipe files'
status: done
assignee: []
created_date: '2026-12-03 07:53'
updated_date: '2026-12-03 08:11'
labels:
  - spec
  - family
dependencies:
  - TASK-1
priority: high
type: feature
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The family keeps its meals in the app: a title, ingredients with amounts, links to recipe sites and uploaded recipe files.

**Why:** A list of meals we actually cook is what makes planning the week quick, and keeping the recipe link or cookbook photo with it saves hunting for it at the stove.

## Decisions (grilled 2026-12-03)

- A meal is a title, ingredients, links and files. No instructions, servings, tags or other fields.
- An ingredient row is a name (suggesting Bring! catalog names, plus custom ingredients already in the app) and an optional free-text amount ("500g"), matching Bring!'s name and specification.
- The editor always has one empty row at the bottom; typing in it creates the next. Enter in the name moves to the amount, Enter in the amount moves to the next row's name. ✕ removes a row.
- Links: any number of URLs, shown by domain, opening in a new tab.
- Files: any number of PDFs or images (JPG/PNG/HEIC), up to 20 MB each, stored in Postgres. Tapping one opens it in a new tab with the browser's viewer.
- No importing ingredients from a link.
- Deleting a meal empties the days it was planned on.
- Mobile-first, hand-written Tailwind (no daisyUI).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A meal can be created, edited and deleted with ingredient rows, links and files
- [x] #2 The name field suggests catalog and existing custom ingredients
- [x] #3 Uploaded PDFs and images open in a new tab
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Shape: `Meal` (title, links array), `MealIngredient` (amount, position), `MealFile` (bytea data; the `:list` read leaves data out). Saving replaces the meal's rows; `SetIngredients` matches each name case-insensitively against en-GB catalog names and custom names, and otherwise creates a custom ingredient. `CleanLinks` drops blank rows and refuses anything but http(s), because links become hrefs. Files are served at /files/:id inline, with the content type taken from the extension rather than what the browser claimed. Name suggestions use a native <datalist>. A colocated hook moves Enter to the next row input. Not checked in a real browser (the Chrome extension wasn't connected); covered by LiveView tests.
<!-- SECTION:NOTES:END -->
