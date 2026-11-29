# AGENTS.md · STARLiT

- Engine: Godot 4.7.2-stable, GDScript, Compatibility renderer, Jolt physics. No addons.
- Main scene: `scenes/world/forest_landing.tscn` (1B). The 1A greybox `scenes/prototype/greybox_1a.tscn` stays as a regression scene. World: Y up, XZ ground, 1 unit = 1 m.
- The 1B scene is generated: edit layout in `tools/build_forest_landing.gd`, then `godot --headless --path . --script res://tools/build_forest_landing.gd`.
- 1B rules live in `scripts/game/` (no nodes; unit-testable). Scene scripts render `GameState1B`; tuning in `data/definitions/tuning_1b.json`.
- Saves: `SaveService` writes SaveV3 (SaveV1 body + `phase2a` + `phase2b` blocks; `planet_id` = current planet) and still reads SaveV1/SaveV2 (fixtures `tests/fixtures/saves/save_v1_from_1b.json` and `save_v2_from_2a.json` were written by the 1B and 2A builds). Native writes are atomic; Web uses localStorage + navigator.locks. Tests must use `user://test_saves/...`, never the player save.
- Phase 2A rules live in `scripts/game/phase2a_state.gd` (`state.p2`); the scene side is `scripts/world/phase2a_controller.gd`. Saved timers are whole milliseconds (the loader rejects fractions).
- Phase 2B rules live in `scripts/game/phase2b_state.gd` (`state.p2b`: `travel_check`/`travel`, rebreather); the scene side is `scripts/world/phase2b_controller.gd`. The Spore moon is a temporary zone (root `SporeMoon`) of the same scene: travel hides/disables the forest-only nodes listed in `Phase2BController.FOREST_NODES` and enables the moon around the same ship. Forest-only logic must check `state.planet_id == Phase2BState.HOME` or `can_process()`.
- New 2A/2B visuals are primitives/tints under `Visual` nodes, separate from colliders and `Interactable` points; Tripo models and the Polish Pack import are on hold.
- Before changing code: `godot --headless --path . --editor --import`
- Tests (must stay green): `godot --headless --path . --script res://tests/run_tests.gd`
- Add a suite by creating `tests/<unit|integration>/test_*.gd` with `func run(t)` and listing it in `tests/run_tests.gd`.
- Gameplay timing uses physics delta and state, never animation frames. Hits come from 3D collision (`ShotResolver`, `AimResolver`).
- Sprite frames are loaded only through `SpriteManifest` (1A: `assets/asset_manifest.json`; 1B: `SpriteManifest.load_phase_1b()`); keep manifest frame order.
- Collision layers: 1 world, 2 player, 3 enemy (bit value 4).
- Keep `build/` and `.godot/` out of git. Put `build/.gdignore` before exporting into the project folder.
- Phase scope: 1A = test room and combat; 1B = forest slice (ship, Lumen Follow/Work, ores, Standard recovery, SaveV1); 2A = brood nest, Brood Mother, Ember egg, incubator, Emberling + Ember burn, XP, egg pity/shards, Critical/Standard/Hardcore, SaveV2; 2B = cockpit Star Map, Spore moon zone, spore-haze atmosphere rule, Spore crystal, Spore rebreather (pet gear), SaveV3. 2C = forest relay camp at (14, 0, 9) (`scripts/game/forest_camp.gd`, `scenes/world/forest_camp.tscn`, SaveV3 `forest_camp` block; Web QA in `docs/TESTING-2C.md`). Phase 3 forest route (main game, F5): river glade west of the landing (x -20..-8, z 4.5..12.5) built by `_forest_route()` in the generator; rules `scripts/game/forest_route.gd` (`state.route`, SaveV3 `forest_route` block), scene side `scripts/world/forest_route_controller.gd`, swim/climb states in `PlayerController.traverse`. Tuning `route` in `tuning_1b.json`. Phase 3 prototypes still live under `experiments/` (open with F6).
