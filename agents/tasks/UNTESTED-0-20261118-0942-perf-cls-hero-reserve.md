# FEAT: Reduce hero CLS (reserve space)

## Meta
- **Status:** UNTESTED
- **Redmine:** #8471
- **Priority:** P1 (only weighted Performance drag; also Agentic CLS)
- **Production URL:** https://rtf.de
- **Preview URL:** https://rtf.amvara.de
- **Before evidence:** `docs/before/01-hero-en.png`, `docs/before/02-page-en.md` if present, else `docs/before/02-page-en.png`
- **Lighthouse ref:** CLS 0.197 — culprits `.hero-copy`, `.hero-sub`
- **Agent runtime (sec):** 381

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

## Acceptance
- Hero CLS culprits largely gone or CLS ≤ 0.1 on a clean Lighthouse desktop run.
- Visual match to before (aside from intentional reserved space); preview promoted; local commit.

## Coder result
- Confirmed `docs/before/` present before edits.
- Reserved hero layout space in `assets/site.css`: `.hero-copy`, `.hero-sub`, `.hero h1`, `.hero-facts`, `.fact` / `.value` / `.label`; `#robot3d.stage` min-height + `contain` so canvas mount does not resize the panel.
- Self-hosted font CLS: `<link rel=preload>` for Bebas/DM Sans latin; `font-display: optional`; metric-matched local fallbacks (`Bebas Neue Fallback`, `DM Sans Fallback`). No CDN / Google Fonts.
- Local CDP cold-load CLS ≈ **0.0001** (vs Lighthouse before **0.197**). Residual: tiny `.fact` fill from snapshot.
- EN↔DE: reserved heights keep hero-copy delta **0**. Mobile 375: no horizontal overflow.
- After evidence: `docs/after/cls-hero/` (shots + `00-cls-note.txt`).
- Promoted allowlisted `index.html` + `assets/site.css` → `../rtf_de/www/` (rsync; no deletes of `../rtf_de/data/`).
- Issue id `0`; no `gitlab-issue.sh` in this repo — skipped GL/GH label scripts.
- **Commit:** left for committer role; **do not push**.

## Testing instructions (for tester)
1. Serve locally: `python3 -m http.server 8080 --bind 127.0.0.1` from repo root (or hard-reload https://rtf.amvara.de/).
2. Open `http://127.0.0.1:8080/index.html` — hard reload; watch hero for visible jump when fonts / stats / 3D appear (should be none / negligible).
3. Lighthouse desktop (clean profile, no extensions): CLS clearly improved vs 0.197; ideally ≤ 0.1. Ignore chrome-extension noise.
4. Toggle EN↔DE — hero should not jump large amounts (reserved slots).
5. Compare `docs/before/` vs `docs/after/cls-hero/`; mobile ~375px no overflow.
6. Grep clean of `cdn.jsdelivr` / `fonts.googleapis` / `fonts.gstatic` / `unpkg.com`.
7. Confirm `../rtf_de/www/index.html` has font preloads and `../rtf_de/www/assets/site.css` has `font-display: optional` + hero min-heights.
8. Committer commits as Luipy56; **do not push**.

