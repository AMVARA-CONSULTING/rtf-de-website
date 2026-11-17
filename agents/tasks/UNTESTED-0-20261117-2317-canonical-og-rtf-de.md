# FEAT: Canonical and Open Graph for https://rtf.de

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **Agent runtime (sec):** 75

## Goal
Point `rel=canonical` and `og:*` / social image URLs to **https://rtf.de** (and paths under it). Remove `robotictechfrox.github.io` from metadata.

## Hard constraints
1. Confirm before shots in `docs/before/` before edits.
2. After: save `docs/after/canonical/source-head.txt` (grep of head tags) + optional screenshot.
3. No CDN changes in this task (fonts/three are other FEATs).
4. Commit locally; **do not push**.
5. Sync HTML to `../rtf_de/www/` when verifying preview (preview host is still rtf.amvara.de; metadata values must already say rtf.de).

## Implementation notes
- `index.html`: `canonical` → `https://rtf.de/`; `og:url` → `https://rtf.de/`; `og:image` → `https://rtf.de/og-image.svg`.
- `seasons.html`: `canonical` → `https://rtf.de/#seasons`.
- After evidence: `docs/after/canonical/source-head.txt`, `docs/after/canonical/preview-note.txt`.
- Synced `index.html` + `seasons.html` to `../rtf_de/www/`. Preview curl confirms rtf.de metadata.
- Local commit deferred to **040-committer** (coder does not commit unless loop says otherwise).

## Testing instructions
1. From repo root: `python3 -m http.server 8080`
2. Open `http://127.0.0.1:8080/index.html` and `http://127.0.0.1:8080/seasons.html`.
3. `grep -ni "github.io" index.html seasons.html` → no hits.
4. `grep -niE 'canonical|og:' index.html seasons.html` → all URLs under `https://rtf.de`.
5. Preview: `curl -sL https://rtf.amvara.de/ | grep -niE 'canonical|og:'` → same rtf.de values (www synced).
6. View-source / DevTools Elements: head tags match `docs/after/canonical/source-head.txt`.
7. No layout/CDN change required for this task; page should look unchanged vs before shots.
8. After tester OK: committer creates local commit; **do not push**.
