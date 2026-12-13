#!/usr/bin/env bash
# agent-check.sh: one command that answers "is this change OK?". Agents, hooks and CI all use it.
#
#   bash scripts/agent-check.sh fast    typecheck + lint (the Stop hook runs this)
#   bash scripts/agent-check.sh full    fast + tests (/ship and CI run this)
#   bash scripts/agent-check.sh state   print a hash of the current tree state (used by hooks)
#   bash scripts/agent-check.sh base    print the default-branch ref this branch is compared to
#
# Commands are auto-detected from the repo root (Node, Python, Go, Rust). To pin exact commands,
# for example in a monorepo, fill in FAST_CMDS and/or TEST_CMDS below, one command per line.
# Each one you fill in replaces auto-detection for that group.

set -uo pipefail

FAST_CMDS=""
# FAST_CMDS="
# pnpm tsc --noEmit
# pnpm eslint .
# "

TEST_CMDS=""
# TEST_CMDS="
# pnpm vitest run
# "

# Stop test runners from starting in watch mode.
export CI="${CI:-true}"

root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$(pwd)
cd "$root" || exit 1

# ---------------------------------------------------------------------------------------------

state_hash() {
  # Changes whenever HEAD, a tracked file, or an untracked (non-ignored) file changes.
  {
    git rev-parse HEAD 2>/dev/null
    git diff HEAD 2>/dev/null
    git ls-files --others --exclude-standard 2>/dev/null
    git ls-files --others --exclude-standard 2>/dev/null | git hash-object --stdin-paths 2>/dev/null
  } | git hash-object --stdin
}

base_ref() {
  local ref
  for ref in "$(git rev-parse --abbrev-ref origin/HEAD 2>/dev/null)" origin/main origin/master main master; do
    if [ -n "$ref" ] && [ "$ref" != "origin/HEAD" ] && git rev-parse -q --verify "$ref^{commit}" >/dev/null 2>&1; then
      echo "$ref"
      return 0
    fi
  done
  return 1
}

# Prefer project-local tools over global ones.
local_bin() {
  if [ -x "node_modules/.bin/$1" ]; then echo "node_modules/.bin/$1"
  elif [ -x ".venv/bin/$1" ]; then echo ".venv/bin/$1"
  elif command -v "$1" >/dev/null 2>&1; then echo "$1"
  else return 1
  fi
}

detected_fast=""
detected_test=""
add_fast() { detected_fast="${detected_fast}$1
"; }
add_test() { detected_test="${detected_test}$1
"; }

detect() {
  # Node / TypeScript
  if [ -f package.json ]; then
    local pm=npm scripts=""
    [ -f pnpm-lock.yaml ] && pm=pnpm
    [ -f yarn.lock ] && pm=yarn
    { [ -f bun.lockb ] || [ -f bun.lock ]; } && pm=bun
    if command -v node >/dev/null 2>&1; then
      scripts=$(node -e 'try{const s=require("./package.json").scripts||{};for(const k of Object.keys(s))console.log(k+"\t"+s[k])}catch(e){}' 2>/dev/null)
    fi
    has_script() { printf '%s\n' "$scripts" | cut -f1 | grep -qx "$1"; }
    if has_script typecheck; then add_fast "$pm run typecheck"
    elif [ -f tsconfig.json ] && [ -x node_modules/.bin/tsc ]; then add_fast "node_modules/.bin/tsc --noEmit"
    fi
    if has_script lint; then add_fast "$pm run lint"; fi
    if has_script test && ! printf '%s\n' "$scripts" | grep -q "^test	.*no test specified"; then
      add_test "$pm run test"
    fi
  fi

  # Python: only tools the project has configured, so an unconfigured linter can't fail a clean repo.
  if [ -f pyproject.toml ] || [ -f setup.py ] || [ -f setup.cfg ] || [ -f requirements.txt ]; then
    local t
    if { [ -f ruff.toml ] || [ -f .ruff.toml ] || grep -qs '^\[tool\.ruff' pyproject.toml; } && t=$(local_bin ruff); then
      add_fast "$t check ."
    fi
    if { [ -f mypy.ini ] || [ -f .mypy.ini ] || grep -qs '^\[tool\.mypy' pyproject.toml || grep -qs '^\[mypy' setup.cfg; } && t=$(local_bin mypy); then
      add_fast "$t ."
    fi
    if { [ -d tests ] || [ -d test ] || [ -f pytest.ini ] || grep -qs '^\[tool\.pytest' pyproject.toml; } && t=$(local_bin pytest); then
      add_test "$t -q"
    fi
  fi

  # Go
  if [ -f go.mod ] && command -v go >/dev/null 2>&1; then
    add_fast "go vet ./..."
    add_test "go test ./..."
  fi

  # Rust
  if [ -f Cargo.toml ] && command -v cargo >/dev/null 2>&1; then
    add_fast "cargo check --all-targets --quiet"
    add_test "cargo test --quiet"
  fi
}

is_blank() { [ -z "$(printf '%s' "$1" | tr -d '[:space:]')" ]; }

run_list() {
  # $1: newline-separated commands. Runs every one, prints a PASS/FAIL line each, returns 1 if any failed.
  local cmd out status failed=0
  while IFS= read -r cmd; do
    cmd=$(printf '%s' "$cmd" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    [ -z "$cmd" ] && continue
    case "$cmd" in \#*) continue ;; esac
    out=$(bash -c "$cmd" </dev/null 2>&1)
    status=$?
    if [ "$status" -eq 0 ]; then
      echo "PASS  $cmd"
    else
      echo "FAIL  $cmd  (exit $status)"
      printf '%s\n' "$out" | tail -n 60 | sed 's/^/      /'
      failed=1
    fi
  done <<EOF
$1
EOF
  return "$failed"
}

# ---------------------------------------------------------------------------------------------

mode="${1:-fast}"
case "$mode" in
  state) state_hash; exit $? ;;
  base) base_ref; exit $? ;;
  fast | full) ;;
  *) echo "usage: bash scripts/agent-check.sh [fast|full|state|base]" >&2; exit 2 ;;
esac

detect
fast_cmds=$FAST_CMDS
test_cmds=$TEST_CMDS
is_blank "$fast_cmds" && fast_cmds=$detected_fast
is_blank "$test_cmds" && test_cmds=$detected_test

todo=$fast_cmds
[ "$mode" = full ] && todo="$fast_cmds
$test_cmds"

if is_blank "$todo"; then
  echo "agent-check ($mode): no checks detected. Set FAST_CMDS / TEST_CMDS in scripts/agent-check.sh."
  exit 0
fi

before=$(state_hash 2>/dev/null)
echo "agent-check ($mode) in $root"
if run_list "$todo"; then
  # Record that this exact tree state passed, so the Stop hook can skip re-running checks.
  # Skipped if a check changed files (an auto-fixing linter, say), because then this state wasn't checked.
  after=$(state_hash 2>/dev/null)
  if [ -n "$after" ] && [ "$before" = "$after" ] && pass_file=$(git rev-parse --git-path agent-check-pass 2>/dev/null); then
    printf '%s\n' "$after" >"$pass_file" 2>/dev/null || true
  fi
  echo "agent-check ($mode): all passed"
  exit 0
fi
echo "agent-check ($mode): FAILED"
exit 1
