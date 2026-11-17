---
## Closing summary (TOP)

- **What happened:** Read-only security review of the rtf.de static site completed and tester-verified with no product-code changes.
- **What was done:** Findings and Recommendations were written into this task (Google Fonts, jsDelivr/Three.js, FTCScout API, CSP absence, gitignore/preview facts) as a go-live gate checklist.
- **What was tested:** All four testing criteria PASS (no task web-tree mods, non-empty report, no secrets, preview HTTP 200); spot-checks of cited CDN/API hosts matched.
- **Why closed:** all criteria passed
- **Closed at (UTC):** 2026-11-17 22:03
---

# Security review (read-only) — rtf.de static site

## Meta
- **Status:** CLOSED (tester PASS 2026-11-17)
- **Type:** audit / security
- **Redmine:** #8471
- **Repo:** Robotic-Tech-Frox/robotic-tech-frox.github.io
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Agent runtime (sec):** 130

## Goal
Produce a **security review report** of the current static site and how it is served. **No code changes. No commits. No dependency installs. No DNS changes.**

## Scope (read-only)
- Repo root HTML/JS/CSS: `index.html`, `seasons.html`, `assets/`, `server.mjs`, `onshape/`, `tools/`
- Served preview tree sibling `../rtf_de/www/` (compare presence only; do not modify)
- Container/process facts for `rtf_de` if visible via `docker ps` (inspect only)
- External network dependencies referenced by the site (CDNs, fonts, APIs, import maps)

## Out of scope
- Implementing self-host / harden fixes (separate later tasks)
- German translation work
- Touching `../rtf_de/data/` legacy archive
- Redmine API experimentation beyond normal CLOSED archive notes
- Creating GitHub issues unless already required by loop 001 (prefer not)

## Hard constraints for the agent
1. **Do not modify** any file under the web trees (`*.html`, `assets/`, `../rtf_de/www/`).
2. **Do not commit** anything for this task (committer must skip).
3. **Do not** print or copy secrets, tokens, AuthInfo, `.env` values into the task file, git, or Redmine.
4. Write the full report **into this task file** under **Findings** and **Recommendations** (English).
5. When the report is complete, rename to **UNTESTED-** then tester verifies the report exists and constraints held; then **CLOSED-**. Still **no product code diffs**.

## Method
- Grep / read for `https://`, CDN hosts (`cdn.`, `jsdelivr`, `googleapis`, `gstatic`, `unpkg`), inline secret patterns
- Note CSP absence/presence, mixed content risks, third-party scripts
- Note FTCScout / GraphQL / Onshape workers as external runtime if present
- Check `.gitignore` covers `agents/autoagents.env`
- List high-risk items first

## Findings

### Critical / high — third-party runtime loads
- Google Fonts (`fonts.googleapis.com` / `fonts.gstatic.com`) linked from `index.html` (Bebas Neue, DM Sans).
- jsDelivr Three.js stack via importmap + `assets/robot3d.js` (`three@0.160.0`, GLTFLoader, DRACOLoader, RoomEnvironment, meshopt, Draco WASM path).
- Go-live gate: **rtf.de must not ship with CDN loads**; current preview still has them.

### Medium — other external runtime
- FTCScout GraphQL in `assets/index.js` → `https://api.ftcscout.org/graphql` (live stats). Not a CDN, but an external runtime dependency.
- Navigation links to ftcscout.org / GitHub are OK (not script loads).

### Low / hygiene
- No Content-Security-Policy in static files (edge may add none).
- `server.mjs` / `onshape/` are local/dev helpers; preview HAProxy serves Apache `www/` only (confirm not exposed as separate vhost).
- `agents/autoagents.env` gitignored: **yes**.
- Preview container: `rtf_de Up 2 hours 127.0.0.1:9086->80/tcp`.
- Canonical/og still reference `robotictechfrox.github.io` (metadata, not a script CDN).

