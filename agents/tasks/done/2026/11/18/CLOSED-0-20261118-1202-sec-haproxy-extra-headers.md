---
## Closing summary (TOP)

- **What happened:** Security audit M2 baseline headers were added on the RTF HAProxy backend and verified on preview.
- **What was done:** HSTS, nosniff, Referrer-Policy, and Permissions-Policy were applied on `rtf_de` without changing CSP or Cache-Control; docs and before/after evidence were written; HAProxy change committed locally on amvara2 (not pushed).
- **What was tested:** Preview HTML/CSS headers, CSP/cache retention, amvara.de isolation, hard-reload UX, and CDN scan — overall PASS.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-18 11:21
---

# FEAT: Add HSTS and baseline security headers (security M2)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P1 (security audit M2 — Low–Med, go-live gate)
- **Depends on:** none (can run parallel to M1 www hygiene)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/00-headers.txt` or refresh with `curl -sI https://rtf.amvara.de/`
- **Audit ref:** #8471 *Lighthouse 100 + security audit* — M2
- **Agent runtime (sec):** 294

## Goal
Add missing browser security headers on the RTF frontend (HAProxy on amvara2, same layer as existing CSP), without weakening CSP or introducing a CDN:

- `Strict-Transport-Security` (sensible max-age; includeSubDomains only if all rtf.* hosts are HTTPS-ready)
- `X-Content-Type-Options: nosniff`
- `Referrer-Policy` (e.g. `strict-origin-when-cross-origin` or `no-referrer-when-downgrade` — pick one and document)
- `Permissions-Policy` (restrictive baseline: disable unused powerful features)

Keep existing CSP (`frame-ancestors 'none'` already covers clickjacking). Optionally stop sending `Access-Control-Allow-Origin: *` on HTML document responses (audit M4 — nice-to-have in this task if easy).

## Hard constraints
1. **Ralf:** headers only; no third-party script/font hosts; CSP `default-src 'self'` intent stays.
2. Do not break WebGL / workers / wasm (`script-src` already has `wasm-unsafe-eval` + `blob:` — do not remove those needs).
3. Document the exact HAProxy snippet path + reload command in `docs/after/sec-headers/` (and update `docs/cache-control-haproxy.md` or sibling if that is where CSP/cache live).
4. English only. Commit repo docs; host HAProxy change on amvara2. **Do not push** git remote unless asked.
5. After evidence: `docs/after/sec-headers/00-headers.txt` from `curl -sI https://rtf.amvara.de/`.

## Implementation notes (suggested)
- Mirror style of the closed CSP/cache HAProxy work (FEAT haproxy-csp / cache-control).
- HSTS: start with `max-age=31536000` on HTTPS frontend; avoid `preload` unless operator asks.
- Reload/validate HAProxy config before reload (`haproxy -c` or project equivalent).

## Implementation notes (done)

- **Owner layer:** HAProxy backend `rtf_de` (same as CSP + Cache-Control).
- **Headers added:**
  - `Strict-Transport-Security: max-age=31536000` (no `includeSubDomains`, no `preload`)
  - `X-Content-Type-Options: nosniff`
  - `Referrer-Policy: strict-origin-when-cross-origin`
  - `Permissions-Policy: accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()`
- CSP string **unchanged**. Cache-Control rules **unchanged**.
- **M4 CORS:** skipped — `Access-Control-Allow-Origin: *` is set on the shared HTTPS frontend; HTML-only removal needs a frontend ACL follow-up.
- Validated: `docker exec haproxy haproxy -c …`; reloaded `docker kill -s HUP haproxy`
- Backup: `conf/amvara2.cfg.bak-20261118T110911Z`
- Doc: `docs/sec-headers-haproxy.md`; before/after: `docs/before/sec-headers/`, `docs/after/sec-headers/00-headers.txt`
- Cross-links in `docs/csp-haproxy.md` and `docs/cache-control-haproxy.md`
- HAProxy git (branch `amvara2.cfg-update`): headers-only commit `352a8bf` as Luipy56. Pre-existing local ACL/backend WIP (econsultants, `rtf.amvara.de` ACL, etc.) left uncommitted. **Not pushed.**

