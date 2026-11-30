# STARLiT — Phase 4B survey drone handoff

Branch `feature/starlit-phase-4b-survey-drone` in `uiu82465231-ui/bingoo`, from
`feature/starlit-phase-4a-rover` at `b8f651f`. Not merged or deployed
(waiting for the owner's go-ahead). The gameplay SHA used for QA is in
`docs/TESTING-DRONE.md`.

```sh
git fetch origin feature/starlit-phase-4b-survey-drone
git switch feature/starlit-phase-4b-survey-drone
godot --headless --path . --editor --import
godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd
```

## Play (F5)

1. Survey, then repair the rover at the ROVER BAY (Phase 4A). The **DRONE
   CRADLE** appears next to the bay.
2. **E** at the cradle: set up the drone with 2 battery cells. Sources: battery
   station (Lumen on Work), **C** at the station (2 cyan from the landing
   rocks), the camp trader. The survey reward is not needed.
3. On open ground outside the ship press **G** (the HUD shows `[G] Launch
   drone` only where it works). The explorer waits at the launch point.
4. **WASD** fly (W = up the screen). The HUD prompt shows energy, range and the
   keys usable now. Follow `Scanner signal: N m` east over the quarry, through
   to the hollow north of the pit. **E** scans when `[E] Scan` shows: the hidden
   **Hollow cyan vein** is revealed and pinned.
5. **G** recalls it (it also comes back by itself on low energy or at the
   range limit, and at once if you are hit). The pin stays: beam in the world,
   `PIN · name · distance direction` on its own HUD line.
6. Drive the rover east along the quarry road, through the pit (east of the
   boulder) and the gap into the hollow. Get out, mine the vein (4 cyan), load
   the rover (E at its rear), drive back to the bay, unload into the ship
   locker (E at the rear), and craft a cell at the battery station (C).

## Where things are

| What | Where |
|---|---|
| Rules (no nodes) | `scripts/game/drone_state.gd` (`state.drone`): set-up, scan range, found sites, the one pin, haul/craft progress, SaveV3 `drone` block (strict) |
| Scene side | `scripts/world/drone_controller.gd`: body `Level/ForestRoute/Drone` and pin `Level/ForestRoute/DronePin` (made at runtime), flight, auto return, scan, HUD line, objective chain, site styling |
| Layout | `tools/build_forest_landing.gd`: cradle `Quarry/DroneCradle` (1.6, 0, 7.6), east of the bay, face it to use it; pit north wall gap x 32.5..35.5; chunk `scenes/world/quarry_hollow.tscn` (x 28..36, z -11..-2) streamed by `RoverController`; second floor shape `Quarry/Floor/HollowShape` |
| Player | `PlayerController.begin_remote/end_remote/remote_control`: no input while flying; afterwards held move/shoot keys need a release |
| Streaming | `ForestLanding.stream_distance(area)`: nearest of the explorer (or the driven rover) and a flying drone; used by the River Glade, survey and quarry streamers |
| Input | `drone` action = **G** (`InputSetup`); E scans while flying |
| Tuning | `tuning_1b.json` `drone` (cost, flight_s, low_energy_s, radius_m, speed, altitude, scan_radius_m, sites) and `ore_nodes.hollow_cyan_vein` |

## Rules worth knowing

- **Flight is never saved.** A save made while the drone flies reloads with
  the explorer on foot at the launch point (they never left it) and the drone
  stowed and ready. Scans made before the save (found sites, the pin) are kept.
  If the launch point is not a supported floor, the normal load fallback
  applies (nearest safe point or the ship).
- **One drone.** The body is created once and only hidden or shown. Loading,
  going down, being hit, leaving the forest or a non-finite position stow it
  at once.
- **Launch rules:** on foot, on the forest planet, outside the ship, standing on
  a supported floor (same colliders as checkpoints), not mining, climbing,
  swimming or driving.
- **The pin** is on its own HUD line (not the prompt) and works on foot and
  while driving. Scanning again keeps the same pin.
- **Mined out:** charges live in `state.ore_charges`, so unloading and reloading
  the hollow chunk never refills the vein. The vein sign and the pin both say
  mined out.
- **Travel:** on the Spore moon the drone cannot launch and the pin is hidden.
  Back home both return as they were.

## Tests

`tests/unit/test_drone_rules.gd`, `tests/integration/test_drone_scene.gd`
(new game -> craft), `tests/web/web_playthrough_drone.mjs` (starts from
`tests/fixtures/saves/save_v3_drone_start.json`), `tests/visual/capture_drone.gd`.
Results: `docs/TESTING-DRONE.md`.

Out of scope here (next round): diving, new bosses, new planets.
