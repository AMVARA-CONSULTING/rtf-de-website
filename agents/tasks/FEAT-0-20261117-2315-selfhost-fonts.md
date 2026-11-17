# FEAT: Self-host fonts (remove Google Fonts)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`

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
- Remove `preconnect` + Google stylesheet from `index.html`.
- Add local woff2 + `@font-face` (OFL-licensed files).
- Keep visual look close to current (Bebas Neue display, DM Sans body).

## Testing instructions
1. `grep -Rni "fonts.googleapis\|fonts.gstatic" index.html assets/` → empty.
2. Hard reload https://rtf.amvara.de/ — fonts render; Network has no Google Fonts.
3. Compare `docs/before/` vs `docs/after/fonts/` (layout intact).
4. `git status` shows intentional font/CSS/HTML diffs only (+ after shots).
