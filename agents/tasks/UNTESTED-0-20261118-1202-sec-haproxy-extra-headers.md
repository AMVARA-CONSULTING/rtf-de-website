# FEAT: Add HSTS and baseline security headers (security M2)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Priority:** P1 (security audit M2 — Low–Med, go-live gate)
- **Depends on:** none (can run parallel to M1 www hygiene)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/00-headers.txt` or refresh with `curl -sI https://rtf.amvara.de/`
- **Audit ref:** #8471 *Lighthouse 100 + security audit* — M2
- **Agent runtime (sec):** 156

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
