# FEAT: Add HSTS and baseline security headers (security M2)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P1 (security audit M2 — Low–Med, go-live gate)
- **Depends on:** none (can run parallel to M1 www hygiene)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/00-headers.txt` or refresh with `curl -sI https://rtf.amvara.de/`
- **Audit ref:** #8471 *Lighthouse 100 + security audit* — M2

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

## Testing instructions
1. `curl -sI https://rtf.amvara.de/` shows HSTS, nosniff, Referrer-Policy, Permissions-Policy, and existing CSP.
2. Site hard-reload: theme, i18n, 3D, fonts still work.
3. No new CDN hosts in Network.
4. Save header dump under `docs/after/sec-headers/`.
5. Committer commits repo docs; no push.

## Acceptance
- M2 headers present on preview responses.
- CSP unchanged in intent; site functional; evidence saved.
