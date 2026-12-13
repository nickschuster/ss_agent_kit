#!/usr/bin/env bash
# PostToolUse hook (Edit|Write): format the file Claude just changed, using the formatter the project
# already has. Never blocks; a missing formatter just means nothing happens.
. "$(dirname "$0")/lib.sh"

input=$(cat)
file=$(json_get "$input" .tool_input.file_path)
[ -n "$file" ] && [ -f "$file" ] || exit 0
cd_repo_root "$input" || exit 0

case "$file" in
  *.js | *.jsx | *.ts | *.tsx | *.mjs | *.cjs | *.mts | *.cts | *.json | *.jsonc | *.css | *.scss | *.less | \
    *.html | *.vue | *.svelte | *.md | *.mdx | *.yml | *.yaml | *.graphql)
    if [ -x node_modules/.bin/biome ] && { [ -f biome.json ] || [ -f biome.jsonc ]; }; then
      node_modules/.bin/biome format --write "$file" >/dev/null 2>&1
    elif [ -x node_modules/.bin/prettier ]; then
      node_modules/.bin/prettier --write --ignore-unknown "$file" >/dev/null 2>&1
    fi
    ;;
  *.py | *.pyi)
    ruff=""
    if [ -x .venv/bin/ruff ]; then ruff=.venv/bin/ruff; elif command -v ruff >/dev/null 2>&1; then ruff=ruff; fi
    black=""
    if [ -x .venv/bin/black ]; then black=.venv/bin/black; elif command -v black >/dev/null 2>&1; then black=black; fi
    if [ -n "$ruff" ] && { [ -f ruff.toml ] || [ -f .ruff.toml ] || grep -qs '^\[tool\.ruff' pyproject.toml; }; then
      "$ruff" format --quiet "$file" >/dev/null 2>&1
    elif [ -n "$black" ] && grep -qs '^\[tool\.black' pyproject.toml; then
      "$black" --quiet "$file" >/dev/null 2>&1
    fi
    ;;
  *.go)
    command -v gofmt >/dev/null 2>&1 && gofmt -w "$file" >/dev/null 2>&1
    ;;
  *.rs)
    [ -f Cargo.toml ] && command -v cargo >/dev/null 2>&1 && cargo fmt --quiet >/dev/null 2>&1
    ;;
esac
exit 0
