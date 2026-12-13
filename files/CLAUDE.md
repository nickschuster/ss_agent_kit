@AGENTS.md

## Claude Code

- Start new features with `/spec`. Ship finished work with `/ship`, which runs checks, then an independent review, then opens the PR.
- A hook blocks `gh pr create` until the branch has passed review at its current commit, so go through `/ship` rather than opening PRs by hand.
- Fast checks run automatically when you finish a turn that changed code. If they fail, fix them, or say plainly why a failure is unrelated to your change.
