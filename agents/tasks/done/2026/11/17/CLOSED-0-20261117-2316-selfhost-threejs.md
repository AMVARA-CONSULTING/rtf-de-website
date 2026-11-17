---
## Closing summary (TOP)

- **What happened:** Feature task to self-host Three.js 0.160.0 and remove all jsDelivr CDN usage from the shipped site.
- **What was done:** Vendored three@0.160.0 under `assets/vendor/three/`, retargeted `index.html` importmap and `DRACO_PATH` in `assets/robot3d.js`, promoted allowlisted paths to preview www, local commit `6354832`.
- **What was tested:** Tester PASS — no jsDelivr in shipped HTML/JS; vendor modules HTTP 200 on local `:8080` and https://rtf.amvara.de/; SVG fallback when WebGL unavailable.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-17 23:44
---

# FEAT: Self-host Three.js stack (remove jsDelivr)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Depends on:** none (can run after or parallel to fonts if careful)
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`, `docs/before/03-external-urls.txt`
- **After evidence:** `docs/after/threejs/01-hero-en.png`, `docs/after/threejs/02-page-en.png`
- **Agent runtime (sec):** 812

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

## Test report

1. **Date/time (UTC):** 2026-11-17 23:42:14 start → 2026-11-17 23:44:10 end
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (Python SimpleHTTP); also `https://rtf.amvara.de/`. Branch `main` @ `0300758` (project integration branch; not named `development`).
3. **What was tested:** Self-hosted Three.js 0.160.0 (importmap + `DRACO_PATH`), no jsDelivr, robot stage fallback, before/after evidence, local commit `6354832`, www promote files on disk.
4. **Results:**
   - Local serve `index.html` opens; hero robot panel shows SVG line-art fallback — **PASS**
   - `grep -Rni "jsdelivr" index.html assets/` empty — **PASS**
   - Vendor URLs on `:8080` all HTTP 200 (`three.module.js`, GLTFLoader, DRACOLoader, RoomEnvironment, meshopt, Draco JS/WASM); `REVISION=160`; Chrome MCP network errors: none (no `cdn.jsdelivr.net` failures) — **PASS**
   - Robot stage: WebGL unavailable in headless Chrome (expected `THREE.WebGLRenderer` context errors); SVG fallback visible; no jsDelivr fetch failures — **PASS**
   - `docs/before/` vs `docs/after/threejs/`: before hero stuck on “LOADING ROBOT…”; after shows robot SVG panel — **PASS**
   - Local commit `6354832` (“Self-host Three.js 0.160.0 and drop jsDelivr.”) by Luipy56 present in history — **PASS**
   - `../rtf_de/www/index.html` + `assets/vendor/three/` present with local importmap; public preview HTTPS serves vendor 200 — **PASS** (note: bare `http://127.0.0.1:9089/` without the public host path served a stale non-RTF docroot; not used as fail)
5. **Overall:** **PASS**
6. **Product owner feedback:** Three.js is fully self-hosted under `assets/vendor/three/` with no jsDelivr left in shipped HTML/JS. Hero robot stage degrades cleanly to SVG when WebGL is unavailable. Preview HTTPS and local `:8080` both resolve the vendored modules.
7. **URLs tested:**
   - http://127.0.0.1:8080/index.html
   - http://127.0.0.1:8080/assets/vendor/three/build/three.module.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/loaders/GLTFLoader.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/loaders/DRACOLoader.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/environments/RoomEnvironment.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/libs/draco/draco_wasm_wrapper.js
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/libs/draco/draco_decoder.wasm
   - http://127.0.0.1:8080/assets/vendor/three/examples/jsm/libs/meshopt_decoder.module.js
   - http://127.0.0.1:8080/assets/robot3d.js
   - https://rtf.amvara.de/
   - https://rtf.amvara.de/assets/vendor/three/build/three.module.js
   - https://rtf.amvara.de/assets/vendor/three/examples/jsm/loaders/GLTFLoader.js
   - https://rtf.amvara.de/assets/vendor/three/examples/jsm/libs/draco/draco_decoder.wasm
   - https://rtf.amvara.de/assets/robot3d.js
8. **Relevant notes:** Console shows only expected WebGL context creation failures in this Chrome; no failed module/CDN requests. Chrome tab hygiene: one tab kept.
