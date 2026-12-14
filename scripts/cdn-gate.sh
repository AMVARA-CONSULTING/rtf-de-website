#!/usr/bin/env bash
# Fail if allowlisted site files reference third-party CDNs / remote script hosts.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

paths=()
for p in index.html seasons.html frox-logo.svg frox_head.svg og-image.png apple-touch-icon.png robots.txt sitemap.xml; do
  [[ -e "$p" ]] && paths+=("$p")
done
[[ -d assets ]] && paths+=(assets)

if ((${#paths[@]} == 0)); then
  echo "cdn-gate: no site paths found" >&2
  exit 1
fi

pattern='(cdn\.jsdelivr\.net|unpkg\.com|cdnjs\.cloudflare\.com|fonts\.googleapis\.com|fonts\.gstatic\.com|ajax\.googleapis\.com|code\.jquery\.com|stackpath\.bootstrapcdn\.com|maxcdn\.bootstrapcdn\.com|use\.fontawesome\.com|kit\.fontawesome\.com)'

hits="$(grep -RInE -I --exclude-dir=vendor "$pattern" "${paths[@]}" 2>/dev/null || true)"
if [[ -n "$hits" ]]; then
  echo "cdn-gate: FAIL — third-party CDN / remote font hosts found:" >&2
  echo "$hits" >&2
  exit 1
fi

echo "cdn-gate: OK ($(printf '%s ' "${paths[@]}"))"