## Testing instructions

1. From repo root (optional markup only): `python3 -m http.server 8080` — open `http://127.0.0.1:8080/index.html` (local server will **not** send HAProxy security headers; use preview for header checks).
2. `curl -sI https://rtf.amvara.de/` shows:
   - `strict-transport-security: max-age=31536000`
   - `x-content-type-options: nosniff`
   - `referrer-policy: strict-origin-when-cross-origin`
   - `permissions-policy:` with camera/mic/geo/payment/usb/sensors disabled
   - existing `content-security-policy` (same intent as before)
   - `cache-control: no-cache` on HTML
3. `curl -sI https://rtf.amvara.de/assets/site.css` still has Cache-Control + the new security headers; CSP present.
4. Hard-reload https://rtf.amvara.de/ — theme toggle, EN/DE, fonts, layout OK; SVG/3D fallback OK if WebGL unavailable.
5. No new CDN hosts in Network / key shipped files.
6. Isolation: `curl -sI https://amvara.de/` must **not** show the new RTF HSTS/nosniff/Referrer/Permissions headers.
7. Evidence under `docs/after/sec-headers/00-headers.txt`; doc `docs/sec-headers-haproxy.md` — committer commits RTF repo docs; **no push**.

## Acceptance
- M2 headers present on preview responses.
- CSP unchanged in intent; site functional; evidence saved.

## Test report

1. **Date/time (UTC):** 2026-11-18 11:19:55 start → 11:20:51 end
2. **Environment:** `BASE_URL=https://rtf.amvara.de` (preview via HAProxy); branch `main` @ `bb5ee57`. Local `http.server` skipped for header checks (HAProxy-only). Chrome MCP CDP `127.0.0.1:9222`.
3. **What was tested:** M2 security headers on HTML + CSS; CSP/Cache-Control retention; amvara.de isolation; docs/evidence; preview hard-reload (theme, EN/DE, SVG/3D fallback); CDN scan of key shipped files.
4. **Results:**
   - HTML M2 headers (`strict-transport-security: max-age=31536000`, `x-content-type-options: nosniff`, `referrer-policy: strict-origin-when-cross-origin`, `permissions-policy` with camera/mic/geo/payment/usb/sensors disabled) — **PASS** (`curl -sI https://rtf.amvara.de/`)
   - HTML `cache-control: no-cache` + existing CSP (`default-src 'self'`, `wasm-unsafe-eval`, `blob:`, `frame-ancestors 'none'`) — **PASS**
   - CSS still has Cache-Control `public, max-age=604800` + same M2 headers + CSP — **PASS** (`curl -sI https://rtf.amvara.de/assets/site.css`)
   - Isolation: `https://amvara.de/` has none of HSTS/nosniff/Referrer/Permissions — **PASS**
   - Hard-reload preview: layout OK; theme toggle dark↔light; EN↔DE copy switch; SVG robot fallback when WebGL unavailable — **PASS**
   - No new CDN hosts in Network errors / key shipped files (`index.html`, `seasons.html`, `assets/site.css`, `assets/*.js`) — **PASS**
   - Evidence `docs/after/sec-headers/00-headers.txt` matches live; doc `docs/sec-headers-haproxy.md` + cross-links in CSP/cache docs; before file lacks M2 headers — **PASS**
5. **Overall:** **PASS**
6. **Product owner feedback:** Preview now sends the audit M2 baseline (HSTS 1y without preload/includeSubDomains, nosniff, strict-origin-when-cross-origin, restrictive Permissions-Policy) without changing CSP or asset caching. Site still works with theme/lang and SVG fallback. CORS `Access-Control-Allow-Origin: *` remains on the shared frontend as documented (M4 follow-up).
7. **URLs tested:**
   - `https://rtf.amvara.de/` (curl headers + Chrome navigate/screenshot/theme/lang)
   - `https://rtf.amvara.de/assets/site.css` (curl headers)
   - `https://amvara.de/` (isolation curl)
8. **Relevant notes:** Console shows only expected headless WebGL context failures; SVG fallback visible; no network errors. Tab hygiene: 1 page left. Docs uncommitted until committer role (task says committer commits; tester does not commit product/docs).
