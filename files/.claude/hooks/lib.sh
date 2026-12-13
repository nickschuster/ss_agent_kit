# shellcheck shell=bash
# Shared helpers for the hook scripts in this folder. Sourced, not executed.

# json_get JSON PATH: print a field from the hook's JSON input, e.g. json_get "$input" .tool_input.command
# Uses jq when installed, otherwise python3. Prints nothing if the field is missing.
json_get() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$1" | jq -r "$2 // empty" 2>/dev/null
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s' "$1" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for k in sys.argv[1].lstrip(".").split("."):
    d = d.get(k) if isinstance(d, dict) else None
if d is not None:
    print(d if isinstance(d, str) else json.dumps(d))
' "$2" 2>/dev/null
  fi
}

# cd_repo_root JSON: move to the root of the repo the hook fired in (the input's cwd, which follows
# Claude into worktrees). Returns non-zero when that isn't a git repo.
cd_repo_root() {
  local cwd root
  cwd=$(json_get "$1" .cwd)
  if [ -n "$cwd" ]; then cd "$cwd" 2>/dev/null || return 1; fi
  root=$(git rev-parse --show-toplevel 2>/dev/null) || return 1
  cd "$root" || return 1
}
