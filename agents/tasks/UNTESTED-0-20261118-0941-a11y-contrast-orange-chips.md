# FEAT: Fix orange chip / lang-button contrast

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Priority:** P1 (Accessibility weighted fail)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **After evidence:** `docs/after/a11y-contrast/01-hero-en.png`, `docs/after/a11y-contrast/02-game-chips-en.png`
- **Lighthouse ref:** `color-contrast` — white on `#ff7003` ratio 2.77 (need ≥ 4.5)
- **Agent runtime (sec):** 154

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
