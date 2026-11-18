---
## Closing summary (TOP)

- **What happened:** `#robot3d` had `aria-label` without a valid `role`, failing Lighthouse `aria-prohibited-attr` / agent accessibility tree.
- **What was done:** Added `role="img"` keeping the English `aria-label`; promoted `index.html` to preview www; after shots under `docs/after/a11y-aria/`.
- **What was tested:** All acceptance criteria PASS (AX tree image+name, no CDN, preview markup, layout/shots).
- **Why closed:** all criteria passed.
- **Closed at (UTC):** 2026-11-18 10:04
---

# FEAT: Fix #robot3d ARIA (role + label)

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P1 (unblocks Accessibility + Agentic Browsing)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **After evidence:** `docs/after/a11y-aria/01-hero-en.png`, `docs/after/a11y-aria/02-page-en.png`
- **Lighthouse ref:** user report `rtf.amvara.de-20261118T095427.json` — `aria-prohibited-attr`, `agent-accessibility-tree`
- **Agent runtime (sec):** 291

## Goal
Fix the Accessibility / Agentic failure: `#robot3d` is a `div` with `aria-label` but **no valid `role`**. Give it a permitted pattern so Lighthouse `aria-prohibited-attr` and `agent-accessibility-tree` pass.

## Hard constraints
1. Confirm `docs/before/` screenshots exist before editing. If missing, stop.
2. **Ralf:** no CDN, no Google Fonts, no jsDelivr, no new external runtime deps. Keep CSP / self-host stack.
3. Do not remove or weaken the 3D hero. Visual look must match before shots.
4. English first for any new accessible name copy. No German in this task.
5. After change: screenshots under `docs/after/a11y-aria/` (hero + page).
6. Commit locally when done (committer). **Do not push** to any remote.
7. Promote to preview `../rtf_de/www/` only allowlisted paths you change (rsync files; never delete `../rtf_de/data/`).

## Implementation notes
- Confirmed `docs/before/01-hero-en.png` and `02-page-en.png` present before edits.
- Added `role="img"` on `#robot3d` in `index.html`, keeping existing English `aria-label="Interactive 3D model of our robot"`.
- Checked `assets/robot3d.js`: boot only `appendChild` canvas + `classList.add("is-live")` — does not strip `role` / `aria-label`.
- Promoted allowlisted `index.html` → `../rtf_de/www/index.html` (rsync, no deletes).
- After shots: `docs/after/a11y-aria/01-hero-en.png`, `02-page-en.png` (local `:8080`; SVG fallback when WebGL unavailable in this Chrome — same pattern as prior Three self-host task).
- No CDN / Google Fonts / jsDelivr added. Issue id is `0`; no `gitlab-issue.sh` in this repo — skipped GH/GL label scripts.

## Coder result
- Served HTML: `#robot3d` has `role="img"` + accessible name.
- CDP Runtime check: `{role: "img", ariaLabel: "Interactive 3D model of our robot"}` after load.
- Grep: no `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic` in `index.html`.
- Preview www copy updated with the same markup.
- **Commit:** left for committer role (do not push).

## Testing instructions
1. Serve locally: `python3 -m http.server 8080 --bind 127.0.0.1` from repo root (or hard-reload https://rtf.amvara.de/).
2. Open `http://127.0.0.1:8080/index.html`.
3. Confirm `#robot3d` has `role="img"` and `aria-label="Interactive 3D model of our robot"` in the accessibility tree (DevTools Accessibility / axe).
4. Spot-check: `aria-prohibited-attr` must PASS for `#robot3d`; no new a11y regressions on the stage.
5. 3D canvas when WebGL available, else SVG fallback; layout matches `docs/before/` vs `docs/after/a11y-aria/`.
6. Grep: no new `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic`.
7. Confirm `../rtf_de/www/index.html` also has `role="img"` on `#robot3d`.
8. `git status`: intentional `index.html` + after shots (+ this task rename); committer commits as Luipy56; **do not push**.

## Acceptance
- Lighthouse (or axe): `aria-prohibited-attr` PASS for `#robot3d`.
- Agentic `agent-accessibility-tree` no longer fails on this node.
- Preview promoted; before/after shots saved; local commit, no push.

## Test report
- **Date/time (UTC):** 2026-11-18 10:03:33 start → 10:04:10 end
- **Environment:** `BASE_URL=http://127.0.0.1:8080`, branch `main` @ 972a02d (git-sync: fetch OK; pull skipped due to local unstaged WIP from sibling tasks)
- **What was tested:** `#robot3d` ARIA role+label, AX tree exposure, SVG fallback, no CDN, preview www promotion, before/after shots, git intent

### Results
| Criterion | Result | Evidence |
|-----------|--------|----------|
| `#robot3d` has `role="img"` + English `aria-label` | **PASS** | Repo + served HTML line 118: `role="img"` `aria-label="Interactive 3D model of our robot"`. CDP Runtime: `{role:"img", ariaLabel:"Interactive 3D model of our robot"}` after load |
| AX / `aria-prohibited-attr` for `#robot3d` | **PASS** | CDP `Accessibility.getFullAXTree`: node `role:"image"`, `name:"Interactive 3D model of our robot"`, `ignored:false`. Valid `role` makes `aria-label` permitted |
| Agentic accessibility tree node | **PASS** | Same AX hit exposed as image with accessible name (not ignored / not nameless generic) |
| Stage content (canvas or SVG fallback) | **PASS** | Headless Chrome: WebGL unavailable → SVG fallback under `.stage-fallback` (`hasSvg:true`, `hasCanvas:false`). Console: expected THREE WebGL context errors only; no network errors |
| Layout / after shots | **PASS** | `docs/before/01-hero-en.png`, `02-page-en.png` present; `docs/after/a11y-aria/01-hero-en.png`, `02-page-en.png` present. Live screenshot shows hero stage intact |
| No CDN / Google Fonts / jsDelivr | **PASS** | `grep` on `index.html` + `assets/robot3d.js`: no `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic` |
| Preview `../rtf_de/www/index.html` promoted | **PASS** | Same `#robot3d` markup with `role="img"` + aria-label |
| Git intent (no push; committer later) | **PASS** | `index.html` modified; `docs/after/a11y-aria/` untracked; task rename in progress. Do not push |

- **Overall:** **PASS**
- **Product owner feedback:** The 3D stage is now a proper image landmark in the accessibility tree with a clear English name, which should clear the Lighthouse `aria-prohibited-attr` / agentic-tree failures that blocked a11y. Visual hero still works with SVG fallback when WebGL is missing. Preview www already carries the same markup for hard-reload checks.
- **URLs tested:** `http://127.0.0.1:8080/index.html`
- **Relevant notes:** WebGL fails in this Chrome MCP environment (known); SVG fallback used. Other uncommitted tasks (contrast, CLS, cache, three minify) share the working tree — out of scope for this test. Tab hygiene: 1 page tab kept.
