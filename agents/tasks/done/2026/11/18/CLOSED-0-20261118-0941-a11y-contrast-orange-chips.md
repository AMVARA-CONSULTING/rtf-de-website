---
## Closing summary (TOP)

- **What happened:** Orange lang-button and `.game-chip` text failed WCAG AA contrast (white on `#ff7003` at 2.77:1).
- **What was done:** Kept Frox orange fill; switched chip/pressed-lang text to `var(--ink)` (`#111`) for ~6.81:1; promoted `assets/site.css` to preview www; saved after shots under `docs/after/a11y-contrast/`.
- **What was tested:** Local preview + light theme — computed ink-on-accent, AA ratio, no CDN, www CSS parity; overall **PASS**.
- **Why closed:** All acceptance criteria passed.
- **Closed at (UTC):** 2026-11-18 10:14
---

# FEAT: Fix orange chip / lang-button contrast

## Meta
- **Status:** CLOSED
- **Redmine:** #8471
- **Priority:** P1 (Accessibility weighted fail)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **After evidence:** `docs/after/a11y-contrast/01-hero-en.png`, `docs/after/a11y-contrast/02-game-chips-en.png`
- **Lighthouse ref:** `color-contrast` — white on `#ff7003` ratio 2.77 (need ≥ 4.5)
- **Agent runtime (sec):** 302

## Goal
Raise contrast on small orange UI chips so WCAG AA (4.5:1) passes for:
- active language button (`button[data-lang][aria-pressed="true"]` and equivalent)
- `.game-chip` spans

Keep the Frox orange brand recognizable without external fonts/CDN.

## Hard constraints
1. Confirm `docs/before/` exists before edits.
2. **Ralf:** no CDN / Google Fonts / jsDelivr. Self-host + CSP unchanged.
3. Do **not** replace brand orange with a purple/generic theme. Adjust background and/or text so ratio ≥ 4.5 while orange remains the accent.
4. English first; no German copy changes in this task.
5. After shots under `docs/after/a11y-contrast/` (hero + a section that shows `.game-chip`).
6. Commit locally; **do not push**. Promote allowlisted CSS/HTML only to `../rtf_de/www/`.

## Implementation notes
- Confirmed `docs/before/` present before edits.
- Minimal CSS: keep brand fill `var(--accent)` (`#FF7003`); set text to `var(--ink)` (`#111111`) on:
  - `.lang button[aria-pressed="true"]`
  - `.season-mark .game-chip`
- Computed contrast `#111111` on `#FF7003` ≈ **6.81:1** (AA). White on accent was 2.77.
- `--ink` is theme-stable (same in light/dark), so both themes stay AA on these chips.
- Promoted `assets/site.css` → `../rtf_de/www/assets/site.css` (copy; no deletes).
- After shots via CDP on preview: `docs/after/a11y-contrast/01-hero-en.png`, `02-game-chips-en.png`.
- CDP computed: lang + chip `{color: rgb(17,17,17), backgroundColor: rgb(255,112,3)}`.
- No CDN / Google Fonts / jsDelivr. Issue id `0`; no `gitlab-issue.sh` in this repo — skipped GL label scripts.
- **Commit:** left for committer role (do not push).

## Coder result
- Active EN control and `.game-chip` use near-black on Frox orange.
- Preview www CSS updated; after shots saved.
- Brand orange fill unchanged; no purple/theme swap.

## Testing instructions
1. Serve locally: `python3 -m http.server 8080 --bind 127.0.0.1` from repo root (or hard-reload https://rtf.amvara.de/).
2. Open `http://127.0.0.1:8080/index.html`.
3. Active language button (`.lang button[aria-pressed="true"]`) and `.game-chip`: text `#111` / bg `#FF7003`; contrast ≥ 4.5:1 (Lighthouse `color-contrast` or axe).
4. Toggle light theme: same chips still readable (ink on accent).
5. Brand still reads as Frox orange; layout matches `docs/before/` vs `docs/after/a11y-contrast/` aside from text color on chips.
6. Grep: no new `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic` in `assets/site.css` / `index.html`.
7. Confirm `../rtf_de/www/assets/site.css` has `color: var(--ink)` on pressed lang + `.game-chip`.
8. `git status`: intentional `assets/site.css` + after shots (+ this task rename); committer commits as Luipy56; **do not push**.

## Acceptance
- Lighthouse `color-contrast` PASS for lang button + `.game-chip`.
- Visual parity aside from intentional contrast tweak; preview promoted; local commit.

## Test report
1. **Date/time (UTC):** 2026-11-18 10:12–10:13 UTC
2. **Environment:** `BASE_URL=http://127.0.0.1:8080` (python http.server already up); branch `main` @ `2063955`; Chrome MCP CDP `127.0.0.1:9222`
3. **What was tested:** Orange chip / active lang-button contrast (`#111` on `#FF7003`), light-theme stability, no CDN, preview www CSS parity, after-shot presence.
4. **Results:**
   - Active `.lang button[aria-pressed="true"]` color `rgb(17,17,17)` / bg `rgb(255,112,3)` — **PASS**
   - `.season-mark .game-chip` same computed colors — **PASS**
   - Contrast `#111111` on `#FF7003` = **6.81:1** (≥ 4.5 AA) — **PASS** (replaces failed white-on-accent 2.77:1)
   - Light theme (`#themeBtn`): same ink-on-accent computed styles — **PASS**
   - Brand fill remains Frox orange `#FF7003`; chips visually readable (screenshot Results section dark + light) — **PASS**
   - Grep: no `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic` in `assets/site.css` / `index.html` — **PASS**
   - `../rtf_de/www/assets/site.css` matches repo; `color: var(--ink)` on pressed lang + `.game-chip` — **PASS**
   - After shots present & tracked: `docs/after/a11y-contrast/01-hero-en.png`, `02-game-chips-en.png`; CSS already in `2063955` — **PASS**
5. **Overall:** **PASS**
6. **Product owner feedback:** Active EN control and season game chips now use near-black on Frox orange and clear AA contrast in both themes. Preview www CSS is aligned with the repo; leave commit/push to the committer role if any task-file housekeeping remains.
7. **URLs tested:**
   - `http://127.0.0.1:8080/index.html` (dark default)
   - same URL after theme toggle to light
8. **Relevant notes:** Console showed THREE.WebGLRenderer context failures (headless/no GPU) — unrelated to contrast. No network errors. Tab hygiene: single tab kept.
