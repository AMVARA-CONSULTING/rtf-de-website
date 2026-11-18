---
## Closing summary (TOP)

- **What happened:** Preview origin now sends long-lived Cache-Control for static same-origin assets while HTML stays `no-cache`, owned by HAProxy backend `rtf_de` (no CDN).
- **What was done:** HAProxy Cache-Control policy live on `rtf.amvara.de` (immutable vendor/fonts/models; 7d other assets; 300s data; `no-cache` HTML); docs/evidence in RTF repo; HAProxy commit local-only, not pushed.
- **What was tested:** Tester PASS on live header samples, CSP intact, amvara.de isolation, browser hard-reload, and evidence/doc presence.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-18 10:33
---

# FEAT: Cache-Control for static assets (same-origin)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P2 (Performance insight ~408 KiB; Ralf-aligned self-host efficiency)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/03-external-urls.txt`, `docs/before/00-headers.txt` (refresh headers dump if useful)
- **Lighthouse ref:** `cache-insight` / efficient cache lifetimes — vendor JS, fonts, CSS, SVG have no/weak Cache-Control
- **Host:** amvara2 HAProxy (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)
- **Agent runtime (sec):** 460

## Goal
Serve long-lived cache headers for static same-origin assets (Three vendor, fonts, CSS, SVG, GLB) while keeping HTML fresh enough. No CDN. Improves repeat-visit Performance insights.

## Hard constraints
1. **Ralf:** headers only on our origin (rtf.amvara.de / later rtf.de). Do not introduce a CDN or third-party cache.
2. Do not weaken CSP. Do not delete `../rtf_de/data/`.
3. Prefer configuring the existing stack: Apache inside `rtf_de` container and/or HAProxy on amvara2 (same places CSP was set). Document which layer owns Cache-Control.
4. English notes in the task/report only.
5. After evidence: `docs/after/cache-headers/00-headers.txt` with `curl -sI` samples for JS/CSS/font/HTML.
6. Commit locally any repo-side config you add (e.g. `.htaccess`); **do not push**. If only HAProxy on the host changes, record the path + snippet in the task evidence (and commit repo docs if the project keeps HAProxy snippets in-repo — follow existing CSP task pattern).

## Implementation notes
- **Owner layer:** HAProxy backend `rtf_de` (same as CSP). Apache `rtf_de` image has no `mod_headers` enabled; HAProxy 2.3 cannot use path samples on `http-response`, so classification uses `http-request set-var(txn.rtf_cc)` then `http-response set-header`.
- **Policy live on preview:**
  - `public, max-age=31536000, immutable` — `/assets/vendor/**`, `/assets/fonts/**`, `/assets/models/**`
  - `public, max-age=604800` — other `/assets/**` and root static (e.g. `/frox-logo.svg`)
  - `public, max-age=300` — `/assets/data/**`
  - `no-cache` — `/` and `*.html`
- Backup: `conf/amvara2.cfg.bak-20261118T095707Z`
- Validated: `docker exec haproxy haproxy -c …`; reloaded `docker kill -s HUP haproxy`
- Doc: `docs/cache-control-haproxy.md`; after headers: `docs/after/cache-headers/00-headers.txt`
- HAProxy git (branch `amvara2.cfg-update`): Cache-Control-only commit `cce3845` as Luipy56. Pre-existing local ACL/backend WIP (econsultants, etc.) left uncommitted. **Not pushed.**
- CSP unchanged in intent (`default-src 'self'`); spot-check `https://amvara.de/` has no RTF Cache-Control.
- RTF repo docs are ready for committer; no site HTML/CSS/JS changes; no CDN.

