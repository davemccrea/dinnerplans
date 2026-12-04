#!/bin/bash
# Publish a GitHub release for an already-pushed tag, with notes drafted by Claude
# from the commits since the previous tag. Rerun it for any tag that lacks a release.
# Usage: scripts/release.sh <tag>
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { printf '✗ %s\n' "$1" >&2; exit 1; }

TAG="${1:-}"
[[ -n "$TAG" ]] || fail "usage: scripts/release.sh <tag>"
git rev-parse --verify --quiet "refs/tags/$TAG" >/dev/null || fail "tag $TAG does not exist"
gh release view "$TAG" &>/dev/null && fail "release $TAG already exists"
command -v claude >/dev/null || fail "claude is not installed"

# The first release has no previous tag, so its notes cover the whole history.
PREVIOUS="$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null || true)"
echo "Drafting release notes for $TAG${PREVIOUS:+ (since $PREVIOUS)}..."

COMMITS="$(git log --no-merges --invert-grep --grep='^Bump version' \
  --format='## %s%n%n%b' "${PREVIOUS:+$PREVIOUS..}$TAG" | grep -v '^Claude-Session:')"

PROMPT="Write release notes for $TAG of DinnerPlans, an app for planning the week's dinners
and sending what they need to a Bring! shopping list. The commits${PREVIOUS:+ since $PREVIOUS} are on
stdin. Write a few bullets, grouped under short bold headings by area (e.g. Meals, Week plan,
Shopping list, Settings). Describe what changed for the people using the app, not how the code
changed. Leave out internal-only work such as tests, seeds, specs, refactors and tooling. If
nothing user-facing changed, say so in one line. Output only the Markdown notes, with no title
and no preamble."

NOTES="$(mktemp -t release-notes)"
trap 'rm -f "$NOTES"' EXIT

printf '%s\n' "$COMMITS" | claude -p "$PROMPT" --tools "" --no-session-persistence > "$NOTES" ||
  fail "Claude could not draft release notes"

"${VISUAL:-${EDITOR:-vi}}" "$NOTES"
grep -q '[^[:space:]]' "$NOTES" || fail "notes are empty, release not published"

gh release create "$TAG" --verify-tag --title "$TAG" --notes-file "$NOTES"
echo "✓ release $TAG published"
