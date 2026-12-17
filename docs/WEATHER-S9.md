# Sprint 9 — Bioluminescent Night & Spore Rain

Rules: `scripts/game/weather_s9.gd` (`WeatherS9`, `state.weather9`, no nodes, whole-ms timers, deterministic from the world seed).
Scene: `scripts/world/weather_controller_s9.gd` (`ForestLanding.weather_ctl`, node `WeatherCtlS9`), HUD badge in `Hud1B`
(`set_weather_badge`), crop boost in `FarmingState.tick_ms(dt_ms, raining, growth_pm)`. Tests:
`tests/integration/test_sprint9_spore_weather.gd`.

## 1. Weather state machine (`WeatherS9`)
| Kind | Look | Gameplay |
| --- | --- | --- |
| `clear` (default) | the usual indigo night | nothing changes |
| `spore_rain` | falling mint spores, soft depth fog (spore mist), brighter glow | crops grow **1.5x** |
| `starfall` | drifting starlit motes, clear sky, brightest glow | none (survey feel) |

* Segments alternate: even `cycle_idx` = clear, odd = an event (60 % spore rain, 40 % starfall).
* `kind_for(seed, idx)` and `duration_for(seed, idx)` depend only on the world seed (`state.planet.world_seed`) and the index.
  The same seed always gives the same weather, whatever the tick step size.
* Segment 0 is a 15 min opening clear window (`OPENING_CLEAR_MS`). A new game, and every older test, starts clear.
* Later clear windows last 8–14 min, events 2.5–4.5 min.
* `tick(dt_ms, world_seed)` runs from `GameState1B.tick` on the home planet only. The Spore moon has no S9 weather; the clock
  pauses there.
* `force_weather(kind, duration_ms)` replaces the current segment (tests / QA). Afterwards the cycle continues with the next
  index. It refuses an unknown kind or a length outside 1..3 600 000 ms.
* Queries:
  * `crop_growth_pm()` / `crop_growth_mult()`: 1000 / 1.0, or 1500 / 1.5 in spore rain.
  * `glow_intensity()`: 0..1 (spore rain 0.6, starfall 0.9).
  * `fog_density()`: 0..1, spore rain only.
  * Both ease in over the first 8 s of an event and out over its last 8 s (`event_ease`).

## 2. Crop boost
`FarmingState.tick_ms(dt_ms, raining, growth_pm := 1000)` scales growth only; watering timers keep real time. The remainder
is kept in permille² · ms, so `growth_pm = 1000` gives exactly the pre-Sprint 9 result, and 1500 gives
`effective_ms = dt_ms * 3 / 2` with sub-ms carry. `GameState1B.tick` passes `weather9.crop_growth_pm()`. Direct `tick_ms`
calls, as in the Sprint 3 suites, stay at 1.0x. The Farm Plot label shows `Spore rain x1.5` and a countdown at the current
speed.

## 3. Bioluminescence, spore mist, motes, HUD
* **Glow is material-only (no light nodes).** The controller brightens two shared materials:
  * `WorldMeshBuilderS5.glow_material()` ("S5Glow"): crystal and ore outcrops, glowing bushes, tree glow tips, mushroom rings.
  * `MegafaunaMeshS7.glow_material()` ("S7MegaGlow", new): Canopy Titan back mushrooms and antler fronds, Sky Leviathan wing rims,
    spots and tendrils, Basalt Behemoth crystal spines.

  Both are unshaded. The Compatibility renderer skips `EMISSION` in unshaded mode (`drivers/gles3/shaders/scene.glsl`:
  `frag_color = vec4(albedo, alpha)`), so `emission_energy_multiplier` would have no effect. The boost is the materials'
  `albedo_color`, an HDR multiplier over the vertex colours.
  * World level: `1 + 0.5 · glow · phase`. Megafauna level: `1 + 0.8 · glow · phase`, so the giants are the landmarks.
  * `phase` is 1.0 in deep night, 0.8 at blue dusk and 0.6 at misty dawn (`PlanetState.light_phase()`).
  * A material is written only when its level moves more than 0.01 (`glow_writes`). Clear weather writes nothing.
  * Both glow materials set `disable_fog`, so glowing giants and outcrops stay visible through the spore mist.
* **Spore mist** (spore rain): the controller turns on depth fog in the forest `WorldEnvironment` (begin 24 m, end 46 m from the
  camera; density up to 0.42; teal). The view's far edges mist first. The base fog settings are saved at setup and restored
  exactly. `PlanetController` never touches fog.
* **Motes:** one `CPUParticles3D` (`WeatherMotesS9`) 6 m above the explorer: mint spores in spore rain, pale-gold sparks in
  starfall. The count follows the 4U graphics preset: low 12, medium 40, high 80. `amount` is set only when the preset or the
  kind changes.
* **HUD:** the badge `WeatherBadgeS9` in the status panel (a colour dot and a line such as `Spore Rain · 3m · crops x1.5`)
  shows while an event is active on the home planet, and stays visible aboard the ship.
* **Toast:** a short toast plays when the weather changes on the home planet. It waits while a modal or menu is open
  (`combat_paused()`), during a Guardian fight or other combat (`BeaconController4U.in_combat()`), and while another toast is
  showing.
* **Audio:** a soft ambient cue every 3.6 s while an event is visible (`ambient_rain` / `ambient_wind` on the Ambient bus). It
  goes through `SfxSynth` voice limits and the Settings volume and mute.
* **Suppression:** fog and motes are off and the glow materials return to 1.0:
  * aboard the ship (`location != "planet"`);
  * underground (cave, L-1..L-5, dungeons);
  * on the Spore moon.

  They come back on the way out.

## SaveV3 block `weather_s9` (optional, strict)
`{version: 1, kind, remaining_ms, cycle_idx}`. It is written only when the state is not the fresh-game default (the opening
clear window untouched).

Refused, and the whole save with it:
* unknown or missing fields;
* an unknown kind;
* a fractional, zero, negative or over-1 h `remaining_ms`;
* a negative `cycle_idx`.

Older saves have no block and load with the fresh clear window.

## Performance guardrails
* 0 `OmniLight3D` / `SpotLight3D`. The controller owns only the particle node and adds no `MeshInstance3D`, `Sprite3D` or
  `ForestProp`, so `OcclusionFadeController._on_node_added` never schedules a rescan.
* No per-prop loops. Clear weather costs a few float compares per frame. Materials and fog are written only on change.
* No new item ids. The resource-graph audit is unchanged (0 cycles).
