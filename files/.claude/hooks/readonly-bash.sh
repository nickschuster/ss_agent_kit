#!/usr/bin/env bash
# PreToolUse hook (Bash) for the reviewer subagent only: allow read-only commands, block the rest.
# This makes "the reviewer can't change anything" a rule Claude Code enforces, not a request in a prompt.
#
# Allowed: read-only git subcommands, plus cat/head/tail/wc/grep/ls/pwd/cd/echo,
# joined with | && || ; if needed. Redirects, substitutions and env-var prefixes are blocked.
. "$(dirname "$0")/lib.sh"

input=$(cat)
cmd=$(json_get "$input" .tool_input.command)
[ -n "$cmd" ] || exit 0

deny() {
  {
    echo "Blocked: the reviewer is read-only ($1)."
    echo "Allowed: git diff/log/show/status/blame/grep/ls-files/ls-tree/rev-parse/merge-base/describe/shortlog/cat-file/rev-list/name-rev,"
    echo "and cat/head/tail/wc/grep/ls, optionally joined with | && || ;. No redirects, \$(...), backticks or VAR=value prefixes."
    echo "Use the Read, Grep and Glob tools for files."
  } >&2
  exit 2
}

case "$cmd" in
  *'>'* | *'<'* | *'`'* | *'$'*) deny "redirects, variables and substitutions aren't allowed" ;;
esac

git_ro='diff|log|show|status|blame|grep|ls-files|ls-tree|rev-parse|merge-base|describe|shortlog|cat-file|rev-list|name-rev'
git_re="^git([[:space:]]+(--no-pager|-C[[:space:]]+[^[:space:]]+))*[[:space:]]+([a-z-]+)([[:space:]]|$)"

# Split on ; | & and newlines (&& and || become empty segments, which are skipped).
segments=$(printf '%s\n' "$cmd" | tr ';|&' '\n\n\n')
while IFS= read -r seg; do
  seg=$(printf '%s' "$seg" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  seg=${seg#\(}
  seg=${seg%\)}
  [ -z "$seg" ] && continue
  first=${seg%%[[:space:]]*}
  case "$first" in
    *=*) deny "environment-variable prefixes aren't allowed" ;;
    git)
      if [[ $seg =~ $git_re ]]; then
        sub=${BASH_REMATCH[3]}
      else
        deny "unrecognised git invocation"
      fi
      printf '%s' "$sub" | grep -Eqx "$git_ro" || deny "'git $sub' can change state"
      case " $seg " in
        *" --output"* | *" --ext-diff"* | *" -O"* | *" --open-files-in-pager"*) deny "that git option can write files or run programs" ;;
      esac
      ;;
    cat | head | tail | wc | grep | ls | pwd | cd | echo | true) ;;
    *) deny "'$first' isn't on the read-only list" ;;
  esac
done <<EOF
$segments
EOF
exit 0
