#!/usr/bin/env bash
# Install the agent kit into a git repository. Never overwrites: if a file already exists and
# differs, the kit's version is written next to it as <file>.agent-kit for you to merge by hand.
#
#   bash install.sh [path/to/repo]      (defaults to the current directory)
set -euo pipefail

kit="$(cd "$(dirname "$0")" && pwd)/files"
target_in="${1:-.}"
# cd and git print their own errors to stderr; we add context after them.
if ! target=$(cd "$target_in" && git rev-parse --show-toplevel); then
  echo "install: $target_in isn't a readable directory inside a git repository (see the error above)." >&2
  exit 1
fi

echo "Installing agent kit into $target"
echo

cd "$kit"
find . -type f ! -name '.DS_Store' | sed 's|^\./||' | sort | while IFS= read -r f; do
  dest="$target/$f"
  if [ -e "$dest" ]; then
    if cmp -s "$f" "$dest"; then
      echo "  same     $f"
    else
      cp "$f" "$dest.agent-kit"
      echo "  MERGE    $f  (exists; kit version saved as $f.agent-kit)"
    fi
  else
    mkdir -p "$(dirname "$dest")"
    cp "$f" "$dest"
    echo "  added    $f"
  fi
done

# Make scripts executable (git records the bit, so it survives clones and worktrees).
find "$target/scripts" "$target/.claude" -name '*.sh' -exec chmod +x {} + 2>/dev/null || true

# Keep worktrees and personal files out of git.
gitignore="$target/.gitignore"
touch "$gitignore"
for line in ".claude/worktrees/" ".claude/settings.local.json" "CLAUDE.local.md"; do
  if ! grep -qxF "$line" "$gitignore"; then
    [ -s "$gitignore" ] && [ -n "$(tail -c1 "$gitignore")" ] && echo >>"$gitignore"
    echo "$line" >>"$gitignore"
    echo "  .gitignore += $line"
  fi
done

echo
missing=""
command -v jq >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || missing="$missing jq-or-python3"
command -v gh >/dev/null 2>&1 || missing="$missing gh"
[ -n "$missing" ] && echo "Install these before using the kit:$missing" && echo

cat <<'EOF'
Next steps (README.md has the details):
  1. Merge any *.agent-kit files shown as MERGE above, then delete them.
  2. Fill in the TODOs in AGENTS.md and .github/workflows/ci.yml.
  3. Run `bash scripts/agent-check.sh full` and make sure it detects and passes your checks.
  4. Commit everything to your default branch. Worktrees are created from it, so the kit has to be there.
  5. Run `claude` once in the repo and accept the workspace-trust prompt, which enables the hooks.
  6. Optional: run /install-github-app in Claude Code for the PR-review workflow, and
     `bash scripts/protect-main.sh` once CI has run.
EOF
