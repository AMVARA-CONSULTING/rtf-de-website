# Agent Operating Instructions — Robotic Tech Frox (rtf.de)

Autoagents live under **`agents/`**. See **`agents/IFNEWMUST.md`** for install rules.

## Quick start

```bash
# Ensure agents/autoagents.env exists (gitignored)
./agents/agent-loop.sh help
./agents/agent-loop.sh          # full loop (needs cursor-agent + gh auth for issues)
```

## Install profile

| Fact | Value |
|------|--------|
| GitHub | https://github.com/Robotic-Tech-Frox/robotic-tech-frox.github.io |
| Issue tracker | GitHub (`AGENT_ISSUE_TRACKER=github`) |
| Working branch | `main` |
| Production / deploy branch | `prod` (GitHub Actions → live www) |
| `APP_CODE_DIRS` | `assets/` `resources/` `onshape/` `tools/` (+ root `*.html`) |
| Preview container | `rtf_de` on `127.0.0.1:9086` (compose under sibling `../rtf_de/`) |
| Preview URL | https://rtf.amvara.de |
| Production URL | https://rtf.de |
| Redmine hub | #8471 |
| Changelog | Optional `CHANGELOG.md` |

## Stack (non-negotiable)

**Static website: vanilla HTML / CSS / JS** (no SPA framework, no bundler requirement).

- Root pages: `index.html`, `seasons.html`, …
- Scripts/styles under `assets/` (`site.css`, `index.js`, `robot3d.js`, …)
- 3D assets under `assets/models/`
- Prefer efficiency, clean code, reusable snippets
- Agents may edit root `*.html` and **APP_CODE_DIRS**
- Do **not** edit `agents/` except the active task file (and role stamp files)
- Do **not** edit sibling `../rtf_de/data/` (legacy archive)

## Security & dependencies (project law)

- **No CDN / no third-party runtime deps** in the shipped site (no Google Fonts, jsDelivr, unpkg, cdnjs, …). Self-host fonts and libraries under `assets/`.
- Do not commit secrets, API keys, `.env`, or AuthInfo codes.
- Committer must not commit noise-only stamp files or sensitive paths.

## Copy / i18n

- Product copy and UI strings: **English first** in implementation tasks.
- German: **separate** task(s), double-pass translation into `dict.de` / DE strings — never mix EN+DE authorship in one feature task unless the task says so.

## Live sync (served preview)

- Served docroot for preview: `/home/amvara/projects/amvara1/rtf_de/www/`
- Repo is the source of truth for agent edits. Promote repo → `www/` only when a task explicitly asks (rsync **allowlisted** paths only; never delete legacy `../rtf_de/data/`).
- **Allowlist:** `docs/promote/preview-www-allowlist.md` — promote `index.html`, `seasons.html`, brand SVGs, `assets/` only. Never promote `font_palette.md`, `resources/`, `onshape/`, `server.mjs`, `tools/`, `*.bak*`, `agents/`, `docs/`, or `scripts/`.
- Repo self-update from GitHub (if enabled later) must use guardrails: allowlisted remote/branch, CDN URL scan gate, backup before sync, preview-only by default, no wipe of legacy data, no secrets in Discord/Redmine.

## Roles enabled

| Step | Role |
|------|------|
| 001 | GitHub issues → `FEAT-*` (optional) |
| 010 | Feature coder |
| 012 | Handoff WIP → UNTESTED |
| 020 | Tester |
| 030 | Closing reviewer |
| 040 | Committer |

**005** / **008** / **035** disabled.

## Git

- Day-to-day work on **`main`** (client default upload branch).
- **Live deploy branch:** **`prod`**. Merge or push to `prod` triggers GitHub Actions → allowlisted promote into `rtf_de/www` (https://rtf.de). Zero Amvara approval required.
- No staging host. No deploy from `main` alone.
- Before agent edits: **`./scripts/git-sync-development.sh`**.
- Author/committer: **Luipy56** via `agents/autoagents.env` (`GIT_AUTHOR_*` / `GIT_COMMITTER_*`). Never commit as `root`.
- Never add `Co-authored-by:` or agent/IDE branding.
- Do not force-push. Do not push secrets.

### Client release (zero friction)

1. Push commits to **`main`**.
2. Merge **`main` → `prod`** (PR or fast-forward; direct push to `prod` is allowed).
3. GitHub Action **Deploy prod to rtf.de** runs CDN gate + SSH deploy on amvara2.

Promote allowlist / deny list: `docs/promote/preview-www-allowlist.md` (+ `og-image.png`, `apple-touch-icon.png`). Host script: `/usr/local/sbin/rtf-deploy-prod.sh`.
### Cache busting (like amvara.de hashing)

- **amvara.de:** Angular `outputHashing: all` renames bundles (e.g. `main-XXXX.js`) so long `expires` is safe. Path changes = new cache key (not a query string).
- **rtf.de:** same idea for a static site. Prod deploy runs `scripts/stamp-cache-bust.sh`: copies assets to `name-<prodSHA>.ext` and rewrites HTML to those **paths**. No `?v=` query busting.
- **index.html** must not be long-cached (`Cache-Control: no-cache` on HAProxy). If HTML were cached, users would keep old asset paths forever — fingerprinting only helps when the document that references them is revalidated.


## Host scripts

| Script | Purpose |
|--------|---------|
| `scripts/git-sync-development.sh` | Fetch + sync `main` |
| `scripts/move-agent-task-to-done.sh` | Archive `CLOSED-*` (+ Redmine note when configured) |
| `scripts/link-commit-to-github-issues.sh` | Optional GH issue comments after commit |

## Tasks

See **`agents/TASKS-README.md`**.

## Labels (GitHub, when used)

`agent:planned`, `agent:wip`, `agent:untested`, `agent:testing`
