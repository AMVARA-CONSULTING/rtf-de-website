# Preview www promote allowlist

Target DocumentRoot: `../rtf_de/www/` (container `rtf_de` → `https://rtf.amvara.de`).

Promote **only** product paths when a task asks. Prefer per-file or per-tree `rsync` of allowlisted items. **Never** delete `../rtf_de/data/`. Do **not** rsync the whole repo root into `www/`.

## Allow (public site surface)

| Path | Notes |
|------|--------|
| `index.html` | Home |
| `seasons.html` | If present / linked |
| `frox-logo.svg` | Brand |
| `frox_head.svg` | Brand |
| `og-image.png` | Open Graph |
| `apple-touch-icon.png` | Icons |
| `robots.txt` | Crawl |
| `sitemap.xml` | Crawl |
| `assets/` | CSS, JS, fonts, models, vendor, data snapshots, SVGs |

Example (from repo root):

```bash
rsync -a index.html seasons.html frox-logo.svg frox_head.svg og-image.png apple-touch-icon.png robots.txt sitemap.xml ../rtf_de/www/
rsync -a assets/ ../rtf_de/www/assets/
```

## Deny (dev / tooling — keep in git, never promote)

| Path | Why |
|------|-----|
| `font_palette.md` | Dev notes |
| `resources/` | Dev docs copies |
| `onshape/` | Local Onshape helpers |
| `server.mjs` | Local Node helper |
| `tools/` | Extract/fix scripts |
| `*.bak*` / `*.bak-*` | Backup HTML |
| `agents/` | Agent runtime |
| `docs/` | Internal docs |
| `scripts/` | Host scripts |
| `.cursor/` / `.git/` | IDE / VCS |

If any deny path appears under `www/`, remove it from DocumentRoot (not from the git repo unless a task says so).

## Checks after promote

```bash
curl -s -o /dev/null -w "%{http_code} %{url_effective}\n" \
  https://rtf.amvara.de/ \
  https://rtf.amvara.de/assets/site.css \
  https://rtf.amvara.de/font_palette.md \
  https://rtf.amvara.de/server.mjs \
  https://rtf.amvara.de/onshape/proxy.mjs
```

Expect **200** for `/` and `/assets/…`; **404** for deny paths.

# Pipeline E2E

Verified: main → prod → Actions → www + Discord.
