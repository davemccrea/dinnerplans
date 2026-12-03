---
id: TASK-6
title: 'Plan the week, then shop it in one send'
status: done
assignee: []
created_date: '2026-12-03 11:28'
updated_date: '2026-12-03 11:35'
labels:
  - spec
  - family
dependencies:
  - TASK-3
  - TASK-4
priority: high
type: feature
ordinal: 6000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The Week page becomes two steps: **Plan** the week's dinners, then **Shop**: one list per shop with the dinners' ingredients and the staples merged, sent to Bring! in one go.

**Why:** Filling a week was slow, the evening "what's for dinner?" check had no home, staples were sent from another page, and nothing showed that a week had already been sent, so it was easy to send twice.

## Decisions (prototyped and chosen 2026-12-03)

- Variant B of the Week prototype won over A (a tuned version of the current list).
- A **Tonight** card above the steps shows today's dinner with its recipe links and files.
- **Plan:** the days as a one-column list with a progress bar (a 2-column grid of cards was tried and dropped). Today is marked by a coloured label, not a ring.
- Tapping a day opens the picker; choosing a meal closes it (no moving on to the next day, which got in the way of editing). The picker shows the day's current meal. A planned day has its own × to clear it. A search that finds nothing offers to add a new meal with that title.
- Planning all 7 days gets a short "Week sorted" moment.
- **Shop:** chips choose which dinners, and whether the staples, go into the list (this replaces the unlabelled tick on each day). One list per shop, with staples tagged. A ⋯ menu per item moves it to another shop. One Send button.
- A staple that isn't in any dinner and is already on its Bring! list is left alone, as before.
- The week's send is **remembered** (item count and time), so it survives a reload and the Shop step shows "Sent" before anyone can send again.
- Staples leave the top bar. The Staples page only manages the list now and is reached from the Shop step.
- No suggestion copy on empty days (e.g. "Pizza night?").
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Today's dinner, with its links and files, shows above the week when it's planned
- [x] #2 Tapping a day opens the picker, choosing a meal closes it, and a planned day can be cleared from its card
- [x] #3 The Shop step merges the chosen dinners' ingredients and the staples into one list per shop and sends them in one go
- [x] #4 A sent week shows when it was sent and how many items, also after a reload
- [x] #5 Staples are no longer in the top bar and can no longer be sent on their own
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Staples and dinners now go out in one `send_to_bring` (new `include_staples` argument); the separate `send_staples` action is gone. A new `SentWeek` resource records the item count and time of each successful send. Send times are shown in the phone's own time zone by a small hook, since the server only knows UTC. "Add as a new meal" fills in the new meal's title but does not plan it on the day afterwards.
<!-- SECTION:NOTES:END -->
