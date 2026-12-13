#!/usr/bin/env bash
# Record that the current commit passed full checks and independent review. /ship runs this after
# the review step, and it unlocks `gh pr create` (see .claude/hooks/require-review-before-pr.sh).
# Refuses if there are uncommitted changes, if you're on the default branch, or if checks fail.
set -uo pipefail

root=$(git rev-parse --show-toplevel) || exit 1
cd "$root" || exit 1

branch=$(git symbolic-ref --short -q HEAD) || { echo "mark-reviewed: not on a branch (detached HEAD)." >&2; exit 1; }
base=$(bash scripts/agent-check.sh base 2>/dev/null || true)
if [ -n "$base" ] && [ "$branch" = "${base#origin/}" ]; then
  echo "mark-reviewed: you're on the default branch ($branch). Create a feature branch first." >&2
  exit 1
fi

if ! git diff --quiet HEAD --; then
  echo "mark-reviewed: there are uncommitted changes. Commit or discard them first, because the review only covers committed work." >&2
  exit 1
fi

untracked=$(git ls-files --others --exclude-standard)
if [ -n "$untracked" ]; then
  echo "mark-reviewed: note: these untracked files won't be in the PR:"
  printf '%s\n' "$untracked" | sed 's/^/  /'
fi

if ! bash scripts/agent-check.sh full; then
  echo "mark-reviewed: full checks failed, so nothing was recorded." >&2
  exit 1
fi

git update-ref "refs/agent-reviewed/$branch" HEAD
echo "mark-reviewed: $branch @ $(git rev-parse --short HEAD) recorded as reviewed."
