#!/bin/bash
# Bump the version in mix.exs, tag it, push, rebuild the app on the server, then publish release notes.
# Usage: scripts/deploy.sh [patch|minor|major]  (asks when not given)
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { printf '✗ %s\n' "$1" >&2; exit 1; }

[[ -z "$(git status --porcelain)" ]] || fail "working tree is not clean, commit or stash first"
[[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || fail "must deploy from main"

git fetch --quiet origin main --tags
# Unpushed commits are fine: the push below sends them with the tag.
[[ "$(git merge-base main origin/main)" == "$(git rev-parse origin/main)" ]] ||
  fail "origin/main has commits main lacks, run 'git pull --ff-only' first"

CURRENT="$(sed -nE 's/^ *version: "([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' mix.exs | head -1)"
[[ -n "$CURRENT" ]] || fail "could not read the version from mix.exs"
IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT"

BUMP="${1:-}"
if [[ -z "$BUMP" ]]; then
  echo "Current version: $CURRENT"
  echo "  1) patch → $MAJOR.$MINOR.$((PATCH + 1))  (fixes)"
  echo "  2) minor → $MAJOR.$((MINOR + 1)).0  (new features)"
  echo "  3) major → $((MAJOR + 1)).0.0  (big changes)"
  read -r -p "Choice [1]: " CHOICE
  case "${CHOICE:-1}" in 1) BUMP=patch ;; 2) BUMP=minor ;; 3) BUMP=major ;; *) fail "invalid choice" ;; esac
fi

case "$BUMP" in
  patch) VERSION="$MAJOR.$MINOR.$((PATCH + 1))" ;;
  minor) VERSION="$MAJOR.$((MINOR + 1)).0" ;;
  major) VERSION="$((MAJOR + 1)).0.0" ;;
  *) fail "expected patch, minor or major, got '$BUMP'" ;;
esac
TAG="v$VERSION"
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && fail "tag $TAG already exists"

mix precommit

# -i.bak works with both BSD (macOS) and GNU sed.
sed -i.bak -E "s/^( *version: )\"$CURRENT\"/\1\"$VERSION\"/" mix.exs && rm -f mix.exs.bak
git commit --quiet -m "Bump version to $TAG" mix.exs
git tag "$TAG"
git push --atomic origin main "refs/tags/$TAG"
echo "✓ pushed $TAG"

# The ssh config sets a RemoteCommand, which a command on the line conflicts with.
ssh -o RemoteCommand=none -o RequestTTY=no services-vm 'cd ~/stacks/dinnerplans && git pull --ff-only && docker compose up -d --build'
echo "✓ $TAG deployed"

# The deploy has succeeded, so a failed release mustn't look like a failed deploy.
scripts/release.sh "$TAG" || echo "release notes not published, rerun with: scripts/release.sh $TAG"
