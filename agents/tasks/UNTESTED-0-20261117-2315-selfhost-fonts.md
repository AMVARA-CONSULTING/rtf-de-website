# FEAT: Self-host fonts (remove Google Fonts)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/fonts/01-hero-en.png`, `docs/after/fonts/02-page-en.png`
- **Agent runtime (sec):** 152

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
