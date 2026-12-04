#!/bin/bash
# Publish a GitHub release for an already-pushed tag, with its notes from CHANGELOG.md.
# deploy.sh runs it; rerun it for any tag that lacks a release.
# Usage: scripts/release.sh <tag>
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { printf '✗ %s\n' "$1" >&2; exit 1; }

TAG="${1:-}"
[[ -n "$TAG" ]] || fail "usage: scripts/release.sh <tag>"
git rev-parse --verify --quiet "refs/tags/$TAG" >/dev/null || fail "tag $TAG does not exist"
gh release view "$TAG" &>/dev/null && fail "release $TAG already exists"

# The tag's section: from its "## <tag> (date)" heading to the next release's.
NOTES="$(git show "$TAG:CHANGELOG.md" 2>/dev/null |
  awk -v heading="## $TAG " 'index($0, heading) == 1 { on = 1; next } on && /^## v[0-9]/ { exit } on')"
grep -q '[^[:space:]]' <<< "$NOTES" || fail "CHANGELOG.md has no notes for $TAG"

gh release create "$TAG" --verify-tag --title "$TAG" --notes "$NOTES"
echo "✓ release $TAG published"
