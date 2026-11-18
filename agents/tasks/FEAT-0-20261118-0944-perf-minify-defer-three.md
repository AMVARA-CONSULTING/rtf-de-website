# FEAT: Minify / defer self-hosted Three.js (optional perf)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P3 (optional Performance insight; after CLS + cache)
- **Depends on:** prefer after CLS hero + cache-control tasks, or parallel if careful
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **Lighthouse ref:** unused/unminified JS on `assets/vendor/three/build/three.module.js`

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

## Implementation notes (suggested)
- Pin version remains 0.160.0 (or document bump if required for min build — prefer same version).
- Dynamic `import()` already exists in `robot3d.js`; gate boot on idle/intersection with `#robot3d` if deferred.
- If minifying, verify importmap paths still resolve.
- Ignore chrome-extension findings in Lighthouse.

## Testing instructions
1. Hard-reload preview: robot loads (or SVG fallback then robot); no CDN hosts in Network.
2. Transfer size of `three.module.js` reduced vs before **or** load starts after first paint with no broken hero.
3. `bot.glb` + labels still render; console free of module 404s.
4. Before/after screenshots; committer commits; no push.

## Acceptance
- Measurable win on site-owned Three JS weight and/or deferral, still self-hosted.
- No jsDelivr regression; preview promoted; local commit.
