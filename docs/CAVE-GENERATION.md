# STARLiT — Procedural Cave Generation & Determinism (Phase 4K)

## 1. Architecture Overview

`CaveGenerator` (`scripts/game/cave_generator.gd`) deterministically builds all 5 underground layers (`underground_l1` through `underground_l5`) from `(world_seed, layer_id, generator_version)` using a pure-rules room-graph + corridor + perimeter-bedrock pipeline.

- **Default Seed**: `40291` (`FrontierState.DEFAULT_SEED`)
- **Generator Version**: `1` (`CaveGenerator.GENERATOR_VERSION`)
- **Grid Resolution**: `2.0m` (`CaveGenerator.GRID_STEP`)
- **Caching**: Results are cached in memory by `"seed:layer:version"` so repeated lookups during frame ticks, placement checks, and minimap rendering are `O(1)`.

## 2. Deterministic Hash & Seed Variation

- Every procedural offset (`_shift_even(seed, salt, span)`) uses a pure integer hash (`_h(a, b, seed, salt)`), guaranteeing **100% identical layouts** across desktop Windows, Linux CI, and WebAssembly/HTML5 for any given seed.
- Changing `world_seed` shifts procedural side chambers (`l1_east_alcove`, `l1_west_secret`, `l2_west_grove`, `l2_east_rest`, `l3_east_cove`, `l4_west_vault`, `l4_east_refuge`) in 2.0m grid increments while keeping corridor connections snapped to grid boundaries.

## 3. L-1 Legacy Compatibility Guarantee

On `underground_l1`:
- Room 0 (`l1_main`) is fixed to `CaveState.CHAMBER_RECT` (`Rect2(-10.0, -14.0, 24.0, 20.0)` at `y = -40.0`).
- `CaveController` continues to own `l1_main`'s floor, mineral pool, veins (`ore_violet`, `ore_cyan`, `ancient_alloy`), `cave_stalker_a/b`, and `cave_moth_a`, with 3 cleanly framed doorways cut into `WallNorth`, `WallEast`, and `WallWest` so `UndergroundController`'s 3 destructible walls and procedural wings attach seamlessly.
- All Wave 2 (`test_frontier_wildlife_cave_qa.gd`) and Phase 4J (`test_phase4j_qa.gd`) coordinates and SaveV3 fixtures remain 100% compatible.

## 4. Perimeter Bedrock & Connectivity Verification

1. **Unbreakable Bedrock Perimeter (`_compute_perimeter_walls`)**:
   - Rasterizes all `walkable_rects` (rooms + corridors) onto the `2.0m` grid.
   - Marks every 8-neighbor cell outside `walkable_rects` and greedily merges horizontal runs into merged `StaticBody3D` wall segments (minimizing collider count while guaranteeing zero void gaps).
2. **BFS Connectivity Verifier (`verify_connectivity`)**:
   - Runs a 4-connected BFS on the `2.0m` grid starting at `entry_pos`.
   - Verifies:
     - `exit_reachable == true` (`exit_pos` reachable)
     - `next_reachable == true` (`next_layer_pos` reachable when present)
     - `all_rooms_reachable == true` (every room center reachable)
     - `boss_reachable == true` (`boss_pos` reachable on L-5)
   - Verified automatically in `tests/qa/test_phase4k_qa.gd` across 3 seeds (`40291`, `77777`, `91919`) x 5 layers = **15/15 full BFS passes**.

## 5. SaveV3 Delta Persistence (`underground_4k`)

Instead of serializing large mesh or tile arrays, SaveV3 stores compact, deterministic deltas under `body["underground_4k"]`:
- `world_seed`, `generator_version`, `current_layer`, `return_pos`
- `discovered_layers`, `explored_rooms` (Fog of War `"layer_id:room_id"` keys)
- `destroyed_walls`, `wall_hp` (partial damage preserved)
- `unlocked_elevators`, `owned_gear`
- `ruins_switches`, `ruins_machine_repaired`, `ruins_vault_opened`, `ruins_logs_found`, `ruins_scanned`
- `aethron_defeated`, `aethron_core_claimed`
- `gas_exposure`, `heat_exposure`, `ug_oxygen`

## Phase 4T additions (generator v1 unchanged)

Saved cave layouts must not move, so 4T keeps `CaveGenerator.GENERATOR_VERSION = 1` and adds only checks and
discoveries on top:

- **Seed sweep** (`tests/unit/test_world_4t_rules.gd`): 10 seeds x 5 layers pass `verify_connectivity`
  (entrance -> exit, next layer, boss chamber, every room) and no cave resource lies outside a walkable rect.
- **Room templates in use** (room `kind`): main (large cavern), resource (ore-rich alcove), secret (hidden
  resource pocket / crystal chamber), descent, entry, safe (abandoned miner refuge), shortcut, research / energy
  (ancient machinery), vault, boss, artifact; corridors are the narrow passages; L-3 is the underground lake.
  A cavern waterfall template does **not** exist yet (Phase 4U backlog).
- **Cave discoveries** `cdsc_l1..cdsc_l5` (`ExplorationState4T.CAVE_DISCOVERIES`): one per layer, placed 1.2 m
  off the centre of the first room of the listed kinds in the seeded layer; the rules suite checks they are on
  walkable floor for every seed. L-5 needs the flashlight (Archive Wall Glyphs).
