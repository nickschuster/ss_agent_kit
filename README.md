# Agent kit: a drop-in setup for working with coding agents

This kit gives a repo the habits that make agent work trustworthy:

- a short instructions file that every agent reads
- one command that checks everything
- checks that run automatically
- an independent reviewer that can't edit code
- a gate that blocks opening a PR until review has passed
- CI and branch protection, so a person always has the last word

It's built for Claude Code. AGENTS.md, the check script, CI and branch protection also work with any other agent.

## What's in the box

| File | What it does | Enforced or guidance |
| --- | --- | --- |
| `AGENTS.md` | Short project instructions read by Claude Code, Codex, Cursor, Copilot and others: commands, definition of done, workflow rules | Guidance |
| `CLAUDE.md` | Imports AGENTS.md and adds a few Claude-specific lines | Guidance |
| `REVIEW.md` | Review rules (correctness only, no style nitpicks) used by every reviewer: `/ship`, `/code-review`, CI | Guidance |
| `scripts/agent-check.sh` | `fast` (typecheck + lint) or `full` (+ tests). Detects Node/TS, Python, Go and Rust, or you pin the commands | n/a |
| `.claude/settings.json` | Permissions (secrets unreadable, no direct pushes to main, force pushes ask first) and the hooks below | **Enforced** |
| `.claude/hooks/format.sh` | Formats each file Claude edits, using your project's formatter | **Enforced** |
| `.claude/hooks/stop-check.sh` | When Claude ends a turn that changed code, runs the fast checks and sends Claude back if they fail | **Enforced** |
| `.claude/hooks/require-review-before-pr.sh` | Blocks `gh pr create` (and GitHub MCP PR tools) until the branch passed review at its current commit | **Enforced** |
| `.claude/agents/reviewer.md` + `hooks/readonly-bash.sh` | Fresh-context reviewer. It can read files and run read-only git, and nothing else | **Enforced** read-only |
| `.claude/skills/spec/` | `/spec`: interviews you, then writes `docs/specs/<date>-<slug>.md` with testable requirements | Workflow |
| `.claude/skills/review-branch/` | Runs the reviewer on the branch diff against its spec, waits for the result, and returns a structured verdict | Workflow |
| `.claude/skills/ship/` | `/ship`: full checks → review → fix → re-review (two rounds max) → record review → push → PR with evidence | Workflow |
| `.worktreeinclude` | Copies `.env` files into each new worktree | n/a |
| `.github/workflows/ci.yml` | Runs `agent-check.sh full` on every PR | **Enforced** once required |
| `.github/workflows/claude-review.yml` | Second, independent Claude review posted as inline PR comments | Advisory |
| `scripts/protect-main.sh` | Requires PRs, green CI and a human approval on the default branch. Applies to admins too | **Enforced** |

## Setup (about 10 minutes)

You need git, the GitHub CLI (`gh`), jq or python3, and a recent Claude Code. Claude Code reads AGENTS.md natively from v2.1.277, but this kit imports it from CLAUDE.md, so older versions work too. On Windows, the hooks need Git Bash or WSL.

1. **Install into your repo.** This never overwrites existing files:
   ```bash
   bash install.sh /path/to/your/repo
   ```
   If a file already existed (your own `CLAUDE.md` or `.claude/settings.json`, say), the kit's version is saved as `<file>.agent-kit`. Merge it by hand, then delete the copy. For an existing CLAUDE.md, add `@AGENTS.md` at the top and move anything shared with other tools into AGENTS.md.

2. **Fill in the TODOs.** In `AGENTS.md`, add the exact install command and how to run one test. In `ci.yml`, add your toolchain setup and dependency install step.

3. **Check that the checks work:**
   ```bash
   bash scripts/agent-check.sh full
   ```
   It should print a `PASS` line for each typecheck, lint and test command. If it detects the wrong thing (common in monorepos), set `FAST_CMDS` and `TEST_CMDS` at the top of the script. The Python checks only run tools you've configured (`[tool.ruff]`, `[tool.mypy]`, pytest), so a linter the project doesn't use can never fail it.

4. **Commit it all to your default branch.** New worktrees branch from there, so the kit has to be in it.

5. **Run `claude` once in the repo and accept the workspace-trust prompt.** Project hooks, and the reviewer's read-only hook, don't run until you do. Type `/hooks` to confirm they loaded.

6. **CI review (optional).** In Claude Code, run `/install-github-app`. Install the app, choose a credential, and **deselect the PR-review workflow**, because this kit ships its own (`claude-review.yml`). Keep the `@claude` mentions workflow if you want it. If your org has Claude's managed Code Review turned on, delete `claude-review.yml` instead. Managed review reads REVIEW.md too.

7. **Protect the default branch** after CI has run once:
   ```bash
   bash scripts/protect-main.sh                # 1 human approval required
   APPROVALS=0 bash scripts/protect-main.sh    # solo repo
   ```

