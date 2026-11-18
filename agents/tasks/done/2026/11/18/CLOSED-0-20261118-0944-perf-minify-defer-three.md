---
## Closing summary (TOP)

- **What happened:** Optional perf task to cut self-hosted Three.js transfer and defer hero 3D boot without CDN relapse.
- **What was done:** Shipped pinned `three@0.160.0` min build via importmap (~1.27 MB → ~0.67 MB), deferred `robot3d` with rAF/idle/IntersectionObserver, kept DRACO/meshopt/GLTF, promoted allowlisted paths to preview www.
- **What was tested:** Tester PASS on min same-origin load (~671 KB, startTime >100 ms), no jsDelivr/unpkg, SVG fallback when WebGL missing, after-shot parity, www promote, commit `2063955` as Luipy56.
- **Why closed:** All acceptance criteria passed; no product rework.
- **Closed at (UTC):** 2026-11-18 10:44
---

# FEAT: Minify / defer self-hosted Three.js (optional perf)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P3 (optional Performance insight; after CLS + cache)
- **Depends on:** prefer after CLS hero + cache-control tasks, or parallel if careful
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **After evidence:** `docs/after/three-perf/01-hero-en.png`, `docs/after/three-perf/02-page-en.png`
- **Lighthouse ref:** unused/unminified JS on `assets/vendor/three/build/three.module.js`
- **Agent runtime (sec):** 486

## Goal
Reduce main-thread / transfer cost of the self-hosted Three stack without going back to a CDN:
- Prefer shipping a **minified** pinned `three@0.160.0` build (and minify addons used), and/or
- **Defer** `robot3d` dynamic import until after first paint / `requestIdleCallback` (SVG fallback stays visible).

