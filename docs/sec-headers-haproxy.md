# Baseline security headers for rtf.de (HAProxy)

## Scope

Hosts routed by ACL `is_rtf_de` → backend `rtf_de`:

- `rtf.de`
- `www.rtf.de`
- `rtf.amvara.de`

Headers are set **only** on backend `rtf_de` so other HAProxy backends are unchanged. Same layer as CSP (`docs/csp-haproxy.md`) and Cache-Control (`docs/cache-control-haproxy.md`).

## Policy

| Header | Value | Why |
|--------|--------|-----|
| `Strict-Transport-Security` | `max-age=31536000` | Force HTTPS for 1 year. No `preload`. No `includeSubDomains` until all `rtf.*` HTTPS hosts are confirmed. |
| `X-Content-Type-Options` | `nosniff` | Block MIME sniffing |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | Full referrer same-origin; origin-only on HTTPS cross-origin; omit on downgrade |
| `Permissions-Policy` | `accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()` | Disable unused powerful browser features |

CSP is **unchanged** (`frame-ancestors 'none'` already covers clickjacking). WebGL / workers / wasm directives stay as documented in `docs/csp-haproxy.md`.

### Out of scope here (audit M4)

`Access-Control-Allow-Origin: *` is set on the shared HTTPS **frontend**, not on `rtf_de`. Removing it for HTML only needs a frontend ACL change and is left for a follow-up.

## Live snippet (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)

```haproxy
backend rtf_de
    # ... CSP http-response set-header unchanged ...

    # Baseline browser security headers (audit M2). HTTPS frontend only; no preload.
    # HSTS: max-age 1y; omit includeSubDomains until all rtf.* HTTPS hosts are confirmed.
    # Referrer-Policy: strict-origin-when-cross-origin (send full referrer same-origin; origin on HTTPS cross-origin).
    # Permissions-Policy: disable unused powerful features (camera/mic/geo/payment/USB/sensors).
    http-response set-header Strict-Transport-Security "max-age=31536000"
    http-response set-header X-Content-Type-Options "nosniff"
    http-response set-header Referrer-Policy "strict-origin-when-cross-origin"
    http-response set-header Permissions-Policy "accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()"

    # ... Cache-Control rules unchanged ...
    server stage 127.0.0.1:9086 check
```

## Operator procedure (amvara2)

1. Backup: `cp -a conf/amvara2.cfg conf/amvara2.cfg.bak-$(date -u +%Y%m%dT%H%M%SZ)`
2. Edit `backend rtf_de` as above (keep CSP + Cache-Control).
3. Validate: `docker exec haproxy haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg`
4. Reload: `docker kill -s HUP haproxy`
5. Check: `curl -sI https://rtf.amvara.de/` shows HSTS, nosniff, Referrer-Policy, Permissions-Policy; CSP and Cache-Control still present. Other hosts (e.g. `amvara.de`) unchanged.

Backup used for this change: `conf/amvara2.cfg.bak-20261118T110911Z`.

## Evidence

- Before: `docs/before/sec-headers/00-headers.txt` (CSP + Cache-Control only)
- After: `docs/after/sec-headers/00-headers.txt`
