# Content-Security-Policy for rtf.de (HAProxy)

## Scope

Hosts routed by ACL `is_rtf_de` → backend `rtf_de`:

- `rtf.de`
- `www.rtf.de`
- `rtf.amvara.de`

Header is set **only** on backend `rtf_de` so other HAProxy backends are unchanged.

Related: Cache-Control (`docs/cache-control-haproxy.md`), baseline security headers HSTS/nosniff/Referrer/Permissions (`docs/sec-headers-haproxy.md`).

## Live snippet (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)

```haproxy
backend rtf_de
    balance roundrobin
    option httpclose
    option forwardfor
    # Baseline CSP for rtf.de / www.rtf.de / rtf.amvara.de (same-origin only; no CDN).
    # 'unsafe-inline' covers theme/i18n inline scripts; blob:+wasm for Three.js Draco/meshopt.
    http-response set-header Content-Security-Policy "default-src 'self'; base-uri 'self'; object-src 'none'; frame-ancestors 'none'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self'; worker-src 'self' blob:; form-action 'self'"

    server stage 127.0.0.1:9086 check
```

## Policy notes

| Directive | Value | Why |
|-----------|--------|-----|
| `default-src` | `'self'` | Same-origin default; no CDN hosts |
| `script-src` | `'self' 'unsafe-inline' 'wasm-unsafe-eval' blob:` | External modules under `assets/`; inline theme/i18n/importmap; WebAssembly + blob workers for Draco/meshopt |
| `style-src` | `'self' 'unsafe-inline'` | `assets/site.css` plus any inline style attrs |
| `img-src` | `'self' data:` | Site images/SVGs; allow `data:` if used |
| `font-src` | `'self'` | Self-hosted WOFF2 under `assets/fonts/` |
| `connect-src` | `'self'` | Snapshot fetch `assets/data/ftcscout-stats.json` only |
| `worker-src` | `'self' blob:` | Three.js decoder workers |
| `object-src` / `frame-ancestors` | `'none'` | Harden plugins / clickjacking |
| `base-uri` / `form-action` | `'self'` | Limit base hijack / form posts |

No `cdn.jsdelivr.net`, `fonts.googleapis.com`, or `fonts.gstatic.com` appear in the allowlist.

## Operator procedure (amvara2)

1. Backup: `cp -a conf/amvara2.cfg conf/amvara2.cfg.bak-$(date -u +%Y%m%dT%H%M%SZ)`
2. Edit `backend rtf_de` as above.
3. Validate: `docker exec haproxy haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg`
4. Reload: `docker kill -s HUP haproxy`
5. Check: `curl -sI https://rtf.amvara.de/` shows `content-security-policy:`

Backup used for this change: `conf/amvara2.cfg.bak-20261117T232931Z`.

## Evidence

- Before: `docs/before/00-headers.txt` (no CSP)
- After: `docs/after/csp/headers.txt`
