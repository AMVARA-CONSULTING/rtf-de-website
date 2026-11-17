#!/usr/bin/env bash
# Sync integration branch for RTF static site (main).
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"
BRANCH="${AGENT_INTEGRATION_BRANCH:-main}"
git fetch origin "$BRANCH" 2>/dev/null || git fetch origin || true
# stay on branch; rebase if clean enough
cur=$(git rev-parse --abbrev-ref HEAD)
if [[ "$cur" != "$BRANCH" ]]; then
  git checkout "$BRANCH" 2>/dev/null || git checkout -b "$BRANCH"
fi
if git rev-parse --verify "origin/$BRANCH" >/dev/null 2>&1; then
  git pull --rebase origin "$BRANCH" || git pull origin "$BRANCH" || true
fi
echo "git-sync: on $BRANCH @ $(git rev-parse --short HEAD)"
