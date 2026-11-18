---
## Closing summary (TOP)

- **What happened:** Baseline Content-Security-Policy was added on HAProxy backend `rtf_de` for rtf.de / www.rtf.de / rtf.amvara.de.
- **What was done:** CSP set same-origin only (no CDN hosts) with needed `'unsafe-inline'` / `blob:` / `'wasm-unsafe-eval'`; documented in `docs/csp-haproxy.md` with after-headers evidence; HAProxy cfg committed in the haproxy project (not pushed).
- **What was tested:** Preview CSP header, non-RTF host isolation, and Chrome load of `https://rtf.amvara.de/` — overall **PASS** (no CSP violations; apex DNS N/A from runner).
- **Why closed:** All test criteria passed.
- **Closed at (UTC):** 2026-11-18 00:09
---

# FEAT: Baseline CSP for rtf.de / rtf.amvara.de (HAProxy)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Host:** amvara2 HAProxy (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)
- **Before evidence:** `docs/before/*` plus `curl -sI https://rtf.amvara.de/` saved under `docs/before/00-headers.txt`
- **Agent runtime (sec):** 359

## Goal
Add a strict Content-Security-Policy response header for hosts `rtf.de`, `www.rtf.de`, and `rtf.amvara.de` after fonts/three/ftcscout FEATs land (or coordinated). Default: `default-src 'self'`; allow only same-origin scripts/styles/fonts/img/connect. No CDN hosts in CSP.

## Hard constraints
1. Backup HAProxy cfg before edit (`*.bak-TIMESTAMP`).
2. `haproxy -c` validate; reload with `HUP` (or project reload procedure).
3. Do **not** break other backends.
4. After: save `docs/after/csp/headers.txt` (`curl -sI https://rtf.amvara.de/`).
5. Commit HAProxy cfg change in the **haproxy project** if that tree is git; for this RTF repo, document the cfg snippet under `docs/csp-haproxy.md` and commit that doc here. Prefer minimal live cfg change with operator awareness.
6. **Do not push** remotes from RTF committer.

## Implementation notes
- Backup: `conf/amvara2.cfg.bak-20261117T232931Z`
- CSP set on **backend `rtf_de` only** (ACL already covers apex / www / preview).
- Validated with `docker exec haproxy haproxy -c …`; reloaded via `docker kill -s HUP haproxy`.
- Spot-check: `https://amvara.de/` has **no** CSP header (other backends untouched).
- Doc: `docs/csp-haproxy.md`; after headers: `docs/after/csp/headers.txt`.
- Chrome MCP load of `https://rtf.amvara.de/`: page renders (hero, fonts, stats); console has WebGL-context noise in this environment but **no CSP violation** messages; no network errors.
- `'unsafe-inline'` / `blob:` / `'wasm-unsafe-eval'` retained so inline theme/i18n scripts and Three.js Draco/meshopt workers keep working; no CDN hosts allowlisted.
- HAProxy git (branch `amvara2.cfg-update`): CSP-only commit `079008c` as Luipy56. Pre-existing local ACL/backend WIP (econsultants, etc.) left uncommitted in the working tree. Not pushed.

## Testing instructions
1. `curl -sI https://rtf.amvara.de/` shows a `content-security-policy` header with `default-src 'self'` and **no** CDN hostnames (`jsdelivr`, `fonts.googleapis.com`, `fonts.gstatic.com`).
2. Optionally serve the static tree locally for markup checks: from repo root, `python3 -m http.server 8080`, open `http://127.0.0.1:8080/index.html` (local server will **not** send the HAProxy CSP; use preview/prod for header checks).
3. Open `https://rtf.amvara.de/` (and ideally `https://rtf.de/`): page loads; DevTools console has no CSP violations for self-hosted fonts, Three.js modules, or `assets/data/ftcscout-stats.json`.
4. Confirm a non-RTF host (e.g. `curl -sI https://amvara.de/`) does **not** gain this CSP header.

## Test report

1. **Date/time (UTC):** 2026-11-18 00:07:53 start → 00:08:43 end
2. **Environment:** `BASE_URL=https://rtf.amvara.de` (live HAProxy preview); local `http://127.0.0.1:8080` for markup only; branch `main` @ `2d1aff4` (integration branch; no `development` branch). Chrome MCP CDP `127.0.0.1:9222`.
3. **What was tested:** Live CSP response header on RTF preview; absence of CDN hosts in CSP; non-RTF host isolation (`amvara.de`); browser load of homepage for CSP violations / network failures; local static `index.html` serve; docs/HAProxy evidence spot-check.
4. **Results:**
   - Criterion 1 (`curl -sI https://rtf.amvara.de/` has CSP with `default-src 'self'`, no CDN hostnames): **PASS** — header present; no `jsdelivr` / `fonts.googleapis.com` / `fonts.gstatic.com` in policy.
   - Criterion 2 (local static serve markup): **PASS** — `http://127.0.0.1:8080/index.html` returns 200 HTML (local server correctly has no CSP).
   - Criterion 3 (browser open preview; no CSP violations for fonts / Three.js / ftcscout JSON): **PASS** — page renders (hero, EN/DE, match stats). Console: WebGL-context failures only (headless GPU env); **no** CSP violation messages. Network errors: none. `assets/data/ftcscout-stats.json` and `assets/site.css` / `assets/index.js` return 200 with same CSP. Optional `https://rtf.de/` / `www.rtf.de`: **N/A from this host** — DNS does not resolve (`Could not resolve host: rtf.de`); treated as optional per “ideally”.
   - Criterion 4 (non-RTF host no CSP): **PASS** — `curl -sI https://amvara.de/` has no `content-security-policy` header.
5. **Overall:** **PASS**
6. **Product owner feedback:** Baseline CSP is live on the RTF HAProxy backend and matches the documented same-origin policy without CDN allowlists. Preview site loads cleanly under that policy; only environment WebGL noise appears in console. Production apex `rtf.de` could not be DNS-checked from this runner — confirm CSP there after DNS/cutover if not already covered by the same ACL.
7. **URLs tested:**
   - `https://rtf.amvara.de/`
   - `https://rtf.amvara.de/assets/site.css`
   - `https://rtf.amvara.de/assets/index.js`
   - `https://rtf.amvara.de/assets/data/ftcscout-stats.json`
   - `https://amvara.de/`
   - `http://127.0.0.1:8080/index.html`
   - Attempted: `https://rtf.de/`, `https://www.rtf.de/` (DNS fail)
8. **Relevant notes:** HAProxy backup `amvara2.cfg.bak-20261117T232931Z` present; live `backend rtf_de` CSP matches `docs/csp-haproxy.md` / `docs/after/csp/headers.txt`. Chrome tab hygiene: single tab kept.

