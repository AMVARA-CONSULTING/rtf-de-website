# FEAT: Trim preview DocumentRoot (security M1)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P1 (security audit M1 — Low, go-live gate)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/` (existing); optional `curl -sI` dump of clutter paths
- **Audit ref:** `rtf-security-audit-20261118.md` / #8471 note *Lighthouse 100 + security audit*

## Goal
Stop serving non-product files from the live preview DocumentRoot (`../rtf_de/www/`). After this task, only the public site surface should return HTTP 200 (HTML, assets, needed SVGs). Docs, bak files, Onshape tooling, and server helpers must not be world-readable on https://rtf.amvara.de/.

## Hard constraints
1. **Ralf:** no CDN; do not reintroduce Google Fonts / jsDelivr. Do not weaken CSP.
2. **Never delete** `../rtf_de/data/` or any mailbox/user data.
3. Prefer: stop promoting clutter into `www/`, and **remove or deny** these from `www/` if present:
   - `font_palette.md`, `resources/`, `onshape/`, `server.mjs`, `tools/`
   - `index.html.bak-before-de-i18n` (and any `*.bak*`)
4. Keep product files: `index.html`, `seasons.html` (if used), `assets/**`, brand SVGs (`frox-logo.svg`, `frox_head.svg`, etc.).
5. Repo may still contain `onshape/`, `font_palette.md` for developers — they must not be rsynced to preview www.
6. English notes only. Commit locally; **do not push**.
7. After evidence: `docs/after/sec-www-hygiene/00-paths.txt` with `curl -s -o /dev/null -w "%{http_code} %{url_effective}\n"` for former clutter paths (expect 404) and for `/` + a font/asset (expect 200).

## Implementation notes (suggested)
- Update promote/rsync allowlist used by agents (document in task if only manual rsync).
- Delete clutter from `../rtf_de/www/` (not from git history of intentional repo docs unless copies).
- Optional Apache deny rules as belt-and-suspenders — not required if files are gone.
- Verify site still loads; 3D/stats unchanged.

## Testing instructions
1. `curl` clutter paths → **404** (or 403).
2. `https://rtf.amvara.de/` → **200**; fonts/JS from `/assets/` → **200**.
3. Grep live HTML: no `fonts.googleapis` / `jsdelivr`.
4. Hard-reload preview; hero + stats OK.
5. Committer commits; no push.

## Acceptance
- Preview DocumentRoot no longer serves audit M1 clutter paths.
- Evidence file saved; local commit; CSP/CDN posture unchanged.