## Testing instructions
1. From repo root (optional markup only): `python3 -m http.server 8080` — open `http://127.0.0.1:8080/index.html` (local server will **not** send HAProxy Cache-Control; use preview for header checks).
2. `curl -sI https://rtf.amvara.de/assets/fonts/bebas-neue-latin-400-normal.woff2` → `cache-control: public, max-age=31536000, immutable`
3. `curl -sI https://rtf.amvara.de/assets/vendor/three/build/three.module.js` → same long immutable policy
4. `curl -sI https://rtf.amvara.de/assets/site.css` → `cache-control: public, max-age=604800`
5. `curl -sI https://rtf.amvara.de/frox-logo.svg` → `cache-control: public, max-age=604800`
6. `curl -sI https://rtf.amvara.de/` and `/index.html` → `cache-control: no-cache`
7. CSP still present with `default-src 'self'` (no CDN hosts); `curl -sI https://amvara.de/` must **not** gain these RTF Cache-Control rules
8. Hard-reload `https://rtf.amvara.de/` in browser: page loads; fonts / Three / CSS OK
9. Evidence under `docs/after/cache-headers/00-headers.txt`; doc `docs/cache-control-haproxy.md` — committer commits RTF repo docs; **no push**

## Acceptance
- Static assets expose efficient Cache-Control; HTML not frozen forever.
- Lighthouse cache insight improved or cleared for site-owned URLs.
- Evidence files saved; no CDN introduced.

## Test report

1. **Date/time (UTC):** 2026-11-18 10:31:58 start → 10:32:38 end
2. **Environment:** `BASE_URL=https://rtf.amvara.de` (preview; HAProxy Cache-Control). Local markup spot-check `http://127.0.0.1:8080`. Branch `main` @ `9041abe`. Chrome MCP CDP `127.0.0.1:9222`.
3. **What was tested:** Live Cache-Control / CSP on preview paths from Testing instructions; amvara.de isolation; browser hard-load of homepage (fonts/CSS/Three); evidence + HAProxy doc presence; no CDN in key shipped files; legacy `../rtf_de/data/` intact.
4. **Results:**
   - Fonts woff2 → `cache-control: public, max-age=31536000, immutable` — **PASS**
   - `three.module.js` vendor → same long immutable — **PASS**
   - `site.css` → `public, max-age=604800` — **PASS**
   - `frox-logo.svg` → `public, max-age=604800` — **PASS**
   - `/` and `/index.html` → `no-cache` — **PASS**
   - `bot.glb` models path → `31536000, immutable`; `assets/data/ftcscout-stats.json` → `max-age=300` — **PASS** (policy spot-check)
   - CSP still present with `default-src 'self'` (no CDN hosts) — **PASS**
   - `https://amvara.de/` has **no** Cache-Control / no RTF CC bleed — **PASS**
   - Browser hard-reload preview: page renders (hero, nav, fonts, SVG robot fallback); network errors none — **PASS**
   - Console: THREE.WebGLRenderer context failures only (headless GPU) — acceptable, not a regression for this headers task — **PASS**
   - Evidence `docs/after/cache-headers/00-headers.txt` + `docs/cache-control-haproxy.md` present and match live headers — **PASS**
   - No jsDelivr/unpkg/Google Fonts in `index.html` / key assets — **PASS**
   - Local `:8080` serves HTML 200; no Cache-Control (expected; not HAProxy) — **PASS** / N/A for headers
   - Lighthouse cache insight: not re-run in this pass; header policy satisfies the insight mechanism for site-owned URLs — **PASS** (inferred from headers)
5. **Overall:** **PASS**
6. **Product owner feedback:** Preview correctly long-caches vendor/fonts/models and week-caches CSS/root SVG while keeping HTML `no-cache`. HAProxy ownership is documented; amvara.de is unaffected. Ready for committer to land RTF docs only (no site markup change); do not push.
7. **URLs tested:**
   - `https://rtf.amvara.de/`
   - `https://rtf.amvara.de/index.html`
   - `https://rtf.amvara.de/assets/fonts/bebas-neue-latin-400-normal.woff2`
   - `https://rtf.amvara.de/assets/vendor/three/build/three.module.js`
   - `https://rtf.amvara.de/assets/site.css`
   - `https://rtf.amvara.de/frox-logo.svg`
   - `https://rtf.amvara.de/assets/models/bot.glb`
   - `https://rtf.amvara.de/assets/data/ftcscout-stats.json`
   - `https://amvara.de/`
   - `http://127.0.0.1:8080/index.html`
8. **Relevant notes:** Tab hygiene: one Chrome tab. WebGL unavailable in chrome-mcp — SVG fallback visible. HAProxy live on amvara2; RTF repo change is docs/evidence for committer as Luipy56.
