# FEAT: Self-host Three.js stack (remove jsDelivr)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Depends on:** none (can run after or parallel to fonts if careful)
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`

## Goal
Eliminate all `cdn.jsdelivr.net` usage. Vendor pinned `three@0.160.0` (+ GLTFLoader, DRACOLoader, RoomEnvironment, meshopt decoder, Draco libs) under `assets/vendor/three/` and retarget importmap + `DRACO_PATH` in `assets/robot3d.js`.

## Hard constraints
1. Confirm `docs/before/` screenshots exist before editing.
2. After change: screenshots in `docs/after/threejs/` showing hero 3D/robot panel still works (or graceful local fallback).
3. Grep clean: no `jsdelivr` / `cdn.jsdelivr.net` in shipped HTML/JS.
4. Commit locally; **do not push**.
5. Sync changed files to `../rtf_de/www/` allowlisted; never delete legacy `data/`.

## Testing instructions
1. `grep -Rni "jsdelivr" index.html assets/` → empty.
2. Open https://rtf.amvara.de/ — robot/3D panel loads without CDN (DevTools Network).
3. Console free of failed jsDelivr fetches.
4. Before/after shots stored under `docs/after/threejs/`.
