---
id: TASK-16
title: Share one household's planning between two Bring! accounts
status: in-progress
assignee: []
created_date: '2026-12-04 10:00'
updated_date: '2026-12-04 10:12'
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
- [x] #1 Settings shows a single-use invite link; opening it and signing in with another allowed Bring! login joins that household, and the used link stops working
- [x] #2 Both members see and edit the same meals, week plan, staples and sent weeks
- [x] #3 The shop picker offers only Bring! lists every member of the household has, and Send works for either member
- [x] #4 Each member keeps their own language; the household has one calendar feed link
- [x] #5 A new sign-in without an invite starts its own household, and households still can't see each other's data
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
New `Accounts.Household` (calendar_token, single-use invite_token) is the Kitchen tenant; `Account` belongs to one and `Ash.Scope.ToOpts.get_tenant` returns `household_id`. Kitchen tables keep their `account_id` column, which now holds the household id. The migration makes each existing account a household with the same id and moves its calendar token there, so no Kitchen row moves and calendar subscriptions keep working. It was checked by rolling back and re-migrating the dev db (accounts, 16 meals and calendar tokens intact).

Sign-in: `/join/:invite` shows the sign-in form with a hidden invite. `Accounts.sign_in/3` uses up the invite and moves the account into that household (its old one is not merged). Without an invite, a returning account keeps its household and a new one gets a new household. Sync intersects the lists of every signed-in member (`Accounts.list_signed_in_members`). Send uses the actor's Bring! token. The daily job runs once per household. The calendar feed reads as the household's first member (for language).

Covered by tests: invite join and single use, rejoin keeps the household, shared-list intersection, and making or replacing the invite in Settings. Not done: a visual check of Settings and /join in a browser, and a real two-account check against Bring!.
<!-- SECTION:NOTES:END -->
