---
id: TASK-15
title: Subscribe to the dinner plan from a calendar app
status: done
assignee: []
created_date: '2026-12-04 09:42'
updated_date: '2026-12-04 09:45'
labels:
  - spec
  - family
dependencies:
  - TASK-3
  - TASK-11
priority: medium
type: feature
ordinal: 12000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Each account has a calendar feed (.ics) of its planned dinners that a calendar app can subscribe to.

**Why:** The family checks their phone calendars, not the app, for what's for dinner.

## Decisions (grilled 2026-12-03)

- **Secret link, no sign-in:** `/calendar/<random token>.ics`, one token per account. **Reset link** in Settings issues a new token, which kills the old link.
- **One all-day event per planned dinner**, titled with the meal name. Its URL and description link to `/meals/:id`.
- **Eating-out days are left out.**
- **Range: today ± 7 days**, rolling.
- **Settings** shows **Subscribe** (a `webcal://` link, one tap on iPhone/Mac), **Copy link** (for Google Calendar) and **Reset link**.
- **Hand-written iCalendar** (escaping and line folding), no new dependency. The calendar is named "Dinners".
- Google Calendar fetches from Google's servers, so it can only subscribe once TASK-5 makes the app public. Calendar apps choose their own refresh interval, so changes can take hours to show.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The feed URL returns valid iCalendar with one all-day event per planned dinner from today-7 to today+7, titled with the meal name and linking to the meal
- [x] #2 Eating-out and unplanned days produce no events; another account's dinners never appear
- [x] #3 An unknown or reset token gets 404
- [x] #4 Settings offers Subscribe (webcal), Copy link and Reset link
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
An account's `calendar_token` is a UUID that defaults to `gen_random_uuid()`, so the migration gives existing accounts one too. `Accounts.reset_calendar_token!/1` replaces it. `GET /calendar/:file` sits outside the browser pipeline. It takes `<token>.ics` and returns 404 for a malformed or unknown token. `Kitchen.list_dinners!(from, to, scope: _)` reads days that have a meal, which leaves out eating-out days. `DinnerPlansWeb.CalendarFeed` writes the iCalendar, using the planned day's id as the event UID. In Settings, Subscribe uses `href={{:webcal, ...}}` because `<.link>` rejects unknown schemes. Copy link is a colocated hook.
<!-- SECTION:NOTES:END -->
