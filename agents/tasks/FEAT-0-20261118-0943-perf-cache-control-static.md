# FEAT: Cache-Control for static assets (same-origin)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P2 (Performance insight ~408 KiB; Ralf-aligned self-host efficiency)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/03-external-urls.txt`, `docs/before/00-headers.txt` (refresh headers dump if useful)
- **Lighthouse ref:** `cache-insight` / efficient cache lifetimes — vendor JS, fonts, CSS, SVG have no/weak Cache-Control

## Goal
Serve long-lived cache headers for static same-origin assets (Three vendor, fonts, CSS, SVG, GLB) while keeping HTML fresh enough. No CDN. Improves repeat-visit Performance insights.

## Hard constraints
1. **Ralf:** headers only on our origin (rtf.amvara.de / later rtf.de). Do not introduce a CDN or third-party cache.
2. Do not weaken CSP. Do not delete `../rtf_de/data/`.
3. Prefer configuring the existing stack: Apache inside `rtf_de` container and/or HAProxy on amvara2 (same places CSP was set). Document which layer owns Cache-Control.
4. English notes in the task/report only.
5. After evidence: `docs/after/cache-headers/00-headers.txt` with `curl -sI` samples for JS/CSS/font/HTML.
6. Commit locally any repo-side config you add (e.g. `.htaccess`); **do not push**. If only HAProxy on the host changes, record the path + snippet in the task evidence (and commit repo docs if the project keeps HAProxy snippets in-repo — follow existing CSP task pattern).

## Implementation notes (suggested)
- Long cache (e.g. `public, max-age=31536000, immutable` or similar) for:
  - `/assets/vendor/**`, `/assets/fonts/**`, `/assets/models/**`, versioned static files
- Shorter or no-cache for `index.html` (and HTML in general).
- Verify with `curl -sI https://rtf.amvara.de/assets/fonts/bebas-neue-latin-400-normal.woff2` and `three.module.js` that `Cache-Control` is present.
- Today those responses have ETag/Last-Modified but **no** Cache-Control.

## Testing instructions
1. `curl -sI` on font, `three.module.js`, `site.css`, `frox-logo.svg`, and `/` — assert Cache-Control policy matches the plan above.
2. CSP header still present and `default-src 'self'` (or current hardened policy) unchanged in intent.
3. Hard-reload site still works; first visit cold load OK.
4. Save header dumps under `docs/after/cache-headers/`.
5. Committer commits repo changes if any; no push.

## Acceptance
- Static assets expose efficient Cache-Control; HTML not frozen forever.
- Lighthouse cache insight improved or cleared for site-owned URLs.
- Evidence files saved; no CDN introduced.
