# FEAT: Minify / defer self-hosted Three.js (optional perf)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Priority:** P3 (optional Performance insight; after CLS + cache)
- **Depends on:** prefer after CLS hero + cache-control tasks, or parallel if careful
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **After evidence:** `docs/after/three-perf/01-hero-en.png`, `docs/after/three-perf/02-page-en.png`
- **Lighthouse ref:** unused/unminified JS on `assets/vendor/three/build/three.module.js`
- **Agent runtime (sec):** 193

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
