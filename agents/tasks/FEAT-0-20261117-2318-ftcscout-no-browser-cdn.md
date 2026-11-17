# FEAT: Remove browser calls to api.ftcscout.org

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`

## Goal
Stop the **browser** from calling `https://api.ftcscout.org/graphql` directly (Ralf: no external runtime deps in the page). Prefer a **self-hosted JSON snapshot** under `assets/data/` that `assets/index.js` reads same-origin. Optional later: server-side refresh job (out of scope unless trivial).

## Hard constraints
1. Confirm `docs/before/` exists before edits.
2. Capture after screenshots `docs/after/ftcscout/` (stats section still populated or shows explicit empty state).
3. `grep -Rni "api.ftcscout.org" assets/index.js index.html` → empty after change.
4. Keep outbound **links** to ftcscout.org team pages if useful (navigation only).
5. Commit locally; **do not push**.
6. Sync allowlisted files to `../rtf_de/www/`.

## Testing instructions
1. DevTools Network on https://rtf.amvara.de/ — zero requests to `api.ftcscout.org`.
2. Stats section still usable (snapshot or clear empty copy in English).
3. Before/after shots present.
