# Cache-Control for rtf.de (HAProxy)

## Ownership

**HAProxy backend `rtf_de`** owns `Cache-Control` for:

- `rtf.de`
- `www.rtf.de`
- `rtf.amvara.de`

Same layer as CSP (`docs/csp-haproxy.md`) and baseline security headers (`docs/sec-headers-haproxy.md`). Apache in `rtf_de` does not set these headers (and HAProxy 2.3 cannot use path samples on `http-response` directly).

## Policy

| Class | Paths | Cache-Control |
|-------|--------|----------------|
| long | `/assets/vendor/**`, `/assets/fonts/**`, `/assets/models/**` | `public, max-age=31536000, immutable` |
| asset | other `/assets/**` (CSS/JS/SVG under assets) | `public, max-age=604800` (7d) |
| static | root static (e.g. `/frox-logo.svg`) | `public, max-age=604800` |
| data | `/assets/data/**` | `public, max-age=300` |
| html | `/`, `*.html` | `no-cache` |

No CDN. Headers apply only on backend `rtf_de`.

## Live snippet (`/home/amvara/projects/haproxy/conf/amvara2.cfg`)

```haproxy
backend rtf_de
    # ... CSP http-response set-header unchanged ...

    # Cache-Control: classify on http-request (txn var); set header on http-response.
    http-request set-var(txn.rtf_cc) str(html) if { path / } || { path_end .html }
    http-request set-var(txn.rtf_cc) str(long) if { path_beg /assets/vendor/ } || { path_beg /assets/fonts/ } || { path_beg /assets/models/ }
    http-request set-var(txn.rtf_cc) str(data) if { path_beg /assets/data/ }
    http-request set-var(txn.rtf_cc) str(asset) if { path_beg /assets/ } !{ path_beg /assets/vendor/ } !{ path_beg /assets/fonts/ } !{ path_beg /assets/models/ } !{ path_beg /assets/data/ }
    http-request set-var(txn.rtf_cc) str(static) if { path_end .svg .woff2 .css .js .mjs .glb .wasm .map } !{ path_beg /assets/ } !{ path_end .html }
    http-response set-header Cache-Control "public, max-age=31536000, immutable" if { var(txn.rtf_cc) -m str long }
    http-response set-header Cache-Control "public, max-age=300" if { var(txn.rtf_cc) -m str data }
    http-response set-header Cache-Control "public, max-age=604800" if { var(txn.rtf_cc) -m str asset } || { var(txn.rtf_cc) -m str static }
    http-response set-header Cache-Control "no-cache" if { var(txn.rtf_cc) -m str html }

    server stage 127.0.0.1:9086 check
```

## Operator procedure (amvara2)

1. Backup: `cp -a conf/amvara2.cfg conf/amvara2.cfg.bak-$(date -u +%Y%m%dT%H%M%SZ)`
2. Edit `backend rtf_de` as above (keep CSP).
3. Validate: `docker exec haproxy haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg`
4. Reload: `docker kill -s HUP haproxy`
5. Check: `curl -sI https://rtf.amvara.de/assets/fonts/bebas-neue-latin-400-normal.woff2` shows `cache-control: public, max-age=31536000, immutable`; `curl -sI https://rtf.amvara.de/` shows `cache-control: no-cache`; CSP still present.

Backup used for this change: `conf/amvara2.cfg.bak-20261118T095707Z`.

## Evidence

- Before: `docs/before/00-headers.txt` (no Cache-Control)
- After: `docs/after/cache-headers/00-headers.txt`