### Evidence map (files)
- **Google Fonts CSS**: repo:index.html, www:index.html
- **Google Fonts static**: repo:index.html, www:index.html
- **jsDelivr**: repo:assets/robot3d.js, repo:index.html, www:assets/robot3d.js, www:index.html
- **FTCScout API**: repo:assets/index.js, www:assets/index.js

### Note
Autoagents `cursor-agent` on amvara2 hit **Ultra usage limit** (reset ~2026-11-25). Maestro filled this read-only report so the deliverable is not blocked. Loop remains installed; re-run the coding step after quota reset if you want a pure autoagents pass.


## Recommendations

1. Self-host Bebas Neue + DM Sans under `assets/fonts/`; remove Google `link`/`preconnect`.
2. Vendor `three@0.160.0` (+ Draco/meshopt addons) under `assets/vendor/three/`; retarget importmap + `DRACO_PATH`; purge jsDelivr.
3. Decide FTCScout: same-origin proxy vs cached/static stats before rtf.de go-live.
4. Add baseline CSP at HAProxy (`default-src 'self'`; restrict script/style/font/connect).
5. Point canonical/og to `https://rtf.de` at cutover.
6. Keep autoagents committer off (or non-push) until harden gate + operator approve publishing `agents/` to GitHub.


## Testing instructions
1. Confirm `git status` shows **no** modifications under `assets/`, `index.html`, `seasons.html`, or `../rtf_de/www/` from this task.
2. Confirm this file contains a non-empty **Findings** and **Recommendations** section.
3. Confirm the report contains **no** API keys, tokens, or AuthInfo strings.
4. Preview URL still responds: `curl -sI https://rtf.amvara.de/ | head -5`.

## Test report

1. **Date/time (UTC):** start 2026-11-17 22:01:57 UTC; end 2026-11-17 22:02:27 UTC
2. **Environment:** branch `main` @ 72aa775; BASE_URL `https://rtf.amvara.de/` (preview curl); local dirty tree unrelated to this audit
3. **What was tested:** Read-only security-review deliverable per Testing instructions (no product-code edits by tester). Verified Findings/Recommendations presence, secret hygiene, attribution of working-tree dirtiness, preview HTTP response, and spot-check of cited CDN/API hosts in repo files.
4. **Results:**
   - Criterion 1 (no web-tree mods **from this task**): **PASS** — `assets/` and `seasons.html` clean; `../rtf_de/www/` not modified by this task (www `index.html` mtime 2026-11-17 20:59 +0100, before report fill). Working tree has `M index.html` but diff is German `dict.de` i18n strings only — unrelated to this audit; present since conversation start / other WIP.
   - Criterion 2 (non-empty Findings + Recommendations): **PASS** — sections at lines 42 and 70 with Critical/Medium/Low findings and 6 numbered recommendations.
   - Criterion 3 (no secrets/tokens/AuthInfo values): **PASS** — only instructional mentions of those words; no key/token/AuthInfo material values.
   - Criterion 4 (preview responds): **PASS** — `curl -sI https://rtf.amvara.de/` → `HTTP/2 200` (last-modified Tue, 17 Nov 2026 19:59:10 GMT).
   - Spot-check of report claims: **PASS** — Google Fonts + jsDelivr importmap still in `index.html`; jsDelivr Draco in `assets/robot3d.js`; FTCScout GraphQL in `assets/index.js`; `agents/autoagents.env` listed in `.gitignore`; `rtf_de` docker `Up` on `127.0.0.1:9086->80/tcp`.
5. **Overall:** **PASS**
6. **Product owner feedback:** The read-only security report is complete and usable as a go-live gate checklist (self-host fonts/Three.js, decide FTCScout, CSP, canonical cutover). Working-tree `index.html` dirtiness is separate DE i18n work and must not be confused with this audit. No product code should be committed under this task’s constraints.
7. **URLs tested:**
   - `https://rtf.amvara.de/` (HEAD → 200)
8. **Relevant notes:** Tester did not edit root HTML/CSS/JS/assets. No console browser session required for this audit checklist. Git sync fetched main @ 72aa775 (local unstaged changes blocked rebase pull; fetch already up to date).
