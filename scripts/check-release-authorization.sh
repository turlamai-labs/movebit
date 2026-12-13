#!/usr/bin/env bash
# A stable release must originate in an explicitly reviewed, same-repository
# release PR merged to main. Approval is checked at tag time so this gate
# remains fail-closed even when classic branch protection is unavailable.
set -euo pipefail
source_file="\${1:?version source required}"
: "\${GH_REPO:?}" "\${GITHUB_SHA:?}"
if [[ "$source_file" == rivet.rktd ]]; then
  version="$(sed -nE 's/^[[:space:]]*\(version \. "([0-9]+\.[0-9]+\.[0-9]+)"\).*/\1/p' "$source_file")"
else
  version="$(tr -d '[:space:]' < "$source_file")"
fi
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "::error::Invalid stable version"; exit 1; }
# The API returns associated PRs, including squash merges. Require the
# exact merge commit, same repo, main base and matching release branch.
pr="$(gh api --paginate "repos/$GH_REPO/commits/$GITHUB_SHA/pulls?per_page=100" --jq '.[] | select(.merged_at != null) | [.number,.merge_commit_sha,.base.ref,.head.ref,.head.repo.full_name] | @tsv' | awk -F '\t' -v sha="$GITHUB_SHA" -v repo="$GH_REPO" -v branch="release/v$version" '$2==sha && $3=="main" && $4==branch && $5==repo {print $1}')"
[[ "$pr" =~ ^[0-9]+$ ]] || { echo "::error::No unique merged release PR for exact commit/version"; exit 1; }
# Confirm the version source was part of the reviewed change, not a normal push.
gh api --paginate "repos/$GH_REPO/pulls/$pr/files?per_page=100" --jq '.[].filename' | grep -Fx "$source_file" >/dev/null
# Require a review of the exact PR head. A stale approval must not authorize
# a later commit, and a subsequent CHANGES_REQUESTED/COMMENTED review by the
# same reviewer supersedes their previous approval.
metadata="$(gh api "repos/$GH_REPO/pulls/$pr" --jq '[.head.sha,.user.login] | @tsv')"
IFS=$'\t' read -r pr_head pr_author <<< "$metadata"
[[ "$pr_head" =~ ^[0-9a-f]{40}$ && -n "$pr_author" ]] || { echo "::error::Could not resolve release PR head and author"; exit 1; }
if ! gh api --paginate "repos/$GH_REPO/pulls/$pr/reviews?per_page=100" --jq '.[] | [.user.login,.state,.submitted_at,.commit_id] | @tsv' |
  sort -t $'\t' -k1,1 -k3,3 |
  awk -F '\t' -v author="$pr_author" -v head="$pr_head" '
    $1 != "" && $1 != author && $4 == head { state[$1] = $2 }
    END {
      for (reviewer in state) if (state[reviewer] == "APPROVED") exit 0
      exit 1
    }'
then
  echo "::error::Release PR requires a current APPROVED review from someone other than its author"
  exit 1
fi
# Ensure the version itself changed, not just another manifest setting.
parent="$(git rev-parse "$GITHUB_SHA^1")"
previous="$(git show "$parent:$source_file")"
if [[ "$source_file" == rivet.rktd ]]; then
  previous="$(printf '%s\n' "$previous" | sed -nE 's/^[[:space:]]*\(version \. "([0-9]+\.[0-9]+\.[0-9]+)"\).*/\1/p')"
else
  previous="$(printf '%s' "$previous" | tr -d '[:space:]')"
fi
[[ -n "$previous" && "$previous" != "$version" ]] || { echo "::error::Version did not change"; exit 1; }
echo "Authorized release PR #$pr for v$version at $GITHUB_SHA (approved by a non-author reviewer)"
