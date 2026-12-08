# STARLiT — Audio Director (Phase 4V)

Status: **SYSTEM COMPLETE · MUSIC PENDING AUDIO.** The buses, routing, voice limits, context switching, crossfades,
ambience beds and settings are implemented and tested. The music you hear is a **synthesised placeholder loop per
context**. It is not final music, and no licensed or composed track is in the repository. See
`AUDIO-ASSET-MANIFEST.md` for the files that replace it.

## Buses (`scripts/audio/audio_buses_4v.gd`, `AudioBuses4V`)

The project has no `default_bus_layout.tres`; `AudioBuses4V.ensure()` creates the buses at runtime (idempotent) the
first time settings are applied:

```
Master ─┬─ Music      (MusicDirector4V: MusicA / MusicB)
        ├─ Ambient    (MusicDirector4V: AmbA / AmbB · weather kinds ambient_*)
        ├─ UI         (ui_* kinds)
        └─ SFX ─┬─ Combat     (wpn_*, gdn_*, hit_*, ore_hit, raid_alarm)
                ├─ Creature   (lumen_chime, capture, creature_call)
                └─ Industrial (machine_hum, lift_whir, shipyard_weld, switch_clack, blueprint_stamp, craft_done)
```

Everything else (deposit, pod_open, discovery, beacon_travel, level_up, victory_sting…) plays on SFX.
Turning SFX down also turns down Combat, Creature and Industrial, because those three send into SFX.

## Volumes and settings

`SettingsState` keeps one 0–100 value per bus: `master_vol`, `music_vol`, `ambient_vol`, `sfx_vol`, `combat_vol`,
`ui_vol`, `creature_vol` and `industrial_vol`. `volume_for(bus)` and `set_volume(bus, pct)` read and set them.
`apply_to_engine()` calls `AudioBuses4V.apply()`: 0 % mutes the bus, and any other value sets
`linear_to_db(pct / 100)`.

The values are saved to `user://starlit_settings.json` (Web: `localStorage`). A 4Q/4U settings file loads
unchanged: the three new sub-bus values take their defaults (85 / 80 / 70).

Settings screen (Esc → Settings): eight rows, each with −10 % and +10 % buttons. A change applies and saves at once
and plays `ui_click` on the UI bus.
- Master keeps the old button names `Menu_vol_down` and `Menu_vol_up`, so the 4Q–4U Web tests still pass.
- The other rows are named `Menu_vol_<bus>_down` and `Menu_vol_<bus>_up`.

## Voice limits (`SfxSynth.admit`)

| Limit | Value |
|---|---|
| All voices | 8 (`MAX_VOICES`, unchanged from 4U) |
| Combat | 5 |
| SFX | 4 |
| UI / Creature / Industrial / Ambient | 2 each |
| Repeat guard | the same kind may start at most once per 45 ms; a multi-ray shotgun or chain arc gives one sound, not five |
| Music / Ambient players | exactly 2 + 2, owned by the director and never created per event |

Counters for QA (all are kept in headless runs too):
- `requests` (per kind) and `bus_requests` (per bus);
- `dropped` (refused by a limit) and `guarded` (refused by the repeat guard);
- `peak_voices` and `active_voices()`.

Each admitted voice is released exactly once: when it finishes, or when its parent leaves the tree mid-sound.

## Music Director (`scripts/audio/music_director_4v.gd`, `MusicDirector4V`)

`ForestLanding` creates one director (`scene.music`) and calls `music.tick(delta)` from `_process`.

### Context precedence (`MusicDirector4V.pick(facts)`, pure)

1. `main_menu`: the Esc menu is open.
2. `victory`: held for 7 s after a Guardian's `defeated` signal.
3. `guardian_combat`: a Guardian (or AETHRON underground) is engaged (`is_engaged()`).
4. `underwater`: diving (`state.uw.diving`).
5. `underground`: Luminous Cavern, underground layers or a dungeon.
6. `ship_hub`: `state.location == "ship"`.
7. Biome at the explorer's position:
   - west of the Frontier gate is `forest`;
   - in the Frontier, the first band of chunks is forest, wetlands and highlands, and after that `FrontierState.biome_at`;
   - the Spore moon uses `wetlands`.

Ambience follows rules 4–7 only. The location bed therefore keeps playing under the menu, fight and victory
music.

### Crossfade

On a context change the back player starts the new loop and the two gains move linearly:
- 2.0 s for most changes;
- 0.7 s when a Guardian fight starts.

The old player stops once it is silent. Repeating the current context does nothing, so a context never plays
twice and `switches` does not count it.

Twelve rapid switches still leave exactly four players, with one music gain at 1 and the other at 0. This is
verified in `test_audio_4v`.

### Loops

For each context the director first looks for `res://assets/audio/music_4v/<context>.ogg` (ambience:
`res://assets/audio/ambience_4v/<id>.ogg`). When the file exists it is used, and `report().music_source` is
`"track"`.

Otherwise it builds an 8 s placeholder loop at 16 kHz mono:
- **Music:** a chord pad with per-voice LFO swells and bell plinks. Guardian combat adds a 16-beat pulse.
  The darkness setting is a one-pole low-pass.
- **Ambience:** filtered noise with a gust LFO, a hum (ship, underground, underwater) and seeded drips or chirps
  (wetlands, forest, cave).

Frequencies are snapped to whole cycles per loop. The 0.25 s tail is folded onto the start with an equal-power
crossfade, so the loop point does not click: the measured seam jump is under 3 000 of 32 767.

Loops are built one at a time under a 1.5 ms per-frame budget (500-sample slices, `GEN_BUDGET_US`), so changing
context never causes a hitch, even in a software-rendered browser. The old context keeps playing until the new
loop is ready. A full loop takes about 160 ms to build in one go on the CI
container.

Headless runs build nothing (`report().music_source == "silent (headless)"`) but run the same state machine.
QA can force synthesis with `force_synth` or `build_now(key)`.

### Focus

When the window loses focus (`NOTIFICATION_APPLICATION_FOCUS_OUT`) music and ambience pause where they are, and
they resume when focus returns. SFX are short and are not paused.

## Event sounds added in 4V

| Kind | Bus | Trigger |
|---|---|---|
| `ui_open` / `ui_close` | UI | Esc menu open / close |
| `ui_click` | UI | volume buttons |
| `discovery` | SFX | a new discovery is spotted (`ExplorationController4T`) |
| `beacon_travel` | SFX | arrival after beacon fast travel (was `deposit`) |
| `craft_done` | Industrial | crafting in the 4J workbench (was `lumen_chime`) |
| `capture` | Creature | a creature is captured |
| `raid_alarm` | Combat | Ashen raid warning |
| `victory_sting`, `level_up`, `creature_call` | SFX / Creature | synthesised and routed; available for the delivered audio pass |

## Debug / QA

`scene.music.report()` returns:
- `context`, `ambience`, `switches`, `victory_left`;
- `players` (always 4), `playing`;
- `music_gain`, `amb_gain`;
- `music_source`, `ambience_source`, `building`, `focus_paused`.

`SfxSynth.active_voices()` is the "active audio voices" metric in `benchmark_4v`.

Tests: `tests/integration/test_audio_4v.gd` covers buses, routing, voices, precedence, loops, scene switching,
focus, the Guardian signal and the Settings rows.
