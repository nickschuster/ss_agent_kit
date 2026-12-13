---
name: ship
description: Take the current branch from "done" to an open pull request. Runs full checks, gets an independent review, fixes blocking findings, records the review, then pushes and opens the PR. Use when the user says to ship, open a PR, or that the work is ready.
argument-hint: "[spec path or note for the reviewer]"
---

Ship the current branch. Work through these steps in order and don't skip any. If a step can't be completed, stop and report why instead of opening the PR.

1. **Preflight.**
   - If you're on the default branch (main or master), create a branch named for the work first: `git switch -c <type>/<short-slug>`.
   - Run `git status`. Commit the changes that belong to this task with a clear message that says why. Leave unrelated files out and mention them in your final report.
   - Run `git fetch origin`. If the branch is behind the default branch, rebase onto it. If the conflicts aren't trivial, stop and ask.

2. **Full checks.** Run `bash scripts/agent-check.sh full`. Fix any failures and commit the fixes. Don't open a PR on red checks. If a failure predates this branch, confirm that by checking out the base, and say so in the PR.

3. **Independent review.** Invoke the `review-branch` skill and wait for its report. Pass along $ARGUMENTS if given, otherwise the spec path if you know it. The reviewer runs in a fresh, read-only context and hasn't seen this conversation.

4. **Address the findings.**
   - Fix every **Blocking** finding. Fix **Should-fix** findings when the fix is small and clearly right. Otherwise list them in the PR as known follow-ups.
   - Don't gold-plate. Ignore style suggestions, and don't add abstractions or tests for cases that can't happen.
   - If you disagree with a finding, don't silently skip it. Give your reasoning in the PR description.
   - If you changed code, commit, re-run `bash scripts/agent-check.sh full`, and run `review-branch` once more. Do at most **two review rounds** in total. If blocking findings remain after the second round, stop and report them to the user. Don't open the PR.

5. **Record the review.** Run `bash .claude/skills/ship/mark-reviewed.sh`. It re-runs the full checks and records the reviewed commit, which unlocks `gh pr create`. It refuses if there are uncommitted changes.

6. **Push and open the PR.**
   - `git push -u origin HEAD`
   - Write the PR body to a temp file, then run `gh pr create --title "<concise title>" --body-file <file>`. Don't open it as a draft unless the user asked, because the CI reviewer skips drafts. The body should cover:
     - **What and why**: two or three sentences, with a link to the spec if there is one
     - **Verification**: the exact check commands you ran and their result, plus anything you verified by hand
     - **Review**: what the reviewer found, what you fixed, and anything you deferred or disagreed with, with your reasons
     - **Risk**: what a human reviewer should look at most closely, and anything that's hard to undo (migrations, data, public API)

7. **Report** the PR URL, the final verdict from the review, and anything left for the human to decide.
