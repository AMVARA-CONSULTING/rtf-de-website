# FEAT: Self-host Three.js stack (remove jsDelivr)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Depends on:** none (can run after or parallel to fonts if careful)
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/threejs/01-hero-en.png`, `docs/after/threejs/02-page-en.png`
- **Agent runtime (sec):** 622

## Goal
Eliminate all `cdn.jsdelivr.net` usage. Vendor pinned `three@0.160.0` (+ GLTFLoader, DRACOLoader, RoomEnvironment, meshopt decoder, Draco libs) under `assets/vendor/three/` and retarget importmap + `DRACO_PATH` in `assets/robot3d.js`.

## Hard constraints
1. Confirm `docs/before/` screenshots exist before editing.
2. After change: screenshots in `docs/after/threejs/` showing hero 3D/robot panel still works (or graceful local fallback).
3. Grep clean: no `jsdelivr` / `cdn.jsdelivr.net` in shipped HTML/JS.
4. Commit locally; **do not push**.
5. Sync changed files to `../rtf_de/www/` allowlisted; never delete legacy `data/`.

## Implementation notes
- Vendored npm `three@0.160.0` subset under `assets/vendor/three/` (build module, GLTF/DRACO/RoomEnvironment/meshopt, BufferGeometryUtils, Draco WASM/JS + gltf/ variants, LICENSE, VERSION.txt).
- Retargeted `index.html` importmap to `./assets/vendor/three/...` (paths require `./` prefix for import-map URL validity).
- Retargeted `DRACO_PATH` in `assets/robot3d.js` to local Draco libs.
- Promoted `index.html`, `assets/robot3d.js`, `assets/vendor/three/` → `../rtf_de/www/` (rsync, no deletes).
- Preview CDP: modules resolve (`REVISION=160`); Network shows only same-origin `assets/vendor/three/**`; zero jsDelivr. WebGL context unavailable in this Chrome → SVG fallback (acceptable per task).

## Coder result
- `grep -Rni jsdelivr index.html assets/` → empty.
- Injected module import of three + addons succeeds on https://rtf.amvara.de/.
- After shots under `docs/after/threejs/`.

## Testing instructions
1. Serve locally from repo root: `python3 -m http.server 8080 --bind 127.0.0.1`
2. Open `http://127.0.0.1:8080/index.html` (and/or hard-reload https://rtf.amvara.de/).
3. `grep -Rni "jsdelivr" index.html assets/` → empty.
4. DevTools Network: three/addons/Draco load from `/assets/vendor/three/**` only; no `cdn.jsdelivr.net`.
5. Confirm robot stage: WebGL canvas when GPU available, else SVG fallback remains; no console failed jsDelivr fetches.
6. Compare `docs/before/` vs `docs/after/threejs/` (hero + page).
7. `git status` / log: local commit present; **do not push**.
