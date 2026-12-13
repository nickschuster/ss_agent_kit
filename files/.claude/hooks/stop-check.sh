#!/usr/bin/env bash
# Stop hook: when Claude tries to end a turn and the code differs from the default branch, run the
# fast checks. Exit code 2 sends Claude back with the failures.
#
# Each distinct tree state is blocked at most once. If Claude stops again without changing anything
# (say, because a failure predates its change), it's allowed to finish, so it can't get stuck in a loop.
. "$(dirname "$0")/lib.sh"

input=$(cat)
cd_repo_root "$input" || exit 0
check="scripts/agent-check.sh"
[ -f "$check" ] || exit 0

# Nothing to check: no uncommitted changes and no commits beyond the default branch.
if [ -z "$(git status --porcelain 2>/dev/null)" ]; then
  base=$(bash "$check" base 2>/dev/null)
  [ -z "$base" ] && exit 0
  [ "$(git merge-base HEAD "$base" 2>/dev/null)" = "$(git rev-parse HEAD 2>/dev/null)" ] && exit 0
fi

state=$(bash "$check" state 2>/dev/null)
[ -n "$state" ] || exit 0
pass_file=$(git rev-parse --git-path agent-check-pass)
fail_file=$(git rev-parse --git-path agent-check-fail)
[ -f "$pass_file" ] && [ "$(cat "$pass_file")" = "$state" ] && exit 0
[ -f "$fail_file" ] && [ "$(cat "$fail_file")" = "$state" ] && exit 0

if out=$(bash "$check" fast 2>&1); then
  exit 0
fi

printf '%s\n' "$state" >"$fail_file"
{
  echo "Fast checks failed. Fix these before you finish:"
  echo
  printf '%s\n' "$out" | tail -n 80
  echo
  echo "If a failure predates your change or is unrelated to it, say so plainly in your reply."
  echo "You won't be blocked again unless the code changes."
} >&2
exit 2
