#!/usr/bin/env bash
# Host-side deploy: fetch origin/prod → worktree → path-hash stamp → promote → health-check.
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
  echo "remote-deploy-prod: FAIL stamp-cache-bust.sh missing on origin/prod" >&2
  git worktree remove "$WT" --force || true
  exit 1
fi

"$WT/scripts/promote-www.sh" --source "$WT" --dest "$WWW" --backup "$BK"

# Drop previous hashed copies in www (keep unhashed sources + current VER only).
# Do NOT match bare font names like bebas-neue-...woff2 (they already contain hyphens).
python3 - "$WWW" "$VER" <<'PY'
import re, sys
from pathlib import Path
www = Path(sys.argv[1])
ver = sys.argv[2]
keep = f"-{ver}."
rules = [
    (www / "assets", re.compile(r"^index-[A-Za-z0-9._-]+\.js$")),
    (www / "assets", re.compile(r"^site-[A-Za-z0-9._-]+\.css$")),
    (www / "assets", re.compile(r"^robot3d-[A-Za-z0-9._-]+\.js$")),
    (www / "assets" / "fonts", re.compile(r"^(bebas-neue-latin-400-normal|dm-sans-latin-400-normal|dm-sans-latin-700-normal)-[A-Za-z0-9._-]+\.woff2$")),
    (www, re.compile(r"^frox_head-[A-Za-z0-9._-]+\.svg$")),
    (www, re.compile(r"^frox-logo-[A-Za-z0-9._-]+\.svg$")),
]
for base, rx in rules:
    if not base.is_dir():
        continue
    for p in base.iterdir():
        if not p.is_file() or not rx.match(p.name):
            continue
        if keep in p.name:
            continue
        p.unlink()
        print(f"cache-bust: removed old {p.relative_to(www)}")
PY

code_local="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' http://127.0.0.1:9086/ || true)"
code_js="$(curl -sS -o /dev/null -w '%{http_code}' -H 'Host: rtf.de' "http://127.0.0.1:9086/assets/index-${VER}.js" || true)"
code_pub="$(curl -sS -o /dev/null -w '%{http_code}' https://rtf.de/ || true)"

echo "health local=/$code_local js=$code_js public=$code_pub backup=$BK version=$VER"

if grep -q "assets/index-${VER}.js" "$WWW/index.html" && grep -q "assets/site-${VER}.css" "$WWW/index.html"; then
  if grep -qE 'assets/index\.js\?v=|assets/site\.css\?v=' "$WWW/index.html"; then
    echo "remote-deploy-prod: FAIL query-string bust still present" >&2
    git worktree remove "$WT" --force || rm -rf "$WT"
    exit 1
  fi
  echo "cache-bust: OK path-hashed index-${VER}.js / site-${VER}.css"
else
  echo "remote-deploy-prod: FAIL path-hash markers missing in www/index.html" >&2
  git worktree remove "$WT" --force || rm -rf "$WT"
  exit 1
fi

git worktree remove "$WT" --force || rm -rf "$WT"

if [[ "$code_local" != "200" || "$code_js" != "200" ]]; then
  echo "remote-deploy-prod: FAIL health check" >&2
  exit 1
fi

echo "remote-deploy-prod: OK"
