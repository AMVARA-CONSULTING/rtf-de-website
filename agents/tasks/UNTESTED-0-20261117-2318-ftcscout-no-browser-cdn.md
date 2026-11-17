# FEAT: Remove browser calls to api.ftcscout.org

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/ftcscout/01-hero-en.png`, `docs/after/ftcscout/02-page-en.png`
- **Agent runtime (sec):** 191

## Goal
Stop the **browser** from calling `https://api.ftcscout.org/graphql` directly (Ralf: no external runtime deps in the page). Prefer a **self-hosted JSON snapshot** under `assets/data/` that `assets/index.js` reads same-origin. Optional later: server-side refresh job (out of scope unless trivial).

## Hard constraints
1. Confirm `docs/before/` exists before edits.
2. Capture after screenshots `docs/after/ftcscout/` (stats section still populated or shows explicit empty state).
3. `grep -Rni "api.ftcscout.org" assets/index.js index.html` → empty after change.
4. Keep outbound **links** to ftcscout.org team pages if useful (navigation only).
5. Commit locally; **do not push**.
6. Sync allowlisted files to `../rtf_de/www/`.

## Implementation notes
- Added same-origin snapshot `assets/data/ftcscout-stats.json` (fetched offline from FTCScout GraphQL once; `fetchedAt` stamped in file).
- Retargeted `assets/index.js` to `fetch("assets/data/ftcscout-stats.json")`; removed GraphQL POST/`QUERY`/`API`.
- Kept navigation links to `ftcscout.org/teams/...`.
- Updated footer EN/DE copy: snapshot-based (not “live”).
- Promoted `index.html`, `assets/index.js`, `assets/data/` → `../rtf_de/www/` (rsync, no deletes).
- Preview hard-reload: Network only `…/assets/data/ftcscout-stats.json`; `anyApi=false`. Hero shows `#276` / `75.5%`.

## Coder result
- `grep -Rni "api.ftcscout.org" assets/index.js index.html` → empty.
- Stats section populated from snapshot (2026 empty state note remains when no quickStats).
- After shots under `docs/after/ftcscout/`.

## Testing instructions
1. Serve locally from repo root: `python3 -m http.server 8080 --bind 127.0.0.1`
2. Open `http://127.0.0.1:8080/index.html` (and/or hard-reload https://rtf.amvara.de/).
3. `grep -Rni "api.ftcscout.org" assets/index.js index.html` → empty.
4. DevTools Network: stats load from `/assets/data/ftcscout-stats.json` only; **zero** requests to `api.ftcscout.org`.
5. Confirm hero/stats: best OPR rank and win rate populated (or explicit empty/unavailable copy if snapshot missing).
6. Outbound FTCScout **links** still work; no console errors from missing snapshot path.
7. Compare `docs/before/` vs `docs/after/ftcscout/` (hero + stats).
8. `git status` / log: local commit present; **do not push**.
