#!/usr/bin/env bash
# After a commit: optionally comment on GitHub issues.
# If the commit message already has Refs/Fixes/Closes #N, GitHub auto-links the
# commit on the issue timeline — do NOT post a duplicate comment.
#
# Usage (repo root):
#   ./scripts/link-commit-to-github-issues.sh HEAD

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

if [[ -f "$REPO_ROOT/agents/autoagents.env" ]]; then
  # shellcheck disable=SC1091
  set -a && source "$REPO_ROOT/agents/autoagents.env" && set +a
fi

# Kill-switch: set AGENT_LINK_COMMIT_COMMENTS=0 to never post comments (Refs-only).
if [[ "${AGENT_LINK_COMMIT_COMMENTS:-1}" == "0" ]]; then
  echo "link-commit-to-github-issues: comments disabled (AGENT_LINK_COMMIT_COMMENTS=0)"
  exit 0
fi

REF="${1:-HEAD}"
SHA="$(git rev-parse "$REF")"
MSG="$(git log -1 --pretty=%B "$SHA")"
SUBJECT="$(git log -1 --pretty=%s "$SHA")"

declare -A ISSUES=()
declare -A KEYWORDED=()

while IFS= read -r n; do
  [[ -n "$n" ]] && ISSUES["$n"]=1 && KEYWORDED["$n"]=1
done < <(echo "$MSG" | grep -oiE '(Refs|Fixes|Closes) #[0-9]+' | grep -oE '[0-9]+' || true)

while IFS= read -r path; do
  base="$(basename "$path")"
  if [[ "$base" =~ ^(FEAT|WIP|UNTESTED|TESTING|CLOSED|NEW)-([0-9]+)- ]]; then
    ISSUES["${BASH_REMATCH[2]}"]=1
  fi
done < <(git diff-tree --no-commit-id --name-only -r "$SHA" -- 'agents/tasks/' 2>/dev/null || true)

if [[ ${#ISSUES[@]} -eq 0 ]]; then
  echo "link-commit-to-github-issues: no issue numbers found for $SHA"
  exit 0
fi

REPO="${AGENT_GH_REPO:-AMVARA-CONSULTING/econsultants-website}"
WEB="${AGENT_GITHUB_URL:-https://github.com/${REPO}}"
BODY="Commit \`${SHA:0:7}\`: ${SUBJECT}"$'\n'"${WEB}/commit/${SHA}"

if ! command -v gh >/dev/null 2>&1; then
  echo "link-commit-to-github-issues: gh not on PATH — skip GitHub comments" >&2
  exit 0
fi

for num in "${!ISSUES[@]}"; do
  [[ "$num" == "0" ]] && continue
  # GitHub already shows "added a commit that references this issue" for keyworded SHAs.
  if [[ -n "${KEYWORDED[$num]:-}" ]]; then
    echo "Skipping comment on #$num — commit already has Refs/Fixes/Closes (GitHub auto-link)."
    continue
  fi
  # Idempotency: skip if this SHA was already commented
  if gh api "repos/${REPO}/issues/${num}/comments" --jq '.[].body' 2>/dev/null | grep -q "${SHA:0:7}"; then
    echo "Skipping comment on #$num — SHA ${SHA:0:7} already mentioned."
    continue
  fi
  echo "Commenting on GitHub issue #$num ..."
  gh issue comment "$num" --repo "$REPO" --body "$BODY" || true
done
