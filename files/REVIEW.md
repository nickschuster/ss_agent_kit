# Review rules

These rules apply to every review in this repository: the `reviewer` subagent run by `/ship`, Claude Code's built-in `/code-review`, and the PR review in CI.

## Report only what affects correctness

Report issues that affect correctness, security, data integrity, or the spec. Skip style, naming, formatting, and "could be cleaner" suggestions, since formatters and linters handle those. If a reviewer is asked to find problems it will always find *something*, and fixing every nitpick adds needless abstraction and tests for cases that can't happen.

For each finding, give:

- `file:line`
- What breaks, as a concrete scenario: this input or state leads to this wrong result
- A suggested fix
- A severity: **blocking** (must fix before merge), **should-fix**, or **note**

## Always check

- Every requirement in the linked spec (`docs/specs/...`) is implemented, and every listed edge case has a test.
- Tests exercise the new behavior, meaning they would fail without the change. Tests that only pass don't count.
- Error paths, empty or null inputs, boundaries, and concurrency in the changed code.
- Changes outside the stated scope of the branch.
- Secrets, credentials, or personal data in code, logs, fixtures, or commit contents.
- Schema, API, migration, and config changes are backward compatible, or the PR says they aren't.

## Don't flag

- Pre-existing problems in code the branch didn't touch. Mention them once at most, as a note.
- Hypothetical cases that the types or the callers rule out.
