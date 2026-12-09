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
| Final deployed SHA | **`ee9aada`** (`playtest` fast-forwarded from `aa0e86b`) |
| CI run | **48180437356: success.** `build-and-headless`, all 10 Web QA groups (incl. `alpha-4v` and `boot-save-frontier`), deploy |
| Earlier runs | 48058761036 (`bbc6cf4`): success, deployed. 48066932698 (`45372e9`, docs only): `boot-save-frontier` failed on 3 attempts. Two-tab Web save test slow on the software-rendered runner → 4V-16, time-budgeted placeholder loop building, fixed in `ee9aada` |
| gh-pages `build-info.json` | `sha` = `ee9aadab65c32c88eb7111256e127cb797e7a30c` (read through the GitHub API) |
| Live check | the public github.io host is not reachable from the agent container, so the **gh-pages tree was served locally**. build-info and the in-game F3 SHA both show `ee9aada…`; WASD works; 0 console errors. Screenshot 31 |
| Windows | local export `STARLiT.exe` (126 MB, PE32+, embedded pck), unsigned, **not launched on Windows** (no Windows / Wine here): PENDING HARDWARE |
| After the deploy | this handoff section + screenshot 31 are committed to the feature branch only, so `playtest` stays on the verified `ee9aada` |

## Findings from the art kit export (task V2-01)

`tools/art/make_art_kit_4v.py` exports the 131 slots as `docs/art-kit-4v/STARLIT-4V-ART-PRODUCTION-KIT/` (+ `.zip`). Building it
exposed gaps in the 4V art hand-off that earlier 4V text did not state. Nothing was fixed here (V2-01 is spec export only):

1. **60 of 131 slots have no runtime consumer**: `player.explorer_back`, the 6 `wildlife.*` sheets and all of batches E–I. The `integration`
   field of the E–I slots in the manifest ("opt-in by slot id") describes code that does not exist. Delivered files would install but show nothing.
2. **Glow masks**: the importer requires `_glow.png` for all 131 slots (262 files); the game reads glow only for `weapon.*` and `guardian.*` (25 slots).
3. **Explorer `melee` (6) and `mount` (4) rows** are required by the importer but no code selects those states.
4. **Spec conflicts**: `env.cave.l*_kit` text says "4 props in one row" but the slot is one 128x128 cell; `vfx.1..4` text says "6 frames in a row" but the slot is one
   64x64 cell, and its files are the bare `1.png`..`4.png`. Subjects of grouped slots (rooms, machines, UI icons, VFX, cave kits, reef pieces) are only implied by listed order.
5. **Music loop**: `MusicDirector4V` loads delivered `.ogg` files without setting `loop`; the **Loop** import option must be ticked per file (a one-line code change would remove this).
6. `ART-BIBLE-4U` section 4 still lists the older 256-px canvases; the 4V slot sizes are the ones the importer enforces.
