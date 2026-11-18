# FEAT: Fix orange chip / lang-button contrast

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P1 (Accessibility weighted fail)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.png`
- **Lighthouse ref:** `color-contrast` — white on `#ff7003` ratio 2.77 (need ≥ 4.5)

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

## Implementation notes (suggested)
- Options (pick minimal CSS change):
  - Darken orange background for chips/active lang (e.g. deeper orange) with white text, **or**
  - Keep bright orange fill and use near-black text on those chips, **or**
  - Combination for hover/pressed states.
- Verify both light and dark page themes if both exist.
- Re-check computed contrast; do not “fix” by enlarging font alone unless ratio still passes.

## Testing instructions
1. Hard-reload https://rtf.amvara.de/ (and/or local server).
2. Active EN/DE control and `.game-chip` elements: contrast ≥ 4.5:1 (Lighthouse `color-contrast` or axe).
3. Brand still reads as Frox orange; layout/typography match before vs after shots.
4. No new external font/CSS URLs.
5. Committer commits; no push.

## Acceptance
- Lighthouse `color-contrast` PASS for lang button + `.game-chip`.
- Visual parity aside from intentional contrast tweak; preview promoted; local commit.
