# STARLiT — Audio Asset Manifest (Phase 4V)

Every sound the game plays, where it comes from, and what replaces it. Status values:

- **SYNTH (FINAL-OK):** procedural `SfxSynth` sound, project-owned, acceptable for the closed alpha.
- **SYNTH PLACEHOLDER:** procedural stand-in that must be replaced before a commercial release.
- **PENDING AUDIO:** no file yet. The game uses the placeholder until the file below is delivered.
- **DELIVERED:** a file exists at the listed path. None so far.

Licence rule: only original or commercially licensed audio cleared for a paid PC + Web release. Record the
author, licence and source in `ASSET-REGISTER-4V.md`. No third-party audio is in the repository today.
`assets/audio/ambient_settlement_4o.wav` was made for the project in 4O.

## Music: all PENDING AUDIO (synth placeholder in game)

Format: OGG Vorbis, 44.1 kHz stereo, loop enabled at import (whole-file loop), -16 LUFS integrated, peak ≤ -1 dBTP.
Drop the file at the path and the Music Director uses it on the next scene load (`report().music_source == "track"`).

| Context | File | Length | Brief | Status |
|---|---|---|---|---|
| Main Menu | `assets/audio/music_4v/main_menu.ogg` | 2–3 min loop | slow pads, glassy bells, distant choir, hopeful | PENDING AUDIO |
| Ship Hub | `assets/audio/music_4v/ship_hub.ogg` | 2 min loop | warm low synth, soft mechanical percussion | PENDING AUDIO |
| Forest | `assets/audio/music_4v/forest.ogg` | 3–4 min | mysterious, airy, bioluminescent plucks, long gaps | PENDING AUDIO |
| Wetlands | `assets/audio/music_4v/wetlands.ogg` | 3 min | watery arpeggios, soft marimba, mist pads | PENDING AUDIO |
| Crystal Highlands | `assets/audio/music_4v/crystal_highlands.ogg` | 3 min | resonant crystal tones, open fifths | PENDING AUDIO |
| Underground | `assets/audio/music_4v/underground.ogg` | 3 min | low drones, sparse, distant hum | PENDING AUDIO |
| Underwater | `assets/audio/music_4v/underwater.ogg` | 3 min | muffled pads, whale-like calls, slow pulse | PENDING AUDIO |
| Guardian Combat | `assets/audio/music_4v/guardian_combat.ogg` | 2 min loop | driving percussion, tension | PENDING AUDIO |
| Victory | `assets/audio/music_4v/victory.ogg` | 7–12 s | bright, resolving | PENDING AUDIO |

The director plays the victory file in a 7 s window, so a longer file is cut by the crossfade.
Per-Guardian battle themes (Vespara / Kryolith / Neravoss) are a later extension: the context would become
`guardian_combat_<id>` with the generic file as fallback.

## Ambience beds: PENDING AUDIO (synth placeholder in game)

Format: OGG Vorbis, 44.1 kHz stereo, seamless loop, 30–90 s, -24 LUFS.

| Bed | File | Content | Status |
|---|---|---|---|
| Ship Hub | `assets/audio/ambience_4v/ship_hub.ogg` | 60 Hz hum, vents, soft servo ticks | PENDING AUDIO |
| Forest | `assets/audio/ambience_4v/forest.ogg` | night insects, leaf rustle, distant calls | PENDING AUDIO |
| Wetlands | `assets/audio/ambience_4v/wetlands.ogg` | water lapping, drips, frog-like chirps | PENDING AUDIO |
| Crystal Highlands | `assets/audio/ambience_4v/crystal_highlands.ogg` | airy wind, glassy resonance | PENDING AUDIO |
| Underground | `assets/audio/ambience_4v/underground.ogg` | low drone, cave drips, far rumble | PENDING AUDIO |
| Underwater | `assets/audio/ambience_4v/underwater.ogg` | muffled rumble, bubbles, distant whale calls | PENDING AUDIO |
| Weather overlays | `ambient_rain`, `ambient_wind` | `SfxSynth` (4N) | SYNTH (FINAL-OK) |
| Settlement | `assets/audio/ambient_settlement_4o.wav` | 4O loop, distance-attenuated | project-owned |

## Sound effects (`SfxSynth`, all procedural)

| Group | Kinds | Bus | Status |
|---|---|---|---|
| Weapons | `wpn_pulse`, `wpn_shotgun`, `wpn_lance`, `wpn_venom`, `wpn_arc`, `wpn_blade`, `wpn_tidal` | Combat | SYNTH (FINAL-OK for alpha) |
| Guardian cues | `gdn_vespara_warn`, `gdn_kryolith_warn`, `gdn_neravoss_warn` | Combat | SYNTH (FINAL-OK for alpha) |
| Impacts | `ore_hit`, `hit_wood`, `hit_crystal`, `hit_organic` | Combat | SYNTH (FINAL-OK for alpha) |
| Raid | `raid_alarm` | Combat | SYNTH |
| UI | `ui_open`, `ui_close`, `ui_click` | UI | SYNTH |
| Creatures | `lumen_chime`, `capture`, `creature_call` | Creature | SYNTH PLACEHOLDER (vocal sets pending) |
| Industry | `machine_hum`, `lift_whir`, `shipyard_weld`, `switch_clack`, `blueprint_stamp`, `craft_done` | Industrial | SYNTH |
| World / events | `pod_open`, `deposit`, `discovery`, `beacon_travel`, `level_up`, `victory_sting` | SFX | SYNTH |

### Creature vocal sets (PENDING AUDIO)

Six species × idle / alert / attack / hurt / feed / rest, 0.3–1.2 s each, OGG mono. They need a per-kind file hook
in `SfxSynth._get_wav` (load `res://assets/audio/sfx_4v/<kind>.ogg` when present). That hook is not built yet
because no files exist. Path convention: `assets/audio/sfx_4v/creature_<species>_<state>.ogg`.

## Verification

- `tests/integration/test_audio_4v.gd`: buses, routing table above, voice limits, director, loops, settings.
- `scene.music.report()`: `music_source` / `ambience_source` show `track` or `synth placeholder` per context.
- In-game listening on real speakers has not been done by an agent (headless container, no audio device):
  **PENDING HUMAN REVIEW** of loudness balance between buses.
