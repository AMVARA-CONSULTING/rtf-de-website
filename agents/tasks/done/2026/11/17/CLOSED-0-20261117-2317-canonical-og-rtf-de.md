---
## Closing summary (TOP)

- **What happened:** Canonical and Open Graph metadata on index/seasons were pointed at https://rtf.de and github.io was removed from those tags.
- **What was done:** Updated `canonical` / `og:*` URLs in `index.html` and `seasons.html`, saved after evidence under `docs/after/canonical/`, and synced those HTML files to preview www.
- **What was tested:** Local + preview greps and head checks all PASS; layout smoke unchanged; `og-image.svg` asset still 404 (noted, out of scope).
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-17 23:53
---

# FEAT: Canonical and Open Graph for https://rtf.de

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **Agent runtime (sec):** 216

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

## Test report

1. **Date/time (UTC):** 2026-11-17 23:51:36 start → 23:52:30 end
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (existing `python3 -m http.server`); preview `https://rtf.amvara.de/`; branch `main` @ `2f07f73`
3. **What was tested:** Canonical / Open Graph metadata on `index.html` and `seasons.html` (local + preview www sync); removal of `github.io` from those files; head match vs `docs/after/canonical/source-head.txt`; page load/layout smoke via Chrome MCP.
4. **Results:**
   - Local pages open (`index.html`, `seasons.html`) → **PASS** (HTTP 200)
   - `grep -ni "github.io" index.html seasons.html` → empty → **PASS**
   - `grep -niE 'canonical|og:'` → all href/content URLs under `https://rtf.de` (`canonical`/`og:url`/`og:image` as specified; seasons `#seasons`) → **PASS**
   - Preview `curl -sL https://rtf.amvara.de/` head tags match local / `source-head.txt` → **PASS**
   - `../rtf_de/www/` index + seasons synced with same rtf.de tags → **PASS**
   - Layout smoke (Chrome screenshot of index): hero/nav/stats present; no CDN change in scope → **PASS**
5. **Overall:** **PASS**
6. **Product owner feedback:** Metadata now correctly points at https://rtf.de for canonical and social tags, and github.io is gone from those pages. Preview www already carries the same head. Note for a follow-up: `og-image.svg` itself 404s on local and preview — meta URL is correct, asset file still missing.
7. **URLs tested:**
   - http://127.0.0.1:8080/index.html
   - http://127.0.0.1:8080/seasons.html
   - http://127.0.0.1:8080/og-image.svg (404 — note only)
   - https://rtf.amvara.de/
   - https://rtf.amvara.de/seasons.html (curl head)
   - https://rtf.amvara.de/og-image.svg (404 — note only)
8. **Relevant notes:** Console shows THREE.WebGLRenderer context failures in headless Chrome (environment), not related to this metadata task. No network errors on page assets. Commit still deferred to 040-committer; do not push.
