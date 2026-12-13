---
name: review-branch
description: Independent, read-only review of the current branch's changes against their spec and REVIEW.md. Use before opening a pull request (/ship runs it), or when asked to review the branch.
argument-hint: "[spec path or extra focus]"
context: fork
agent: reviewer
background: false
---

Review the changes on the current branch.

1. **Find the base.** Run `git rev-parse --abbrev-ref origin/HEAD` and call the ref it prints BASE. If that fails, use the first of `origin/main`, `origin/master`, `main` or `master` that `git rev-parse --verify <ref>` accepts.
2. **Read the change.**
   - `git log --oneline BASE..HEAD`
   - `git diff --stat BASE...HEAD`
   - `git diff BASE...HEAD`
   - `git status --short`. Mention any uncommitted or untracked files, since they won't be in the PR.
3. **Find the spec.** In order: a path given here ($ARGUMENTS), a file under `docs/specs/` that this branch adds or changes, `SPEC.md`, or the commit messages. Say which one you used. If there's no spec, review against what the commits claim to do.
4. **Read `REVIEW.md`** and apply it.
5. **Read around the change.** Look at callers of changed functions, the tests that cover the changed code, and any config or schema it depends on.

Report in exactly this format:

```
## Review: <branch> (<BASE>..<short HEAD>)
Spec: <path or "none: reviewed against commit messages">

### Blocking
- `file:line`: <what breaks>. Scenario: <input/state → wrong result>. Fix: <suggestion>.

### Should-fix
- ...

### Notes
- ...

### Spec coverage
- <requirement>: <met / missing / partially met, with where>

Verdict: PASS (no blocking findings) | CHANGES NEEDED (n blocking)
```

Leave a section out if it would be empty, but always include Spec coverage and the Verdict.
