# FEAT: Baseline CSP for rtf.de / rtf.amvara.de (HAProxy)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Host:** amvara2 HAProxy (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)
- **Before evidence:** `docs/before/*` plus `curl -sI https://rtf.amvara.de/` saved under `docs/before/00-headers.txt`

## Goal
Add a strict Content-Security-Policy response header for hosts `rtf.de`, `www.rtf.de`, and `rtf.amvara.de` after fonts/three/ftcscout FEATs land (or coordinated). Default: `default-src 'self'`; allow only same-origin scripts/styles/fonts/img/connect. No CDN hosts in CSP.

## Hard constraints
1. Backup HAProxy cfg before edit (`*.bak-TIMESTAMP`).
2. `haproxy -c` validate; reload with `HUP` (or project reload procedure).
3. Do **not** break other backends.
4. After: save `docs/after/csp/headers.txt` (`curl -sI https://rtf.amvara.de/`).
5. Commit HAProxy cfg change in the **haproxy project** if that tree is git; for this RTF repo, document the cfg snippet under `docs/csp-haproxy.md` and commit that doc here. Prefer minimal live cfg change with operator awareness.
6. **Do not push** remotes from RTF committer.

## Testing instructions
1. `curl -sI https://rtf.amvara.de/` shows CSP header.
2. Page loads; console has no CSP violations for self-hosted assets.
3. No CDN hosts appear in CSP allowlists.
