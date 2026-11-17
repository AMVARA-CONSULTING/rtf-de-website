# FEAT: Baseline CSP for rtf.de / rtf.amvara.de (HAProxy)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Host:** amvara2 HAProxy (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)
- **Before evidence:** `docs/before/*` plus `curl -sI https://rtf.amvara.de/` saved under `docs/before/00-headers.txt`
- **Agent runtime (sec):** 238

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
