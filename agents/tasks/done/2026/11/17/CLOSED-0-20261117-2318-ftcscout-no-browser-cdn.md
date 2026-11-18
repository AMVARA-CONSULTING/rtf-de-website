---
## Closing summary (TOP)

- **What happened:** Browser calls to `api.ftcscout.org` GraphQL were removed from the homepage stats path.
- **What was done:** Stats now load from same-origin `assets/data/ftcscout-stats.json` via `assets/index.js`; FTCScout team page links kept; preview www synced; local commit only.
- **What was tested:** Tester PASS — zero API requests, snapshot HTTP 200, hero/stats populated (`#276` / `75.5%`), outbound links OK, before/after evidence present.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-18 00:01
---

# FEAT: Remove browser calls to api.ftcscout.org

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/ftcscout/01-hero-en.png`, `docs/after/ftcscout/02-page-en.png`
- **Agent runtime (sec):** 345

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

## Test report

1. **Date/time (UTC):** 2026-11-18 00:00–00:01 UTC (started ~2026-11-17 23:59 UTC)
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (python3 http.server already on 8080); also `https://rtf.amvara.de/`; branch `main` @ `ae0ce9c` (feature commit `0300758`); Chrome MCP CDP `127.0.0.1:9222`
3. **What was tested:** Acceptance criteria from Testing instructions — no browser GraphQL to `api.ftcscout.org`, same-origin snapshot load, hero/stats population, outbound FTCScout links, before/after evidence, local commit without push.
4. **Results:**
   - **Local serve + open index:** **PASS** — `http://127.0.0.1:8080/index.html` loads; snapshot `HTTP 200`.
   - **grep `api.ftcscout.org` in `assets/index.js` + `index.html`:** **PASS** — empty (exit 1 / no matches). Note: provenance string remains only inside `assets/data/ftcscout-stats.json` `source` field (out of grep scope).
   - **Network — zero `api.ftcscout.org`:** **PASS** — CDP capture after cache-bypass reload: local only `http://127.0.0.1:8080/assets/data/ftcscout-stats.json`; preview only `https://rtf.amvara.de/assets/data/ftcscout-stats.json`; API list empty on both.
   - **Hero/stats populated:** **PASS** — hero shows best OPR `#276` (season 2025) and win rate `75.5%`; current 2026 rank `—` (empty state); season 2025 card shows OPR `134.72` / `#276 / 3.3%`; 2026 card explicit empty note.
   - **Outbound FTCScout links:** **PASS** — `https://ftcscout.org/teams/37548` and `…/20092?season=2025` both HTTP 200; nav links remain in markup.
   - **Console / missing snapshot:** **PASS** — no errors about missing snapshot path; no network failures. Unrelated WebGL context failures in this headless Chrome (3D robot) only.
   - **Before vs after evidence:** **PASS** — `docs/before/01-hero-en.png` shows dashed OPR/win-rate placeholders; `docs/after/ftcscout/01-hero-en.png` shows `#276` / `75.5%` and populated match-stats cards.
   - **Local commit, not pushed:** **PASS** — commit `0300758` (Luipy56) in history; `origin/main...HEAD` = `0 4` (4 local commits ahead, not pushed).
5. **Overall:** **PASS**
6. **Product owner feedback:** Browser no longer depends on the FTCScout GraphQL API at runtime; stats come from a same-origin snapshot and still show real ranks/win rate. Keep the offline refresh path for updating `assets/data/ftcscout-stats.json` when seasons change. WebGL noise in the MCP Chrome environment is unrelated to this FEAT.
7. **URLs tested:**
   - `http://127.0.0.1:8080/index.html`
   - `http://127.0.0.1:8080/assets/data/ftcscout-stats.json`
   - `https://rtf.amvara.de/`
   - `https://rtf.amvara.de/assets/data/ftcscout-stats.json`
   - `https://rtf.amvara.de/assets/index.js`
   - `https://ftcscout.org/teams/37548`
   - `https://ftcscout.org/teams/20092?season=2025`
8. **Relevant notes:** Preview `../rtf_de/www/` already has the snapshot and empty grep for `api.ftcscout.org` in shipped `index.js`/`index.html`. Tab hygiene: single Chrome page tab retained.
