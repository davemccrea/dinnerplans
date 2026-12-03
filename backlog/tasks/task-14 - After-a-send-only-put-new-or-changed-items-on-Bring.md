---
id: TASK-14
title: 'After a send, only put new or changed items on Bring!'
status: done
assignee: []
created_date: '2026-12-03 18:40'
labels:
  - spec
  - family
dependencies:
  - TASK-6
priority: high
type: feature
ordinal: 12000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Once a week is sent to Bring!, the Shop step notices when the plan changes and sends only what is new or changed.

**Why:** Sending again re-sent the whole list, so items already ticked off in Bring! came back, and nothing said the plan had changed since the send.

## Decisions (chosen 2026-12-03)

- Each send keeps a snapshot of the whole week's list (every dinner and staple, ingredient => amount), whatever chips or ticks were chosen.
- An item is new if it isn't in the snapshot, or its amount differs (e.g. "1 + 2" becomes "1 + 2 + 3").
- The done screen shows "N new or changed items since then" with a send button; the Shop tab shows the count again instead of the tick.
- Items unticked or left out at send time count as dealt with and don't come back as new.
- A dinner taken out of the plan is not taken off Bring!: the app can't tell a bought item from one added by hand.
- Weeks sent before snapshots count their whole list as changed.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A change to the plan after a send shows on the done screen with a count
- [x] #2 Sending again puts only new or changed items on Bring!
- [x] #3 Items left out of a send don't show as new afterwards
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
`SentWeek` has an `items` map (snapshot of the whole list) and `changed/2`; `SendToBring` filters to changed ids and records the new snapshot, adding to `item_count`. Moving an item to another shop after a send isn't treated as a change.
<!-- SECTION:FINAL_SUMMARY:END -->
