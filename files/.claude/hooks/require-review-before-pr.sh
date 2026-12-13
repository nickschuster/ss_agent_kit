#!/usr/bin/env bash
# PreToolUse hook (Bash, and GitHub MCP create_pull_request tools): block opening a pull request
# until the branch has passed /ship's checks and independent review at its current commit.
#
# /ship records a passed review as the git ref refs/agent-reviewed/<branch>. New commits or
# uncommitted changes invalidate it. This hook only applies to Claude's tool calls, so a person
# can still run `gh pr create` in their own terminal.
. "$(dirname "$0")/lib.sh"

input=$(cat)
tool=$(json_get "$input" .tool_name)

case "$tool" in
  Bash)
    cmd=$(json_get "$input" .tool_input.command)
    printf '%s\n' "$cmd" | grep -Eq '(^|[;&|(`[:space:]])gh[[:space:]]+pr[[:space:]]+create([[:space:]]|$)' || exit 0
    ;;
  *create_pull_request*) ;;
  *) exit 0 ;;
esac

cd_repo_root "$input" || exit 0

branch=$(git symbolic-ref --short -q HEAD 2>/dev/null) || branch=""
head=$(git rev-parse HEAD 2>/dev/null) || head=""
reviewed=""
[ -n "$branch" ] && reviewed=$(git rev-parse -q --verify "refs/agent-reviewed/$branch" 2>/dev/null)

if [ -n "$head" ] && [ "$reviewed" = "$head" ] && git diff --quiet HEAD -- 2>/dev/null; then
  exit 0
fi

{
  if [ -n "$reviewed" ] && [ "$reviewed" = "$head" ]; then
    echo "Blocked: ${branch} was reviewed at ${head:0:8}, but there are uncommitted changes since then."
    echo "Commit them and run /ship again so they get reviewed too."
  elif [ -n "$reviewed" ]; then
    echo "Blocked: ${branch} was reviewed at ${reviewed:0:8}, but it has new commits since then (now ${head:0:8})."
    echo "Run /ship again so the new commits get reviewed."
  else
    echo "Blocked: ${branch:-this branch} hasn't been through the pre-PR review yet."
    echo "Run /ship. It runs the full checks, gets an independent review, fixes blocking findings,"
    echo "records the review, and then opens the PR."
  fi
} >&2
exit 2
