---
name: rtf-site
description: >-
  Robotic Tech Frox public site (vanilla HTML/CSS/JS) for rtf.de.
  Use for static pages, assets, i18n dict, self-hosted fonts/Three.js, preview sync.
---

# RTF site

## Layout

- Repo root HTML + `assets/` (css/js/svg/models)
- Preview docroot: `../rtf_de/www/` on amvara2 (container `rtf_de` → `:9086`)
- Promote allowlist: `docs/promote/preview-www-allowlist.md` (HTML + brand SVGs + `assets/` only)
- Legacy archive (do not delete): `../rtf_de/data/`

## Hard rules

- Self-host dependencies; no CDN runtime loads
- English copy first; German via separate double-pass i18n task (`dict.de` in `index.html`)
- Production URL https://rtf.de ; preview https://rtf.amvara.de

## Verify

- `curl -sI https://rtf.amvara.de/`
- Local: `curl -sI http://127.0.0.1:9086/`
- After i18n: click DE or grep `dict.de` keys
