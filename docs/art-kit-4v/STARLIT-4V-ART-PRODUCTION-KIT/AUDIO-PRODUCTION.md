# Audio Production Brief

An image generator cannot produce this. Give this brief to a composer, a sound designer or a licensed audio source.
Source: `docs/AUDIO-ASSET-MANIFEST.md` and `docs/AUDIO-DIRECTOR-4V.md`.

Licence: original or commercially licensed for a paid PC + Web release; record author, licence and date in `docs/ASSET-REGISTER-4V.md`. No audio is delivered yet: everything below is **PENDING AUDIO**. Until a file exists, the game plays synthesised placeholder loops.

## Music: 9 files (wired)

Format: OGG Vorbis, 44.1 kHz stereo, seamless whole-file loop, about -16 LUFS integrated, peak at or below -1 dBTP.
Path: `assets/audio/music_4v/<context>.ogg`. The Music Director uses the file as soon as it exists.

| Context (filename) | Length | Brief |
|---|---|---|
| `main_menu.ogg` | 2-3 min loop | slow pads, glassy bells, distant choir, hopeful |
| `ship_hub.ogg` | 2 min loop | warm low synth, soft mechanical percussion |
| `forest.ogg` | 3-4 min | mysterious, airy, bioluminescent plucks, long gaps |
| `wetlands.ogg` | 3 min | watery arpeggios, soft marimba, mist pads |
| `crystal_highlands.ogg` | 3 min | resonant crystal tones, open fifths |
| `underground.ogg` | 3 min | low drones, sparse, distant hum |
| `underwater.ogg` | 3 min | muffled pads, whale-like calls, slow pulse |
| `guardian_combat.ogg` | 2 min loop | driving percussion, tension (crossfades in within 0.7 s) |
| `victory.ogg` | 7-12 s | bright, resolving; the game plays a 7 s window |

## Ambience beds: 6 files (wired)

Format: OGG Vorbis, 44.1 kHz stereo, seamless loop, 30-90 s, about -24 LUFS. Path: `assets/audio/ambience_4v/<id>.ogg`.

| Id (filename) | Content |
|---|---|
| `ship_hub.ogg` | 60 Hz hum, vents, soft servo ticks |
| `forest.ogg` | night insects, leaf rustle, distant calls |
| `wetlands.ogg` | water lapping, drips, frog-like chirps |
| `crystal_highlands.ogg` | airy wind, glassy resonance |
| `underground.ogg` | low drone, cave drips, far rumble |
| `underwater.ogg` | muffled rumble, bubbles, distant whale calls |

## Creature voices: NOT wired

Six species x idle / alert / attack / hurt / feed / rest, 0.3-1.2 s each, OGG mono, convention `assets/audio/sfx_4v/creature_<species>_<state>.ogg`. The game has **no loader for these files yet**; delivering them needs an integration task.

## Known gap that affects delivery of music

The Music Director loads a track with `load(path)` and does not set looping in code. In Godot an OGG loops only if its **Loop** import option is on. After adding each file, select it in the editor Import dock, tick **Loop**, press Reimport, and commit the generated `.ogg.import` file; otherwise the music plays once and stops. (A one-line code change would remove this step; it has not been made.)

## Checks

`godot --headless --path . --editor --import`, then `STARLIT_TEST_ONLY=test_audio_4v godot --headless --path . --script res://tests/run_tests.gd`. In game, the Diagnostics screen shows `music: <context> (track)` when a delivered file is in use and `(synth placeholder)` otherwise. Loudness balance between buses is **PENDING HUMAN REVIEW**.
