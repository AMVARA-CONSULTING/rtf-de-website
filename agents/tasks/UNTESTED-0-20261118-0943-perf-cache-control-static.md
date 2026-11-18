# FEAT: Cache-Control for static assets (same-origin)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Priority:** P2 (Performance insight ~408 KiB; Ralf-aligned self-host efficiency)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/03-external-urls.txt`, `docs/before/00-headers.txt` (refresh headers dump if useful)
- **Lighthouse ref:** `cache-insight` / efficient cache lifetimes — vendor JS, fonts, CSS, SVG have no/weak Cache-Control
- **Host:** amvara2 HAProxy (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)
- **Agent runtime (sec):** 301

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
