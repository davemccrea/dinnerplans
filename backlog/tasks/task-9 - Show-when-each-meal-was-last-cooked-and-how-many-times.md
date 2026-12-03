---
id: TASK-9
title: Show when each meal was last cooked and how many times
status: done
assignee: []
created_date: '2026-12-03 12:58'
updated_date: '2026-12-03 12:59'
labels:
  - spec
  - family
dependencies: []
priority: medium
type: feature
ordinal: 7100
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Each meal shows when it was last cooked and how many times it has been cooked, e.g. "3 weeks ago · 12×".

**Why:** It's easy to plan the same few dinners over and over. Seeing what hasn't been cooked lately helps you vary the week.

## Decisions (grilled 2026-12-03)

- **Cooked = planned for a day up to and including today.** The app has no "cooked it" tick. Future days don't count. A planned day you skipped in real life still counts. All of this comes from the planned days already stored, so no new data is recorded.
- **Format:** last cooked is relative: "Today", "Yesterday", "5 days ago", "3 weeks ago", "4 months ago". It's followed by the count, e.g. "· 12×". A meal never planned on or before today says "Never cooked".
- **Shown on:** each row in the week's meal picker, each row on the Meals page, and the meal's own page, as a quiet secondary line.
- **The picker stays sorted A–Z.** The history is for information only and doesn't reorder anything.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A meal's times cooked counts its planned days on or before today; later days don't count
- [x] #2 Last cooked reads relatively (Today, Yesterday, N days/weeks/months ago) with the count, or "Never cooked"
- [x] #3 It shows on picker rows, Meals list rows and the meal page
- [x] #4 The picker's A–Z order is unchanged
<!-- AC:END -->
