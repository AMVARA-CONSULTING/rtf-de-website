---
## Closing summary (TOP)

- **What happened:** Security audit M1 go-live gate to stop serving non-product clutter from the preview DocumentRoot.
- **What was done:** Removed `font_palette.md`, `resources/`, `onshape/`, `server.mjs`, `tools/`, and bak files from `../rtf_de/www/`; documented promote allowlist; left product HTML/SVG/`assets/` and `../rtf_de/data/` intact.
- **What was tested:** Tester PASS — product paths 200, clutter paths 404, before/after evidence match, no CDN hosts, CSP present, homepage hard-reload OK.
- **Why closed:** All acceptance criteria passed; no product rework.
- **Closed at (UTC):** 2026-11-18 11:12
---

# FEAT: Trim preview DocumentRoot (security M1)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P1 (security audit M1 — Low, go-live gate)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/sec-www-hygiene/00-paths.txt`
- **After evidence:** `docs/after/sec-www-hygiene/00-paths.txt`
- **Audit ref:** `rtf-security-audit-20261118.md` / #8471 note *Lighthouse 100 + security audit*
- **Agent runtime (sec):** 231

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

## Implementation notes (done)
- Removed from `../rtf_de/www/` only: `font_palette.md`, `resources/`, `onshape/`, `server.mjs`, `tools/`, `index.html.bak-before-de-i18n`.
- Left product surface: `index.html`, `seasons.html`, `frox-logo.svg`, `frox_head.svg`, `assets/`.
- Confirmed `../rtf_de/data/` untouched.
- Documented allowlist: `docs/promote/preview-www-allowlist.md`; linked from `AGENTS.md` Live sync and `.cursor/skills/rtf-site/SKILL.md`.
- Repo still keeps `onshape/`, `tools/`, `font_palette.md`, `server.mjs` for developers (not promoted).
- CSP unchanged on preview responses; no CDN hosts in live HTML.

## Acceptance
- Preview DocumentRoot no longer serves audit M1 clutter paths.
- Evidence file saved; local commit; CSP/CDN posture unchanged.

## Testing instructions

1. Sync / serve context: preview is container `rtf_de` (`https://rtf.amvara.de` / `http://127.0.0.1:9086`). Optional local repo tree: from repo root `python3 -m http.server 8080` (repo may still expose clutter — that is OK; only `www/` must be clean).
2. Open / curl product URLs (expect **200**):
   - `https://rtf.amvara.de/`
   - `https://rtf.amvara.de/assets/site.css`
   - `https://rtf.amvara.de/assets/fonts/dm-sans-latin-400-normal.woff2`
   - `https://rtf.amvara.de/frox-logo.svg`
3. Curl former clutter (expect **404**):
   - `https://rtf.amvara.de/font_palette.md`
   - `https://rtf.amvara.de/server.mjs`
   - `https://rtf.amvara.de/onshape/proxy.mjs`
   - `https://rtf.amvara.de/tools/extract-labels.mjs`
   - `https://rtf.amvara.de/resources/font_palette.md`
   - `https://rtf.amvara.de/index.html.bak-before-de-i18n`
4. Compare dumps: `docs/before/sec-www-hygiene/00-paths.txt` vs `docs/after/sec-www-hygiene/00-paths.txt`.
5. `curl -s https://rtf.amvara.de/ | grep -E 'fonts\.googleapis|jsdelivr'` → empty.
6. `curl -sI https://rtf.amvara.de/` still includes Content-Security-Policy (same intent as before).
7. Hard-reload homepage: hero, stats, fonts, 3D stage still OK.
8. Confirm `../rtf_de/data/` still exists; allowlist doc at `docs/promote/preview-www-allowlist.md`.
9. Committer: commit repo docs + AGENTS.md allowlist pointer locally; **do not push**. www deletions are host-side (not in git).

## Test report

1. **Date/time (UTC):** 2026-11-18 11:11:13 start → 11:11:38 end
2. **Environment:** `BASE_URL=https://rtf.amvara.de` (also `http://127.0.0.1:9086`); branch `main` @ abbea0c; Chrome MCP CDP 9222
3. **What was tested:** Preview DocumentRoot hygiene (audit M1) — product paths 200, clutter paths 404, before/after evidence, no CDN hosts, CSP present, homepage hard-reload, `../rtf_de/data/` intact, promote allowlist present
4. **Results:**
   - Product URLs `/`, `/assets/site.css`, `/assets/fonts/dm-sans-latin-400-normal.woff2`, `/frox-logo.svg` → **PASS** (all HTTP 200); also `/seasons.html`, `/frox_head.svg`, `/assets/robot3d.js` → 200
   - Clutter URLs `font_palette.md`, `server.mjs`, `onshape/proxy.mjs`, `tools/extract-labels.mjs`, `resources/font_palette.md`, `index.html.bak-before-de-i18n` → **PASS** (all HTTP 404); www listing contains only product surface
   - before vs after dumps → **PASS** (before had 200 on clutter; after/live re-check 404); live codes match `docs/after/sec-www-hygiene/00-paths.txt`
   - CDN grep `fonts.googleapis|jsdelivr` on homepage HTML → **PASS** (empty)
   - CSP on `curl -sI /` → **PASS** (`Content-Security-Policy: default-src 'self'; … frame-ancestors 'none'; …`)
   - Homepage hard-reload (Chrome MCP) → **PASS** for hero, stats, fonts, stage area present; WebGL context fails in headless chrome-mcp (env), no network errors — not a hygiene regression
   - `../rtf_de/data/` exists; `docs/promote/preview-www-allowlist.md` + AGENTS.md / skill pointers → **PASS**
5. **Overall:** **PASS**
6. **Product owner feedback:** Preview no longer exposes audit M1 clutter; only the public HTML/SVG/assets surface remains world-readable. Allowlist docs lock the promote path so clutter does not return on the next rsync. Committer should land repo docs locally (no push) as noted in the task.
7. **URLs tested:**
   - https://rtf.amvara.de/
   - https://rtf.amvara.de/assets/site.css
   - https://rtf.amvara.de/assets/fonts/dm-sans-latin-400-normal.woff2
   - https://rtf.amvara.de/frox-logo.svg
   - https://rtf.amvara.de/frox_head.svg
   - https://rtf.amvara.de/seasons.html
   - https://rtf.amvara.de/assets/robot3d.js
   - https://rtf.amvara.de/font_palette.md
   - https://rtf.amvara.de/server.mjs
   - https://rtf.amvara.de/onshape/proxy.mjs
   - https://rtf.amvara.de/tools/extract-labels.mjs
   - https://rtf.amvara.de/resources/font_palette.md
   - https://rtf.amvara.de/index.html.bak-before-de-i18n
   - http://127.0.0.1:9086/
8. **Relevant notes:** No failed network requests on homepage. Console shows THREE.WebGLRenderer context creation failure under chrome-mcp headless — expected tooling limit; robot stage still renders a visible 2D illustration. Item 9 (git commit) is for the committer role, not tester.
