# STARLiT — Asset Register (Phase 4V)

Provenance of everything 4V added, and the status of every production slot. No third-party, AI-generated or
licensed asset entered the repository in 4V. Everything below is procedural and made by project tools, so the
project owns it.

## Added in 4V

| Asset | Files | Made by | Status |
|---|---|---|---|
| Held tool sprites (8 tools × base + glow, 40×16) | `assets/sprites/tools_4u/*.png` | `tools/art/paint_tools_4u.py` (procedural pixel art) | INTEGRATED as the fallback for slots `tool.*` · placeholder quality |
| Early-route item icons (7, 48×48) | `assets/sprites/icons_4v/icon_{fruit_forest,water_clean,trail_ration,survey_part,egg_ember,egg_shard,ore_spore}.png` | `tools/art/paint_icons_4v.py` | INTEGRATED (HUD bag) · placeholder quality |
| UI / event sounds (10 kinds) | none (synthesised at runtime) | `SfxSynth` | INTEGRATED · SYNTH |
| Music loops (9 contexts) | none (synthesised at runtime, 8 s, 16 kHz) | `MusicDirector4V` | INTEGRATED as **SYNTH PLACEHOLDER**, not final music |
| Ambience beds (6) | none (synthesised at runtime) | `MusicDirector4V` | INTEGRATED as **SYNTH PLACEHOLDER** |

The 4R Guardian item icons and 4S sandbox icons were already in the repository (registered in 4R / 4S). 4V only
loads them into the HUD bag.

## Production slots (`data/definitions/asset_slots_4v.json`)

| Batch | Slots | Delivered | Status | Shown in game today |
|---|---|---|---|---|
| A player / Lumen sheets | 3 | 0 | PENDING ART | 4D frames |
| B weapons + tools | 15 | 0 | PENDING ART | 4U weapons, 4V tool fallbacks |
| C wildlife + 36 evolution forms | 42 | 0 | PENDING ART | starlit_night / 4L-II form sprites |
| D Guardian poses | 18 | 0 | PENDING ART | night-pack Guardians |
| E forest / wetlands props | 17 | 0 | PENDING ART | existing `starlit_night` props (no slot fallback) |
| F crystal / cave kits | 10 | 0 | PENDING ART | existing kits |
| G aquatic reef | 4 | 0 | PENDING ART | existing reef |
| H ship rooms + machines | 10 | 0 | PENDING ART | 4P / 4M sprites |
| I UI icons + VFX | 12 | 0 | PENDING ART | existing icons / particles |
| **Total** | **131** | **0** | | |

Live status: `python3 tools/art/import_assets_4v.py --status`.

## Recording a delivery (template)

| Slot id | File | Author / tool | Licence | Date | Importer result | Status |
|---|---|---|---|---|---|---|
| e.g. `weapon.pulse_rifle` | `assets/sprites/weapons_4v/pulse_rifle.png` | | | | PASS | IMPORTED → INTEGRATED |

Rules:
- Only original or commercially licensed work for a paid PC + Web release.
- Keep the source files outside the repository.
- If an AI image tool is used, record the tool, the account and its licence terms.
- Concept art never goes into the game folders.

## Music / audio

See `AUDIO-ASSET-MANIFEST.md`. Every music and ambience file is PENDING AUDIO.
