---
## Closing summary (TOP)

- **What happened:** Google Fonts runtime loads were removed and Bebas Neue + DM Sans were self-hosted under `assets/fonts/`.
- **What was done:** Wired OFL woff2 + `@font-face` in `assets/site.css`, dropped Google preconnect/stylesheet from `index.html`, promoted allowlisted paths to preview www, and verified same-origin font loads.
- **What was tested:** Local + preview checks — grep clean of Google Font URLs, `document.fonts.check` true, network only `/assets/fonts/*.woff2`, typography/layout match before/after (desktop + ~375px); overall **PASS**.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-17 23:34
---

# FEAT: Self-host fonts (remove Google Fonts)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/fonts/01-hero-en.png`, `docs/after/fonts/02-page-en.png`
- **Agent runtime (sec):** 337

## Goal
Remove all Google Fonts runtime loads. Self-host Bebas Neue + DM Sans (weights used: 400/500/700) under `assets/fonts/` and wire `@font-face` in CSS.

## Hard constraints
1. **Before any file edit:** confirm before screenshots exist under `docs/before/` (already captured by operator/Maestro). If missing, stop.
2. After visual change: save **after** screenshots under `docs/after/fonts/` (hero + page).
3. English first for any new copy. No German in this task.
4. No CDN URLs left for fonts (`fonts.googleapis.com`, `fonts.gstatic.com`).
5. Commit locally when done (committer). **Do not push** to any remote.
6. Promote to preview `../rtf_de/www/` only the allowlisted paths you change (rsync files, never delete `../rtf_de/data/`).

## Implementation notes
- Removed `preconnect` + Google stylesheet from `index.html`.
- Added OFL woff2 under `assets/fonts/` (Bebas Neue 400; DM Sans 400/500/700; latin + latin-ext) plus `OFL-BebasNeue.txt` / `OFL-DMSans.txt`.
- Wired `@font-face` at top of `assets/site.css`; kept Bebas Neue display / DM Sans body; dropped unused Inter fallback.
- Promoted `index.html`, `assets/site.css`, `assets/fonts/` → `../rtf_de/www/` (rsync, no deletes).

## Coder result
- Grep clean for `fonts.googleapis` / `fonts.gstatic` in `index.html` + `assets/`.
- Preview check: `document.fonts.check` true for Bebas Neue + DM Sans; Network loads only `assets/fonts/*.woff2`; zero Google Fonts requests.
- After shots saved under `docs/after/fonts/`.

## Testing instructions
1. Serve locally from repo root: `python3 -m http.server 8080 --bind 127.0.0.1`
2. Open `http://127.0.0.1:8080/index.html` (and/or hard-reload https://rtf.amvara.de/).
3. `grep -Rni "fonts.googleapis\|fonts.gstatic" index.html assets/` → empty.
4. DevTools Network: fonts load from `/assets/fonts/*.woff2` only; no `fonts.googleapis.com` / `fonts.gstatic.com`.
5. Confirm Bebas Neue on hero/display headings and DM Sans on body; layout matches `docs/before/` vs `docs/after/fonts/` (hero + page).
6. Console free of font 404s; no layout break on mobile width (~375px).
7. `git status` shows intentional font/CSS/HTML diffs + after shots only (committer commits; do not push).

## Test report
1. **Date/time (UTC):** 2026-11-17 23:32:32 – 23:34:04 UTC
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (python `http.server`); branch `main` @ `6354832`; Chrome MCP CDP `127.0.0.1:9222`. Preview font URL also 200 on https://rtf.amvara.de.
3. **What was tested:** Self-hosted Bebas Neue + DM Sans (no Google Fonts); `@font-face` wiring; network/font loads; hero/body typography; before/after screenshots; mobile ~375px; console/network errors.
4. **Results:**
   - Local serve `index.html` → **PASS** (HTTP 200)
   - Grep `fonts.googleapis` / `fonts.gstatic` in `index.html` + `assets/` → **PASS** (empty)
   - Font files `assets/fonts/*.woff2` HTTP 200 (8 files) → **PASS**
   - Runtime: `document.fonts.check` Bebas 400 + DM Sans 400/500/700 all `true`; resource entries only `/assets/fonts/*.woff2` status 200; `google` requests `[]` → **PASS**
   - Computed styles: `h1`/`.brand` = Bebas Neue; `body`/`.hero-sub` = DM Sans → **PASS**
   - Layout vs `docs/before/` and `docs/after/fonts/` (hero + page) → **PASS** (typography/layout intact; after shots present)
   - Console: no font 404s; no network errors → **PASS** (unrelated headless WebGL/Three.js context errors only)
   - Mobile width 375×812; no horizontal overflow (`htmlOverflow: false`) → **PASS**
   - Git: `assets/fonts/` + `@font-face` already on `main`; after shots under `docs/after/fonts/` present; no pending font-only regressions → **PASS** (sibling WIP unrelated to this task)
5. **Overall:** **PASS**
6. **Product owner feedback:** Google Fonts are gone; Bebas Neue and DM Sans load from same-origin woff2 and look correct on desktop and phone width. Safe to close this self-host fonts item.
7. **URLs tested:**
   - http://127.0.0.1:8080/index.html
   - http://127.0.0.1:8080/assets/fonts/bebas-neue-latin-400-normal.woff2 (and 7 sibling woff2)
   - https://rtf.amvara.de/assets/fonts/bebas-neue-latin-400-normal.woff2
8. **Relevant notes:** Headless Chrome reports WebGL failures for the 3D hero (environment limitation, not a font defect). Preview host also serves the self-hosted font file (200).
