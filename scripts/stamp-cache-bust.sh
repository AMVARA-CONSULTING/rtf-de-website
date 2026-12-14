#!/usr/bin/env bash
# Stamp allowlisted HTML with ?v=<version> on mutable site assets (amvara.de-style
# cache bust without Angular output hashing). Safe with long Cache-Control on assets.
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
# Keep query values URL-safe / predictable
if [[ ! "$VERSION" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "stamp-cache-bust: invalid version '$VERSION'" >&2
  exit 2
fi

DIR="$(cd "$DIR" && pwd)"
shopt -s nullglob
files=("$DIR"/index.html)
[[ -f "$DIR/seasons.html" ]] && files+=("$DIR/seasons.html")

python3 - "$VERSION" "${files[@]}" <<'PY'
import re, sys
from pathlib import Path

version = sys.argv[1]
paths = [Path(p) for p in sys.argv[2:]]

# Paths we bust (relative href/src as used in HTML). Importmap vendor URLs intentionally skipped.
targets = [
    "assets/site.css",
    "assets/index.js",
    "assets/robot3d.js",
    "assets/fonts/bebas-neue-latin-400-normal.woff2",
    "assets/fonts/dm-sans-latin-400-normal.woff2",
    "assets/fonts/dm-sans-latin-700-normal.woff2",
    "frox_head.svg",
    "frox-logo.svg",
]

# Match href/src (and escaped \" in inline i18n strings) with optional existing ?v=
attr = r"""(?P<prefix>(?:href|src)=\\?[\"'])(?P<path>{path})(?:\?[^\"'\\]*)?(?P<suffix>\\?[\"'])"""

for path in paths:
    text = path.read_text(encoding="utf-8")
    original = text
    for rel in targets:
        pat = attr.format(path=re.escape(rel))
        text = re.sub(pat, lambda m: f"{m.group('prefix')}{rel}?v={version}{m.group('suffix')}", text)
    if text == original:
        print(f"stamp-cache-bust: warn — no asset refs rewritten in {path.name}", flush=True)
    else:
        path.write_text(text, encoding="utf-8")
        print(f"stamp-cache-bust: OK {path.name} v={version}", flush=True)
PY