## Hard constraints
1. Confirm `docs/before/` exists before edits.
2. **Ralf:** stay on same-origin vendor under `assets/vendor/three/`. **Never** reintroduce jsDelivr/unpkg.
3. Keep GLTF + meshopt working for `bot.glb`. Do **not** remove DRACOLoader in this task unless a separate product decision says so (DRACO is local on purpose; see #8471 note).
4. 3D hero must still appear (or graceful SVG fallback). Visual parity with before shots.
5. English first; no German in this task.
6. After shots `docs/after/three-perf/`; commit locally; **do not push**; promote allowlisted paths to `../rtf_de/www/`.

## Implementation notes
- Confirmed `docs/before/` present before edits.
- Added official r160 `assets/vendor/three/build/three.module.min.js` (670 681 bytes vs unminified 1 272 972; ~47% smaller). Pin remains **0.160.0**. Unminified kept as reference; importmap targets `.min.js`.
- Addons left as shipped JSM (no official min builds; no new minify toolchain installed). DRACOLoader + meshopt paths unchanged.
- `assets/robot3d.js`: boot gated with double `requestAnimationFrame` → `requestIdleCallback` (timeout 1800 ms) → `IntersectionObserver` (`rootMargin: 120px`) before dynamic `import("three")` / addons. SVG fallback stays until live.
- CDP Resource Timing on `:8080`: `three.module.min.js` `startTime` ≈ 248 ms, `encodedBodySize` 670681; importmap has no CDN hosts. Network: no module 404s. WebGL unavailable in this Chrome → SVG fallback (same as prior Three tasks).
- Promoted allowlisted `index.html`, `assets/robot3d.js`, `assets/vendor/three/VERSION.txt`, `assets/vendor/three/build/three.module.min.js` → `../rtf_de/www/` (rsync; no deletes of `../rtf_de/data/`).
- Issue id `0`; no `gitlab-issue.sh` in this repo — skipped GH/GL label scripts.
- **Commit:** left for committer role (do not push).

## Coder result
- Transfer of core Three module reduced ~1.27 MB → ~0.66 MB, still same-origin under `assets/vendor/three/`.
- Three stack load deferred past first paint / idle; hero stage intact with SVG fallback when WebGL missing.
- Grep: no `jsdelivr` / `unpkg` / Google Fonts in `index.html` + `robot3d.js`.
- After shots under `docs/after/three-perf/`.

## Testing instructions
1. Serve locally from repo root: `python3 -m http.server 8080 --bind 127.0.0.1` (or hard-reload https://rtf.amvara.de/).
2. Open `http://127.0.0.1:8080/index.html`.
3. Network: `three.module.min.js` from same origin (~671 KB); **no** jsDelivr/unpkg. Load should start after first paint (Resource Timing `startTime` typically >100 ms).
4. `#robot3d`: WebGL → canvas + `bot.glb` / labels; else SVG fallback. Console free of module 404s (WebGL context errors OK if GPU unavailable).
5. Compare layout to `docs/before/` vs `docs/after/three-perf/` (hero + page).
6. Confirm `../rtf_de/www/index.html` importmap points at `three.module.min.js` and www has the min file + updated `robot3d.js`.
7. Grep shipped HTML/JS: no new CDN hosts.
8. `git status`: intentional vendor min + importmap + deferral + after shots + this task; committer commits as Luipy56; **do not push**.

## Acceptance
- Measurable win on site-owned Three JS weight and/or deferral, still self-hosted.
- No jsDelivr regression; preview promoted; local commit.

## Test report

1. **Date/time (UTC):** start 2026-11-18 10:40:35 UTC; end 2026-11-18 10:43:05 UTC
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (python SimpleHTTP); also verified preview container `http://127.0.0.1:9086` (`rtf_de`) and `https://rtf.amvara.de`. Branch `main` @ `52f371c` (product change already in `2063955`). Note: `127.0.0.1:9089` is unrelated (`econsultants`), not RTF.
3. **What was tested:** Minified same-origin `three.module.min.js` importmap target; deferred `robot3d` boot; no CDN regression; `#robot3d` graceful SVG fallback without WebGL; layout vs `docs/before/` / `docs/after/three-perf/`; promote to `../rtf_de/www/`; git commit presence.
4. **Results:**
   - **Same-origin min Three (~671 KB):** **PASS** — Resource Timing (cache disabled): `http://127.0.0.1:8080/assets/vendor/three/build/three.module.min.js` `encodedBodySize=670681`, `transferSize=670981`; importmap `"three": "./assets/vendor/three/build/three.module.min.js"`. Unminified reference remains 1 272 972 bytes (~47% smaller shipped core).
   - **Deferral past early paint:** **PASS** — cold reload `startTime≈229.6 ms` (criterion typically >100 ms); FCP ≈244 ms; double-rAF + `requestIdleCallback(timeout 1800)` + `IntersectionObserver` present in `assets/robot3d.js`. Addon imports (GLTF/DRACO/meshopt) start with Three (~230 ms).
   - **No jsDelivr/unpkg/Google Fonts:** **PASS** — grep on shipped HTML/JS clean; Resource Timing `cdnHits=[]`; network errors none.
   - **`#robot3d` WebGL or SVG fallback:** **PASS** — no WebGL in agent Chrome (expected `THREE.WebGLRenderer` context errors only); settled stage shows `.stage-fallback` SVG (`display:flex`); no module 404s; `bot.glb` / GLTFLoader / DRACOLoader / meshopt all HTTP 200.
   - **Layout parity before/after shots:** **PASS** — live settled hero matches `docs/after/three-perf/01-hero-en.png` (SVG robot stage); page structure matches `02-page-en.png`. Before shot shows loading spinner (pre-fallback); after shows fallback — expected for this GPU-less env.
   - **www promote:** **PASS** — `../rtf_de/www/index.html` importmap → `three.module.min.js`; www min file 670681 bytes; `robot3d.js` and min.js identical to repo (`diff -q`). Preview `9086` + `https://rtf.amvara.de` serve the min build (200).
   - **Local commit / no push required of tester:** **PASS** — already committed as Luipy56 in `2063955 Ship Lighthouse a11y/CLS fixes and deferred min Three.js.`; product tree clean for these paths.
5. **Overall:** **PASS**
6. **Product owner feedback:** Self-hosted Three weight drop is real and measurable, and load is deferred without a CDN relapse. Hero remains usable via SVG when WebGL is unavailable, so preview parity holds for this environment. Ready for closing archive; no product rework needed from this test.
7. **URLs tested:**
   - http://127.0.0.1:8080/index.html
   - http://127.0.0.1:8080/assets/vendor/three/build/three.module.min.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/loaders/GLTFLoader.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/loaders/DRACOLoader.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/libs/meshopt_decoder.module.js
   - http://127.0.0.1:8080/assets/models/bot.glb
   - http://127.0.0.1:9086/index.html (importmap check)
   - http://127.0.0.1:9086/assets/vendor/three/build/three.module.min.js
   - https://rtf.amvara.de/index.html (importmap check)
   - https://rtf.amvara.de/assets/vendor/three/build/three.module.min.js
8. **Relevant notes:** Console only WebGL context failures (allowed). No network failures / module 404s. Chrome MCP single-tab hygiene applied. `gitlab-issue.sh` N/A (issue id 0). Do not push from tester role.
