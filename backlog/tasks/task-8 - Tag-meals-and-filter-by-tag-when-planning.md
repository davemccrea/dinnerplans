---
id: TASK-8
title: Tag meals and filter by tag when planning
status: ready-for-agent
assignee: []
created_date: '2026-12-03 12:51'
labels:
  - spec
  - family
dependencies: []
priority: medium
type: feature
ordinal: 8000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Meals can carry free-form tags ("quick", "veggie", "kids like it"), and you can filter meals by tag when picking a day's meal and on the Meals page.

**Why:** At the moment the only way to find a meal is to type part of its title. Tags make it quick to plan around a need, such as a quick dinner for a busy night.

## Decisions (grilled 2026-12-03)

- **Free-form tags**, typed on the meal form. There is no tag management screen.
- **Form input:** type a tag and press Enter, or pick one of the existing tags suggested as you type, to add it as a chip. Click a chip's × to remove it.
- **Tidied on save:** tags are trimmed and lower-cased, and a meal's duplicate tags are dropped.
- **No rename or delete across meals.** A tag disappears once no meal has it. Fix a misspelt tag by editing the meals that have it.
- **Filter chips** sit in the week's meal picker (under the search box) and on the Meals page. The chips are all tags in use, in alphabetical order.
- **Several chips selected = the meal has all of them** (AND).
- **Picker:** chips and search text narrow the list together. The selected chips **stay selected** between picker openings while you're on the week page, and the search text still clears. Reloading the page resets them.
- **Meals page:** chips only, with no new search box.
- **Display:** small tag badges on the meal's page and on each row in the picker and the Meals list. Not on the week's day cards or the Tonight card.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A meal's tags can be added (typed or picked from suggestions) and removed on its form, and are saved trimmed, lower-cased and without duplicates
- [ ] #2 The week's meal picker shows a chip per tag in use; selected chips show only meals having all of them, combined with the search text
- [ ] #3 Selected picker chips stay selected when the picker is reopened for another day on the same page
- [ ] #4 The Meals page shows the same tag chips and filters its list the same way
- [ ] #5 Tags show as badges on the meal page and on picker and Meals list rows, but not on day cards or the Tonight card
<!-- AC:END -->
