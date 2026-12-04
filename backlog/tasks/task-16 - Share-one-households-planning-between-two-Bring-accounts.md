---
id: TASK-16
title: Share one household's planning between two Bring! accounts
status: ready-for-agent
assignee: []
created_date: '2026-12-04 10:00'
labels:
  - spec
  - family
dependencies: []
priority: high
type: feature
ordinal: 13000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
David and his wife have separate Bring! accounts but shop from the same shared Bring! list(s). They want to plan dinners together in one Easymeals.

**Why:** TASK-11 made each Bring! login its own account with nothing shared, so two people in one kitchen can't see each other's plan.

## Decisions (grilled 2026-12-04)

- **Share everything.** A household owns meals, meal files, meal ingredients, ingredients (staples, shop list), planned days, sent weeks and Bring! lists. The household becomes the tenant instead of the Bring! account. This revises TASK-11's "nothing is shared between accounts".
- **Each Bring! login is still its own account** (own sign-in, own refresh token) and belongs to exactly one household. A first sign-in starts a new household of one.
- **Join by invite link.** Settings shows a "share with someone" link. It works **once**; a new one can be made. Whoever opens it signs in with their Bring! login (ALLOWED_EMAILS still applies) and joins the inviter's household.
- **No merge.** The joining person has no data yet; joining simply moves their account into the household. (If they somehow have data, it may be dropped.)
- **Shop lists are only the lists every member can see** in Bring! (intersection by list uuid), so Send works whoever presses it. A household of one sees all its member's lists.
- **Language stays per person** (Settings, app UI). The Bring! item names sent follow whoever presses Send.
- **Calendar feed link belongs to the household.**
- **No leaving or removing members** for now.
- Send and Sync use the signed-in person's Bring! token; the daily sync runs per household and uses each member's token to fetch lists.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Settings shows a single-use invite link; opening it and signing in with another allowed Bring! login joins that household, and the used link stops working
- [ ] #2 Both members see and edit the same meals, week plan, staples and sent weeks
- [ ] #3 The shop picker offers only Bring! lists every member of the household has, and Send works for either member
- [ ] #4 Each member keeps their own language; the household has one calendar feed link
- [ ] #5 A new sign-in without an invite starts its own household, and households still can't see each other's data
<!-- AC:END -->
