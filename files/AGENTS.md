# AGENTS.md

<!--
Instructions every coding agent reads at the start of a session (Claude Code, Codex, Cursor, Copilot, ...).
Keep it short (well under 200 lines). Only write down what an agent can't learn by reading the repo,
or would waste time rediscovering every session. Add a line when an agent makes the same mistake twice.
HTML comments like this one are for humans; Claude Code strips them before loading the file.
-->

## Commands

- Install dependencies with the package manager the lockfile implies. A new worktree has none installed, so do this first.
  <!-- TODO: replace with the exact command, e.g. `pnpm install` / `uv sync` / `go mod download` -->
- Fast checks (typecheck + lint): `bash scripts/agent-check.sh fast`
- Full checks (fast + tests): `bash scripts/agent-check.sh full`
  <!-- TODO: add how to run a single test file, e.g. `pnpm vitest run path/to/file.test.ts` -->

## Definition of done

- `bash scripts/agent-check.sh full` passes. When you report done, show the command and its result rather than just saying "tests pass".
- New or changed behavior has a test that would fail without your change.
- If the work has a spec in `docs/specs/`, every requirement in it is met. Note any deviations in the PR description.

## Workflow

- One task = one branch = one worktree. Never commit directly to the default branch.
- For anything non-trivial, write a spec in `docs/specs/` first, or follow the one you were given.
- Stay inside the task's scope. If you have to touch something outside it, say so in the PR.
- Keep commits small and focused. Commit messages say why, not just what.
- Before opening a PR, get an independent review of the diff. In Claude Code, `/ship` runs checks, review and PR creation in one step.
- If the same approach fails twice, stop and report what you tried instead of trying it a third time.

## Conventions

<!-- Only conventions that differ from defaults, or where the existing code would mislead. Examples:
- Use the error helpers in src/lib/errors.ts; never throw raw strings.
- src/legacy/ is still live, but don't copy its patterns into new code.
-->

## Gotchas

<!-- Things that cost time to rediscover. Examples:
- Integration tests need DATABASE_URL set; see .env.example.
- The generated client in src/gen/ is overwritten by `pnpm codegen`; never edit it by hand.
-->
