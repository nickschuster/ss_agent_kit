#!/usr/bin/env bash
# Protect the default branch so the last word always belongs to CI and a person, not an agent.
# Requires PRs, a passing `checks` job (from .github/workflows/ci.yml), and human approval,
# and blocks force pushes and deletion. This applies to admins too.
#
#   bash scripts/protect-main.sh                 # 1 approving review required
#   APPROVALS=0 bash scripts/protect-main.sh     # solo repo: you can't approve your own PRs
#   CHECK=build bash scripts/protect-main.sh     # if your required CI job has a different name
#
# Needs the GitHub CLI signed in with admin rights on the repo. Branch protection on private repos
# needs a paid GitHub plan. Run it after CI has run at least once, so GitHub knows the check name.
set -euo pipefail

approvals="${APPROVALS:-1}"
check="${CHECK:-checks}"
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner)
branch=$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)

echo "Protecting $repo@$branch: PR required, '$check' must pass, $approvals approval(s), no force pushes."
gh api -X PUT "repos/$repo/branches/$branch/protection" --input - <<EOF
{
  "required_status_checks": { "strict": true, "contexts": ["$check"] },
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "required_approving_review_count": $approvals,
    "dismiss_stale_reviews": true
  },
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
echo "Done."
