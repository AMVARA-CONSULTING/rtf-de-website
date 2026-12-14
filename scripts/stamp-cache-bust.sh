#!/usr/bin/env bash
# Content-addressed asset URLs for rtf.de (same idea as amvara.de Angular outputHashing).
# Copies mutable assets to <name>-<version>.<ext> and rewrites HTML to those PATHS
# (no query-string busting). HTML itself must stay Cache-Control: no-cache / short-lived.
set -euo pipefail

DIR=""
VERSION=""

usage() {
  echo "Usage: $0 --dir DIR --version VERSION" >&2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) DIR="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; usage; exit 2 ;;
  esac
done

[[ -n "$DIR" && -d "$DIR" ]] || { echo "--dir required" >&2; exit 2; }
[[ -n "$VERSION" ]] || { echo "--version required" >&2; exit 2; }
if [[ ! "$VERSION" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "stamp-cache-bust: invalid version '$VERSION'" >&2
  exit 2
fi

DIR="$(cd "$DIR" && pwd)"

# src_rel -> hashed_rel (paths relative to site root)
declare -a PAIRS=(
  "assets/site.css|assets/site-${VERSION}.css"
  "assets/index.js|assets/index-${VERSION}.js"
  "assets/robot3d.js|assets/robot3d-${VERSION}.js"
  "assets/fonts/bebas-neue-latin-400-normal.woff2|assets/fonts/bebas-neue-latin-400-normal-${VERSION}.woff2"
  "assets/fonts/dm-sans-latin-400-normal.woff2|assets/fonts/dm-sans-latin-400-normal-${VERSION}.woff2"
  "assets/fonts/dm-sans-latin-700-normal.woff2|assets/fonts/dm-sans-latin-700-normal-${VERSION}.woff2"
  "frox_head.svg|frox_head-${VERSION}.svg"
  "frox-logo.svg|frox-logo-${VERSION}.svg"
)

for pair in "${PAIRS[@]}"; do
  src="${pair%%|*}"
  dst="${pair##*|}"
  if [[ ! -f "$DIR/$src" ]]; then
    echo "stamp-cache-bust: skip missing $src" >&2
    continue
  fi
  mkdir -p "$DIR/$(dirname "$dst")"
  cp -a "$DIR/$src" "$DIR/$dst"
done

python3 - "$DIR" "$VERSION" "${PAIRS[@]}" <<'PY'
import re, sys
from pathlib import Path

root = Path(sys.argv[1])
version = sys.argv[2]
pairs = []
for item in sys.argv[3:]:
    src, dst = item.split("|", 1)
    pairs.append((src, dst))

files = [root / "index.html"]
if (root / "seasons.html").is_file():
    files.append(root / "seasons.html")

# Rewrite href/src (and escaped quotes inside inline i18n strings).
# Also strip any previous ?v= query on these paths.
attr = r"""(?P<prefix>(?:href|src)=\\?[\"'])(?P<path>{path})(?:\?[^\"'\\]*)?(?P<suffix>\\?[\"'])"""

for path in files:
    text = path.read_text(encoding="utf-8")
    original = text
    for src, dst in pairs:
        if not (root / src).is_file() and not (root / dst).is_file():
            continue
        pat = attr.format(path=re.escape(src))
        text = re.sub(pat, lambda m, d=dst: f"{m.group('prefix')}{d}{m.group('suffix')}", text)
        # If a previous deploy already used hashed names with another version, leave them;
        # HTML from git always references unhashed names.
    if text == original:
        print(f"stamp-cache-bust: warn — no HTML rewrites in {path.name}", flush=True)
    else:
        path.write_text(text, encoding="utf-8")
        print(f"stamp-cache-bust: OK {path.name} → *-{version}.*", flush=True)
PY
