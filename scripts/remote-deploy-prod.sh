#!/usr/bin/env bash
# Host-side deploy: fetch origin/prod into a worktree, stamp cache-bust, promote allowlist to www, health-check.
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

VER="$(git rev-parse --short=8 origin/prod)"
if [[ -x "$WT/scripts/stamp-cache-bust.sh" ]]; then
  "$WT/scripts/stamp-cache-bust.sh" --dir "$WT" --version "$VER"
else
  echo "remote-deploy-prod: warn — stamp-cache-bust.sh missing; promoting without bust" >&2
fi

"$WT/scripts/promote-www.sh" --source "$WT" --dest "$WWW" --backup "$BK"

code_local="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' http://127.0.0.1:9086/ || true)"
code_js="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' http://127.0.0.1:9086/assets/index.js || true)"
code_pub="$(curl -sS -o /dev/null -w '%{http_code}' https://rtf.de/ || true)"

echo "health local=/$code_local js=$code_js public=$code_pub backup=$BK version=$VER"

# Confirm bust landed in promoted HTML
if grep -q "assets/index.js?v=${VER}" "$WWW/index.html" && grep -q "assets/site.css?v=${VER}" "$WWW/index.html"; then
  echo "cache-bust: OK index.js/site.css ?v=${VER}"
else
  echo "remote-deploy-prod: FAIL cache-bust markers missing in www/index.html" >&2
  git worktree remove "$WT" --force || rm -rf "$WT"
  exit 1
fi

git worktree remove "$WT" --force || rm -rf "$WT"

if [[ "$code_local" != "200" || "$code_js" != "200" ]]; then
  echo "remote-deploy-prod: FAIL health check" >&2
  exit 1
fi

echo "remote-deploy-prod: OK"
