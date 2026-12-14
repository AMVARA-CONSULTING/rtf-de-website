#!/usr/bin/env bash
# Promote allowlisted static site files into rtf_de/www (live DocumentRoot).
set -euo pipefail

SOURCE=""
DEST=""
BACKUP=""
SKIP_CDN_GATE=0

usage() {
  cat <<USAGE
Usage: $0 --source DIR --dest DIR [--backup DIR] [--skip-cdn-gate]
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source) SOURCE="$2"; shift 2 ;;
    --dest) DEST="$2"; shift 2 ;;
    --backup) BACKUP="$2"; shift 2 ;;
    --skip-cdn-gate) SKIP_CDN_GATE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; usage; exit 2 ;;
  esac
done

[[ -n "$SOURCE" && -d "$SOURCE" ]] || { echo "--source must be a directory" >&2; exit 2; }
[[ -n "$DEST" && -d "$DEST" ]] || { echo "--dest must be an existing directory" >&2; exit 2; }

SOURCE="$(cd "$SOURCE" && pwd)"
DEST="$(cd "$DEST" && pwd)"

if [[ "$SKIP_CDN_GATE" -eq 0 ]]; then
  if [[ -x "$SOURCE/scripts/cdn-gate.sh" ]]; then
    (cd "$SOURCE" && ./scripts/cdn-gate.sh)
  else
    echo "promote-www: warn — cdn-gate.sh missing in source; continuing" >&2
  fi
fi

if [[ -n "$BACKUP" ]]; then
  mkdir -p "$BACKUP"
  for f in index.html seasons.html frox-logo.svg frox_head.svg og-image.png apple-touch-icon.png robots.txt sitemap.xml; do
    if [[ -e "$DEST/$f" ]]; then
      mkdir -p "$BACKUP/$(dirname "$f")"
      cp -a "$DEST/$f" "$BACKUP/$f"
    fi
  done
  if [[ -d "$DEST/assets" ]]; then
    rsync -a "$DEST/assets/" "$BACKUP/assets/"
  fi
  echo "promote-www: backup -> $BACKUP"
fi

rsync -a \
  --include='index.html' \
  --include='seasons.html' \
  --include='frox-logo.svg' \
  --include='frox_head.svg' \
  --include='og-image.png' \
  --include='apple-touch-icon.png' \
  --include='robots.txt' \
  --include='sitemap.xml' \
  --exclude='*' \
  "$SOURCE"/ "$DEST"/

if [[ -d "$SOURCE/assets" ]]; then
  rsync -a \
    --exclude='*.bak' \
    --exclude='*.bak-*' \
    --exclude='*.bak_*' \
    "$SOURCE/assets/" "$DEST/assets/"
fi

echo "promote-www: OK $SOURCE -> $DEST"
