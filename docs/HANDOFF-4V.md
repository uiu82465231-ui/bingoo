# STARLiT — Handoff (Phase 4V-I: Art Integration, Audio, Visual Quality, Closed Alpha Prep)

| Field | Value |
|---|---|
| Base | `aa0e86b` (4U release, gameplay `7cc0f93`) |
| Branch | `claude/starlit-phase-4v-art-integration` → merged into `playtest` after QA |
| Final SHA | see the bottom of this file (filled after deploy) |
| Phase 5 | **not started** |

## What 4V delivered (by checkpoint)

| Checkpoint | Delivered | Status |
|---|---|---|
| V0 baseline + audit | baseline green (3272 / 0 + 19 QA); memory audit 300 loads (no leak; 4U +2.6 MB drift was cold start); Neravoss benchmark fixed (boss must spawn + engage) | DONE |
| V1 asset production system | 131 stable slots, `AssetLibrary4V`, importer / validator / installer, IMAGE-PRODUCTION-4V batches A–I with prompts + acceptance | DONE · art PENDING |
| V2 player / weapons / armour / tools | slots + runtime switching (explorer sheet, weapon 80×32, held tools by best owned tool, cut / harvest poses); 8 procedural tool fallbacks | ART INTEGRATION READY · PENDING ART |
| V3 Lumen / Emberling / species / evolution | Lumen sheet slot, wildlife sheets, 36 per-form evolution slots used by `form_texture` | ART INTEGRATION READY · PENDING ART |
| V4 Guardians | 18 pose slots, all-6-or-none rule; telegraph shapes, timing, hitboxes, rewards untouched | ART INTEGRATION READY · PENDING ART |
| V5 environment | 31 environment slots (E–G) with prompts; before / after screenshot pair at the Ship Landing (same camera) | PENDING ART |
| V6 ship / industry / capsule | 10 slots (H); capsule hint fixed | PENDING ART |
| V7 animation integration | fallback by stable id, state slicing, per-slot scale, import-time validation, CI `--self-test` + table diff | DONE |
| V8 audio | 8 buses + routing + per-bus voice limits, 8 volume rows (persisted), Music Director (9 contexts, crossfade, victory, focus pause), 6 ambience beds, 10 new event sounds, AUDIO-ASSET-MANIFEST | system DONE · music PENDING AUDIO |
| V9 UX | starter bag 5 / expansion 8 (evaluated, save-compatible), automatic tips (11 dead tips revived), Guardian tracker x/3, HUD layout + icons, Diagnostics export, resolution QA | DONE |
| V10 QA | 4V QA + 3 integration suites + Web 22 steps + benchmark_4v + memory soak + 31 screenshots | see TESTING-4V / PERFORMANCE-4V |
| V11 package | ALPHA-PLAYER-GUIDE, ALPHA-FEEDBACK-TEMPLATE, Windows export (local, unsigned), CI wiring, docs, merge + deploy | see below |

## Where things live

- **Art:**
  - `data/definitions/asset_slots_4v.json` and `tools/art/make_asset_slots_4v.py`;
  - `scripts/game/asset_library_4v.gd`;
  - `tools/art/import_assets_4v.py`;
  - `tools/art/paint_tools_4u.py` and `tools/art/paint_icons_4v.py`.
- **Audio:**
  - `scripts/audio/audio_buses_4v.gd`, `scripts/audio/music_director_4v.gd`, `scripts/audio/sfx_synth.gd`;
  - `SettingsState` per-bus volumes.
- **UX:**
  - `ExperienceState.auto_tips`, `GuardianState.progress_summary`;
  - `Hud1B` (tracker, wrapping bag, icons);
  - `scripts/game/diagnostics_4v.gd`, `MainMenuOverlay` (Diagnostics, volume rows).
- **QA view:** `window.__starlit.presentation_4v`.

## Rules for the next agent

- Ask for art by slot id only (`AssetLibrary4V`). Never load a 4V target path directly.
- Never mark a slot delivered without the importer PASS and a register row. Placeholders are not final art.
- Gameplay timing never reads animation (AGENTS).
- Bag size is derived (tuning + `cargo_level`), never saved. Tests about 1B full-bag rules pin `bag.slots = 3`.
- New sounds:
  - pick a kind and check that `AudioBuses4V.bus_for_kind` routes it correctly;
  - never create AudioStreamPlayers for music or ambience outside the director.
- Prefer state tips through `AUTO_TIP_ORDER`. Event tips need a call where the event happens, and every tip must
  have a trigger (the test enforces it).

## Open items

- **PENDING ART:** 131 / 131 slots (IMAGE-PRODUCTION-4V).
- **PENDING AUDIO:** 9 music tracks, 6 ambience beds and the creature voices (AUDIO-ASSET-MANIFEST).
- **PENDING HARDWARE:** RTX 3050 run with `tools/qa/benchmark_4v.gd -- 10 high`, and the Windows build launch test.
- **PENDING HUMAN REVIEW:** 30-minute fresh-save human playtest, art direction and loudness balance.

## Deployment status

| Item | Value |
|---|---|
| Gameplay / QA commit deployed | `bbc6cf4` (fast-forward of `playtest` from `aa0e86b`) |
| CI run | 48058761036: **success**. `build-and-headless` and 10 Web QA groups (incl. new `alpha-4v`) passed, then deploy |
| gh-pages `build-info.json` | `sha` = `bbc6cf4d8460c1439493fca938e38a3830f5052d`, built 2026-12-08T12:21:33Z (read through the GitHub API) |
| Live check | the public github.io host is not reachable from the agent container, so the **gh-pages tree was served locally**. build-info and the in-game F3 SHA both show `bbc6cf4…`; WASD works; 0 console errors. Screenshot 31 |
| Windows | local export `STARLiT.exe` (126 MB, PE32+, embedded pck, sha256 `e817f05d…20aa6`), unsigned, **not launched on Windows** (no Windows / Wine here): PENDING HARDWARE |
| Docs-only commits after the deploy | these handoff lines and screenshot 31; CI re-runs on push and does not change gameplay |
