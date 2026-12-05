#!/bin/bash
# Draft the release notes, bump the version in mix.exs and add the notes to CHANGELOG.md, tag,
# push, rebuild the app here, then publish the GitHub release.
# Usage: scripts/deploy.sh [patch|minor|major] [-y|--yes]
#   bump: asks when not given (patch with -y)
#   -y: no prompts, so it can run headless: accept the drafted notes without opening the editor
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { printf '✗ %s\n' "$1" >&2; exit 1; }

[[ "$(hostname)" == "services-vm" ]] || fail "deploy runs on services-vm only"
[[ -z "$(git status --porcelain)" ]] || fail "working tree is not clean, commit or stash first"
[[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || fail "must deploy from main"

git fetch --quiet origin main --tags
# Unpushed commits are fine: the push below sends them with the tag.
[[ "$(git merge-base main origin/main)" == "$(git rev-parse origin/main)" ]] ||
  fail "origin/main has commits main lacks, run 'git pull --ff-only' first"

CURRENT="$(sed -nE 's/^ *version: "([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' mix.exs | head -1)"
[[ -n "$CURRENT" ]] || fail "could not read the version from mix.exs"
IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT"

BUMP=""
YES=false
for arg in "$@"; do
  case "$arg" in
    -y | --yes) YES=true ;;
    *) BUMP="$arg" ;;
  esac
done
if [[ -z "$BUMP" ]] && $YES; then BUMP=patch; fi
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

mix deps.get
mix precommit
command -v claude >/dev/null || fail "claude is not installed"

# Notes come first: without them nothing is bumped, pushed or deployed.
# The first release has no previous tag, so its notes cover the whole history.
PREVIOUS="$(git describe --tags --abbrev=0 2>/dev/null || true)"
echo "Drafting release notes for $TAG${PREVIOUS:+ (since $PREVIOUS)}..."

COMMITS="$(git log --no-merges --invert-grep --grep='^Bump version' \
  --format='## %s%n%n%b' "${PREVIOUS:+$PREVIOUS..}HEAD" | grep -v '^Claude-Session:')"

PROMPT="Write release notes for $TAG of DinnerPlans, an app for planning the week's dinners
and sending what they need to a Bring! shopping list. The commits${PREVIOUS:+ since $PREVIOUS} are on
stdin. Write a few bullets, grouped under short bold headings by area (e.g. Meals, Week plan,
Shopping list, Settings). Describe what changed for the people using the app, not how the code
changed. Leave out internal-only work such as tests, seeds, specs, refactors and tooling. If
nothing user-facing changed, say so in one line. Output only the Markdown notes, with no title,
no Markdown headings and no preamble."

NOTES="$(mktemp -t release-notes.XXXXXX)"
trap 'rm -f "$NOTES"' EXIT

printf '%s\n' "$COMMITS" | claude -p "$PROMPT" --tools "" --no-session-persistence > "$NOTES" ||
  fail "Claude could not draft release notes"

if $YES; then cat "$NOTES"; else "${VISUAL:-${EDITOR:-vi}}" "$NOTES"; fi
grep -q '[^[:space:]]' "$NOTES" || fail "notes are empty, nothing deployed"

# -i.bak works with both BSD (macOS) and GNU sed.
sed -i.bak -E "s/^( *version: )\"$CURRENT\"/\1\"$VERSION\"/" mix.exs && rm -f mix.exs.bak

# Newest first, under the "# Changelog" title; release.sh reads the section back by its heading.
{
  printf '# Changelog\n\n## %s (%s)\n\n' "$TAG" "$(date +%Y-%m-%d)"
  cat "$NOTES"
  printf '\n'
  if [[ -f CHANGELOG.md ]]; then tail -n +3 CHANGELOG.md; fi
} > CHANGELOG.md.new && mv CHANGELOG.md.new CHANGELOG.md

git add CHANGELOG.md
git commit --quiet -m "Bump version to $TAG" mix.exs CHANGELOG.md
git tag "$TAG"
git push --atomic origin main "refs/tags/$TAG"
echo "✓ pushed $TAG"

docker compose up -d --build
echo "✓ $TAG deployed"

scripts/release.sh "$TAG" || fail "$TAG is live but its release isn't published, rerun: scripts/release.sh $TAG"
