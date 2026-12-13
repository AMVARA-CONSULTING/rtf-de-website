#!/usr/bin/env bash
# Host-side deploy: fetch origin/prod into a worktree, promote allowlist to www, health-check.
# Intended as SSH forced-command for the GitHub Actions deploy key.
set -euo pipefail

REPO="/home/amvara/projects/amvara1/robotic-tech-frox.github.io"
WWW="/home/amvara/projects/amvara1/rtf_de/www"
WT="/tmp/rtf-prod-deploy-wt"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BK="/home/amvara/projects/amvara1/rtf_de/www.bak-gha-${STAMP}"

export GIT_TERMINAL_PROMPT=0

cd "$REPO"
git fetch origin prod
git worktree prune || true
rm -rf "$WT"
git worktree add --detach "$WT" origin/prod

if [[ ! -x "$WT/scripts/promote-www.sh" ]]; then
  echo "remote-deploy-prod: promote-www.sh missing on origin/prod" >&2
  git worktree remove "$WT" --force || true
  exit 1
fi

"$WT/scripts/promote-www.sh" --source "$WT" --dest "$WWW" --backup "$BK"

# Health checks (local container + public if possible)
code_local="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' http://127.0.0.1:9086/ || true)"
code_js="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' http://127.0.0.1:9086/assets/index.js || true)"
code_pub="$(curl -sS -o /dev/null -w '%{http_code}' https://rtf.de/ || true)"

echo "health local=/$code_local js=$code_js public=$code_pub backup=$BK"

git worktree remove "$WT" --force || rm -rf "$WT"

if [[ "$code_local" != "200" || "$code_js" != "200" ]]; then
  echo "remote-deploy-prod: FAIL health check" >&2
  exit 1
fi

echo "remote-deploy-prod: OK"
