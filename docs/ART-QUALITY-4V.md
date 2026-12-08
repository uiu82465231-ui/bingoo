# STARLiT — Art Quality (Phase 4V)

## Honest state

**No new painted production art was delivered in 4V.** The environment has no image-generation tool, no GPU and
no artist, and the user's computer was not attached.

4V built what makes delivered art safe and fast to integrate:
- 131 stable slots with prompts and acceptance criteria (IMAGE-PRODUCTION-4V);
- an importer that rejects broken files (ASSET-IMPORT-4V);
- runtime fallback by slot id;
- tests that prove a delivered sheet replaces the old art at the right scale.

The game today shows the same sprite packs as 4U, plus two procedural fallback packs at placeholder quality:
8 held tools and 7 bag icons.

Release label for art: **ART INTEGRATION READY · PENDING ART**. No placeholder is counted as commercial art.

## What an agent did verify visually (rendered screenshots, Xvfb + OpenGL 3, llvmpipe)

| Item | Result |
|---|---|
| HUD at 800×600 / 960×540 / 1280×720 / 1920×1080 | readable; no overlap after the 4V layout fix |
| New bag icons at HUD size | distinct silhouettes and colours, 1-px navy outline like the 4J icons |
| Held tools (40×16) | tier colours read (grey / amber alloy / violet-cyan). Shown only with a delivered explorer sheet, because the 4D mine frames already paint a pick |
| Guardians | each keeps one complete pose set at one scale; no mixed old/new frames possible (all-6 rule) |
| Evolution forms | the 36 4L-II sprites still load through the new per-form slots |

Screenshots: `docs/screenshots/4v/` (31 named shots + extras, captions with SHA / seed / position / renderer).

## Acceptance checklist for delivered art (per file)

1. The importer passes: size, alpha, no background, fringe < 2 %, frames, pivot, glow.
2. In game at 1280×720, at the slot `pixel_size`:
   - the character is about the same height on screen as before (or the change is intended and recorded);
   - the feet sit on the ground at the pivot;
   - nothing jitters between frames.
3. Night lighting: readable silhouette against the indigo ground; bioluminescent accents only where the prompt
   says.
4. The 1-px navy outline is consistent with neighbouring sprites. No white halo on dark ground.
5. Animation: the state's loop has no pop; hit, down and revive poses read at a glance.
6. Guardians: the telegraph pose reads in the same 0.9–1.05 s window as today (shape and timing unchanged).
7. Screenshot before/after at the same spot and camera, added to the slot's register row.
8. An art director signs off: **PENDING HUMAN REVIEW** until then.

## Known visual gaps (carry-over)

- Explorer back view: no frames (`player.explorer_back`).
- On-body armour layers: none; armour shows in the Guardian Arsenal only.
- Mount and ride sprites: none (riding uses the companion sprite).
- Environment slots E–G have no fallback file. Today's props stay until delivery.
