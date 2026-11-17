# FEAT: Canonical and Open Graph for https://rtf.de

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`

## Goal
Point `rel=canonical` and `og:*` / social image URLs to **https://rtf.de** (and paths under it). Remove `robotictechfrox.github.io` from metadata.

## Hard constraints
1. Confirm before shots in `docs/before/` before edits.
2. After: save `docs/after/canonical/source-head.txt` (grep of head tags) + optional screenshot.
3. No CDN changes in this task (fonts/three are other FEATs).
4. Commit locally; **do not push**.
5. Sync HTML to `../rtf_de/www/` when verifying preview (preview host is still rtf.amvara.de; metadata values must already say rtf.de).

## Testing instructions
1. `grep -ni "github.io" index.html seasons.html` → no canonical/og hits (links to GitHub org OK if any).
2. Head tags reference `https://rtf.de`.
3. Commit created locally.
