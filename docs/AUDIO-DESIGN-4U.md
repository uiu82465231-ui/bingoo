# STARLiT — Audio Design (Phase 4U)

## What is in the game

All runtime sound is synthesised by `scripts/audio/sfx_synth.gd` (`SfxSynth`), except the settlement ambience
loop `assets/audio/ambient_settlement_4o.wav` (made for 4O, project-owned). No third-party audio is used, so
there is no licence risk.

| Group | Kinds | Trigger (4U changes in bold) |
|---|---|---|
| Weapons (7 families) | **`wpn_pulse` short energy pulse · `wpn_shotgun` noise blast + thump · `wpn_lance` resonant detuned beam · `wpn_venom` wobbling organic burst · `wpn_arc` electric crackle · `wpn_blade` rising swoosh · `wpn_tidal` sub-bass pressure sweep + bubbles** | **`PlayerController.fire_at` (was silent before 4U)** |
| Guardian anticipation | **`gdn_vespara_warn` insect chitter swell · `gdn_kryolith_warn` grinding crystal rumble · `gdn_neravoss_warn` deep falling call** | **`GuardianBoss._enter_state(TELEGRAPH)`, same frame as the telegraph shape** |
| Resource impacts | `ore_hit` (metal / rock), **`hit_crystal`, `hit_wood`, `hit_organic`** | **`HarvestController._impact_sound` by item / node type** |
| UI / world | `pod_open`, `lumen_chime`, `deposit`, `switch_clack`, `blueprint_stamp`, `shipyard_weld`, `lift_whir`, `machine_hum` | unchanged |
| Ambience | `ambient_rain`, `ambient_wind` (4N weather), settlement loop (4O, distance-attenuated 3D) | unchanged |

Performance: `MAX_VOICES` 8 (requests over the limit are dropped and counted in `SfxSynth.dropped`),
`play_at_distance` attenuation, waveforms cached per kind, nothing plays in headless runs. QA counts requests per
kind in `SfxSynth.requests` (also headless), which is how `test_presentation_4u` proves the triggers.

Bus layout today: everything on Master (volume + mute in Settings). The 8-bus layout below is the target.

## Not done in 4U (PENDING)

| Item | Status | Note |
|---|---|---|
| Separate buses Music / Ambient / SFX / Combat / UI / Creature / Industrial | PENDING | Settings already stores music/ambient/sfx/ui volumes; buses must be added in `default_bus_layout.tres` and players routed |
| Zone ambience beds (forest insects, wetlands water, highland wind, cave drips, underwater, ship hum) | PENDING ART (audio) | brief below |
| Creature vocal sets (idle / alert / attack / hurt / feed / rest / Lumen) | PENDING ART (audio) | Lumen keeps `lumen_chime` |
| Industrial loops per machine state | PARTIAL | `machine_hum`, `lift_whir` exist; per-state loops pending |
| Music | PENDING — no licensed music in the repository | brief below |
| Crossfades / focus-loss pause / persistence of per-bus volume | PARTIAL | master volume persists (SettingsState); music crossfade needs the music player |

## Music brief (for a composer or a licensed library)

Licence requirement: original or commercially licensed for a paid PC + Web release, stems delivered, credit line
recorded in `ASSET-REGISTER-4U.md`. Format: OGG Vorbis 44.1 kHz stereo, seamless loop points in metadata.

| Cue | Length | Mood / instrumentation | Notes |
|---|---|---|---|
| Main Menu Theme | 2–3 min loop | slow pads, glassy bells, distant choir, hopeful | title over the Ship Landing at night |
| Ship Hub Theme | 2 min loop | warm low synth, soft mechanical percussion, cozy | lower in the mix when crafting |
| Forest Exploration | 3–4 min | mysterious, airy, bioluminescent plucks, long silences | leave gaps for insects / wind |
| Wetlands | 3 min | watery arpeggios, soft marimba, mist pads | rain variant lowers the high end |
| Crystal Highlands | 3 min | resonant crystal tones, open fifths, wind | |
| Underground Ambient | 3 min | low drones, drips, distant hum, sparse | per-layer filter L-1 → L-5 |
| Aquatic Exploration | 3 min | muffled pads, whale-like calls, slow pulse | low-pass when diving deeper |
| Guardian Battle × 3 | 2 min loops + stinger | Vespara: driving percussion + insect textures · Kryolith: heavy taiko + crystal hits · Neravoss: deep brass + choir | start on AWAKENING, crossfade back 4 s after DEFEATED / RESETTING |
| Victory Theme | 10–15 s stinger | bright, resolving | on Guardian defeat + reward pedestal |

Integration plan: one `MusicDirector` node (two `AudioStreamPlayer` for crossfade) reading location / Guardian
state; volume from `SettingsState.music_vol`; pause on focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT`).
