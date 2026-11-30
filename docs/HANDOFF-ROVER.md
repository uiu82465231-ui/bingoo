# STARLiT — Phase 4A Rover handoff

Branch `feature/starlit-phase-4a-rover` in `uiu82465231-ui/bingoo`, from
`feature/starlit-lookout-survey-route` at `b0fac22`. Not merged or deployed
(waiting for the owner's go-ahead). Gameplay commit `4c404dd` is the one QA
runs against; later commits are docs and QA only.

```sh
git fetch origin feature/starlit-phase-4a-rover
git switch feature/starlit-phase-4a-rover
godot --headless --path . --editor --import
godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd
```

## Play (F5)

1. Do the Lookout survey (or load a save past it). At the bottom of the return
   ramp the **ROVER BAY** is in view to the south-east (rover "OFFLINE").
2. Driver's side (the rover's left), face it, **E**: repair with 2 battery
   cells. Sources: survey reward, battery station (Lumen on Work), **C** at the
   station (2 cyan), the camp trader.
3. **E** board · **W** gas · **S** brake, then reverse · **A/D** steer ·
   **Shift** handbrake · **E** get out (stop first; needs walkable ground
   beside the rover, otherwise it says why and keeps you driving).
4. East along the fork band, through the gap in the east forest wall
   (QUARRY ->), along QUARRY ROAD to **CYAN QUARRY** (`quarry_cyan_a`, 6 charges).
5. Out, mine, then at the rover's rear (CARGO): **E** loads ore from the bag,
   **C** takes cargo back into the bag. 2 slots, ore only, normal stacks.
6. Back to the bay (4.5 m radius): **E** at the rear unloads into the ship
   locker. **C** at the battery station crafts a cell from the hauled cyan.

## Where things are

| What | Where |
|---|---|
| Rules (no nodes) | `scripts/game/rover_state.gd` (`state.rover`): repair, cargo moves (report what moved; nothing lost), park/recall, SaveV3 `rover` block (strict) |
| Scene side | `scripts/world/rover_controller.gd`: body `Level/ForestRoute/Rover` (made at runtime), driving, land probes, exit spots, quarry chunk streaming, prompts, objective, save sync |
| Layout | `tools/build_forest_landing.gd` `_rover_quarry()`: bay (-3, 0, 7.2), east wall gap z 3.4..6.6, static `Quarry/Floor` (x 20.5..36), chunks `scenes/world/quarry_road.tscn` and `quarry_pit.tscn` (seam x 28), safe points |
| Player | `PlayerController.enter_vehicle/leave_vehicle/in_vehicle`: hidden, no physics or collision while aboard; orders dropped; held shoot needs a release |
| Host hooks | `forest_landing.gd`: rover ticks before location/streamers, `_supported_checkpoint` (quarry floor, ignores the rover), load safe points, objective (after the survey hint), prompts, E/C, deposit, death, debug `window.__starlit.rover` |
| Tuning | `tuning_1b.json` `rover`, `ore_nodes.quarry_cyan_a` |

## Rules worth knowing

- **Save while driving:** the rover is saved where it is and the explorer
  is saved on the checked exit spot beside it, so a reload always starts on
  foot next to the rover. If there is no spot (and no recent one), the rover
  goes back to the bay.
- **Recovery:** on load, a rover position that is not on known land, sits in the
  river, sits off ground height or overlaps a collider is moved to the bay.
  Cargo is kept and the load message says so. If the rover falls below the
  world while driving, it also goes back to the bay. There is only ever one
  rover body.
- **Death:** the explorer cannot be hurt while aboard. If downed anyway, they
  get out first and the rover waits where it was with its cargo.
- **Travel:** the rover lives under `Level/ForestRoute`, so on other planets
  it is hidden and disabled. Its state stays in the save and it is where you
  left it when you fly home.
- **Chunks:** the rover is not part of a chunk. Parked in the quarry, it stays
  on the static floor while the quarry chunks unload and load again.
- **Land:** probes ahead of the nose and both front corners stop the rover at
  water, drops, no ground, and slopes over 15° (ship ramp 16.7°, return ramp
  19°). Walls, boulders and ore rocks block it by collision.

## Tests

`tests/unit/test_rover_rules.gd`, `tests/integration/test_rover_scene.gd`,
`tests/web/web_playthrough_rover.mjs` (starts from
`tests/fixtures/saves/save_v3_rover_start.json`),
`tests/visual/capture_rover.gd`, `tests/visual/seam_drive_rover.gd`. Results:
`docs/TESTING-ROVER.md`.

Out of scope here (next round): drones, diving, new bosses, new planets.