## Daily workflow

### One task

```text
claude -w rate-limit           # new worktree + branch; dependencies aren't installed yet
> /spec rate limiting for the public API
  ...answer the questions; it writes docs/specs/2026-12-12-rate-limit.md
> /clear
> build docs/specs/2026-12-12-rate-limit.md. be ambitious: handle the edge cases in the spec
  ...the formatter runs on every edit, and fast checks run whenever Claude stops
> /ship
  ...full checks → independent review → fixes → PR with verification and review notes
```

Steer early. Watch the first minute and press `Esc` if it drifts. If you've corrected the same thing twice, `/clear` and write one better prompt instead of a third correction.

### Several tasks at once

- **One task = one branch = one worktree = one session.** Run `claude -w <name>` in a separate terminal for each, or use parallel sessions in the desktop app. `claude agents` shows everything running in the background on your machine (research preview).
- **Keep it to about three to five at once.** Your review bandwidth is the limit, not the agents. Split work so two tasks never edit the same files. If they would, do them one after the other.
- **Merge one at a time.** CI with `strict: true` makes each PR rebase onto the latest main before it can merge, so conflicts surface one at a time instead of all at the end.
- **For one big mechanical change** (rename an API across 200 files, say), use `/batch <instruction>`. It plans the work, splits it into units, and gives each unit its own worktree and PR.

### Unattended runs

Before you walk away, make sure the run knows what done looks like (a spec or a failing test), can check itself (this kit), is limited in what it can touch (a worktree, permissions, branch protection), has a hard stop (turn and budget caps), and ends with a person approving the PR.

```bash
claude -p --worktree fix-123 \
  "Fix issue #123 (read it with: gh issue view 123). Follow AGENTS.md. When the full checks pass, run /ship." \
  --permission-mode auto --max-turns 80 --max-budget-usd 10
```

Worktrees from `-p` runs aren't cleaned up automatically. Run `git worktree list`, then `git worktree remove <path>`. For recurring jobs, `/schedule` sets up a cloud scheduled task, and branch protection keeps those runs off main too.

## How the PR gate works

1. `/ship` runs `agent-check.sh full`, then invokes `review-branch`. That forks the `reviewer` subagent with a clean context and waits for its report.
2. The reviewer reads the diff, the spec and REVIEW.md, and returns blocking, should-fix and note findings, plus spec coverage and a verdict.
3. `/ship` fixes the blocking findings and re-reviews once at most. If blocking findings remain after two rounds, it stops and reports to you.
4. `mark-reviewed.sh` re-runs the full checks and records the commit as `refs/agent-reviewed/<branch>`.
5. The PreToolUse hook lets `gh pr create` through only if that ref equals HEAD and the tree is clean. Any new commit locks it again.

The gate stops an agent from forgetting the review. It isn't a security boundary: an agent determined to get around it could. The hard gates are CI and branch protection, which apply to every agent and every person.

## Customizing

- **Checks:** set `FAST_CMDS` and `TEST_CMDS` in `scripts/agent-check.sh`. Keep `fast` fast, because it runs every time Claude finishes a turn that changed code.
- **Rules that must never be broken:** add deny rules to `.claude/settings.json`, such as `"Edit(migrations/**)"` or `"Edit(src/gen/**)"`, rather than strongly worded lines in AGENTS.md. Keep preferences in AGENTS.md. Only rules with zero exceptions belong in settings.
- **Personal preferences:** put them in `CLAUDE.local.md` (gitignored) or `~/.claude/CLAUDE.md`.
- **Reviewer:** add `model: <name>` to `.claude/agents/reviewer.md` to use a different model for review. Raise or lower `effort` to trade depth for speed.
- **Too heavy for a repo?** Delete the `Stop` block from `.claude/settings.json`, and the review gate's two `PreToolUse` blocks, but keep CI and branch protection.
- **Prune old review refs:**
  ```bash
  git for-each-ref --format='%(refname)' refs/agent-reviewed | xargs -n1 git update-ref -d
  ```

## Troubleshooting

- **Hooks don't fire:** accept the trust prompt by running `claude` in the repo. Then check `/hooks`, and make sure the kit is committed on the branch your worktree came from.
- **Stop hook keeps flagging an unrelated failure:** it blocks each code state only once. Claude can explain the failure and finish, and you'll only be blocked again after the code changes. Fix the failure on main to stop it for good.
- **"no checks detected":** the stack wasn't recognized, or the tools aren't installed in this worktree. Install dependencies, or set `FAST_CMDS` and `TEST_CMDS`.
- **The reviewer says a command was blocked:** that's intended. It can use Read, Grep and Glob, plus read-only git.
- **CI review doesn't comment:** it skips draft PRs and PRs from forks, which get no secrets. Check that the Claude GitHub App is installed and the secret is set.
