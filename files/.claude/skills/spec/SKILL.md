---
name: spec
description: Interview the user and write a short, testable spec before building anything non-trivial. Use when the user wants to plan a feature, or when a request is too vague to build without guessing.
argument-hint: "[feature or idea]"
---

Help me pin down a spec for: $ARGUMENTS

1. Read enough of the codebase to ask good questions. Don't write any code.
2. Interview me with multiple-choice questions, a few at a time, using AskUserQuestion where it's available. Cover whatever isn't pinned down yet: scope, behavior, edge cases, error handling, data and API shape, what's explicitly out of scope, and how we'll know it works. Stop when you could hand the spec to someone who has never seen this conversation.
3. Write `docs/specs/<YYYY-MM-DD>-<short-slug>.md` with these sections:
   - **Goal**: one or two sentences
   - **Non-goals**
   - **Requirements**: numbered, each one testable
   - **Edge cases**: each with the expected behavior
   - **Acceptance checks**: the tests or commands that prove it's done
   - **Open questions**: anything still undecided
4. Tell me the file path. Suggest building it in a fresh session in its own worktree, with the command to run: `claude -w <short-slug>`, then `build docs/specs/<file>`. If the spec splits into independent parts, say so and suggest one worktree per part.
