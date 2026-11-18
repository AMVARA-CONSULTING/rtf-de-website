# FEAT: Reduce hero CLS (reserve space)

## Meta
- **Status:** FEAT
- **Redmine:** #8471
- **Priority:** P1 (only weighted Performance drag; also Agentic CLS)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.md` if present, else `docs/before/02-page-en.png`
- **Lighthouse ref:** CLS 0.197 — culprits `.hero-copy`, `.hero-sub`

## Goal
Cut Cumulative Layout Shift on the hero so desktop CLS moves well below ~0.1 (target: pass “good” band). Stop `.hero-copy` / `.hero-sub` from jumping when i18n, stats, fonts, or the 3D stage mount.

## Hard constraints
1. Confirm `docs/before/` exists before edits.
2. **Ralf:** no CDN; keep self-hosted fonts/Three; do not load fonts from Google to “fix” CLS.
3. Do not remove the 3D robot or break EN/DE switching.
4. English first; no German authorship in this task.
5. After shots `docs/after/cls-hero/` + note measured CLS if re-run Lighthouse locally.
6. Commit locally; **do not push**. Promote allowlisted paths to `../rtf_de/www/`.

## Implementation notes (suggested)
- Reserve stable `min-height` (or aspect box) on `.hero-copy` and/or `.stage` / `#robot3d` in CSS **before** JS runs.
- Ensure canvas/WebGL mount does not change stage box size (CSS sizes the panel; canvas fills it).
- Avoid late injection that grows `.hero-sub` / facts without reserved space; prefer placeholders with fixed slots for stats.
- `font-display` / font metric overrides only if needed — fonts stay under `assets/fonts/`.
- Do not chase chrome-extension noise from Lighthouse.

## Testing instructions
1. Hard-reload preview; watch hero for visible jump when 3D/stats appear.
2. Lighthouse desktop (clean profile, no extensions): CLS clearly improved vs 0.197; ideally ≤ 0.1.
3. EN↔DE toggle does not cause large layout jump.
4. Before/after screenshots; mobile ~375px no overflow regression.
5. Grep clean of CDN hosts; committer commits; no push.

## Acceptance
- Hero CLS culprits largely gone or CLS ≤ 0.1 on a clean Lighthouse desktop run.
- Visual match to before (aside from intentional reserved space); preview promoted; local commit.
