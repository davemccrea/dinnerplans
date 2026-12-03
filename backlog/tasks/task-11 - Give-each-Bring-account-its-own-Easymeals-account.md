---
id: TASK-11
title: Give each Bring! account its own Easymeals account
status: done
assignee: []
created_date: '2026-12-03 13:04'
updated_date: '2026-12-03 13:14'
labels:
  - spec
  - family
dependencies: []
priority: high
type: feature
ordinal: 9000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Friends and family sign in with their own Bring! login and get their own meals, week plan and staples, sent to their own Bring! lists.

**Why:** Each person shops with their own Bring! account. The app now holds one Bring! account's data for everyone, so it can't be shared beyond one household.

## Decisions (grilled 2026-12-03)

- **An account is a Bring! account.** People who share a Bring! login share one Easymeals account and plan. Nothing is shared between accounts.
- **Sign in with Bring!** using its email and password, checked against Bring!'s `/v2/bringauth`. Don't use AshAuthentication or keep a separate password. The app keeps the Bring! user uuid, access token and refresh token, and never the password.
- **Tokens are encrypted at rest**, with a key from an env var.
- **People stay signed in** until they press Sign out in Settings, or until Bring! rejects the refresh token (for example after a password change). Then they're sent back to sign-in.
- **Allow-list:** only emails listed in `ALLOWED_EMAILS` (comma-separated, compared case-insensitively) can sign in. Anyone else gets a clear refusal. `BRING_EMAIL` and `BRING_PASSWORD` are removed.
- **Every resource is owned by an account:** meals, meal files, meal ingredients, ingredients (including staples and shop list), planned days, sent weeks and Bring! lists. Unique keys become per account: date, Monday, catalog key, and the Bring! list uuid, since two accounts may share one Bring! list.
- **Existing data is deleted** by the migration. Lists and the catalog come back from Bring! at the next sync.
- **Sync** runs on an account's first sign-in, from that account's Sync now in Settings, and in the 4am daily job for every account (each using its stored refresh token). The sync at app start is removed.
- The catalog stays en-GB for now; TASK-12 adds a language per account.

## Risk

Bring!'s API is unofficial. First check that its refresh-token grant works as the community libraries describe (`POST /v2/bringauth/token`, `grant_type=refresh_token`). If it doesn't, stop and come back to David, because the daily sync and staying signed in both depend on it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Someone on ALLOWED_EMAILS signs in with their Bring! email and password; anyone else, or wrong credentials, is refused with a clear message
- [x] #2 Two accounts see only their own meals, plan, staples and Bring! lists, and Send goes to the signed-in account's Bring! lists
- [x] #3 A signed-in phone stays signed in across browser restarts until Sign out in Settings
- [x] #4 The daily sync refreshes every account's lists and catalog without anyone signing in
- [x] #5 Every page except sign-in requires an account; BRING_EMAIL and BRING_PASSWORD are gone from code, .env.example and README
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Checked 2026-12-03 with David's real account: POST /v2/bringauth returns uuid, email, name, access_token, refresh_token, expires_in (604799 s). POST /v2/bringauth/token with grant_type=refresh_token returns 200 with a new access_token and the same refresh_token; the new token works on /v2/bringusersettings/<uuid>.

Built with Ash attribute multitenancy: every Kitchen resource has `account_id` as its tenant, so a query without an account fails rather than leaking. `Easymeals.Accounts.Account` implements `Ash.Scope.ToOpts`; LiveViews pass `scope: @current_scope` and actions pass `Ash.Context.to_opts(context)` on. Only Bring!'s refresh token is stored, encrypted with `Plug.Crypto` under `SECRET_KEY_BASE` (no new dependency); each Bring! operation refreshes it once for a fresh access token, as it used to log in once. A rejected refresh clears the token, which signs the account out on every device. Sign out only drops that browser's session, so the daily sync keeps working. Bring! lists got their own `id`; `uuid` (Bring!'s) is unique per account. The daily sync uses AshOban `list_tenants` for one job per signed-in account. The session cookie lasts 400 days (browser cap; see the shortcut comment in endpoint.ex). Checked against David's real Bring! account in dev: sign-in, refresh and sync worked (Lidl as default, 370 catalog items), and a stranger and a wrong password were refused. AC #3 is checked by the cookie's max-age in a test, not yet on a real phone. Not done: a visual check of the sign-in page in a browser.
<!-- SECTION:NOTES:END -->
