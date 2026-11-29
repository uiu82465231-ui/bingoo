# AGENTS.md · STARLiT

- Engine: Godot 4.7.2-stable, GDScript, Compatibility renderer, Jolt physics. No addons.
- Main scene: `scenes/world/forest_landing.tscn` (1B). The 1A greybox `scenes/prototype/greybox_1a.tscn` stays as a regression scene. World: Y up, XZ ground, 1 unit = 1 m.
- The 1B scene is generated: edit layout in `tools/build_forest_landing.gd`, then `godot --headless --path . --script res://tools/build_forest_landing.gd`.
- 1B rules live in `scripts/game/` (no nodes; unit-testable). Scene scripts render `GameState1B`; tuning in `data/definitions/tuning_1b.json`.
- Saves: `SaveService` writes SaveV2 (SaveV1 body + `phase2a` block) and still reads SaveV1 (fixture `tests/fixtures/saves/save_v1_from_1b.json` was written by the 1B build). Native writes are atomic; Web uses localStorage + navigator.locks. Tests must use `user://test_saves/...`, never the player save.
- Phase 2A rules live in `scripts/game/phase2a_state.gd` (`state.p2`); the scene side is `scripts/world/phase2a_controller.gd`. Saved timers are whole milliseconds (the loader rejects fractions).
- New 2A visuals are primitives/tints under `Visual` nodes, separate from colliders and `Interactable` points; Tripo models and the Polish Pack import are on hold.
- Before changing code: `godot --headless --path . --editor --import`
- Tests (must stay green): `godot --headless --path . --script res://tests/run_tests.gd`
- Add a suite by creating `tests/<unit|integration>/test_*.gd` with `func run(t)` and listing it in `tests/run_tests.gd`.
- Gameplay timing uses physics delta and state, never animation frames. Hits come from 3D collision (`ShotResolver`, `AimResolver`).
- Sprite frames are loaded only through `SpriteManifest` (1A: `assets/asset_manifest.json`; 1B: `SpriteManifest.load_phase_1b()`); keep manifest frame order.
- Collision layers: 1 world, 2 player, 3 enemy (bit value 4).
- Keep `build/` and `.godot/` out of git. Put `build/.gdignore` before exporting into the project folder.
- Phase scope: 1A = test room and combat; 1B = forest slice (ship, Lumen Follow/Work, ores, Standard recovery, SaveV1); 2A = brood nest, Brood Mother, Ember egg, incubator, Emberling + Ember burn, XP, egg pity/shards, Critical/Standard/Hardcore, SaveV2. 2B (star map, second planet, breathing gear) and 2C (alien camp) are planned in `docs/PLAN-2B-2C.md`.
