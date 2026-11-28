# AGENTS.md · STARLiT

- Engine: Godot 4.7.2-stable, GDScript, Compatibility renderer, Jolt physics. No addons.
- Main scene: `scenes/world/forest_landing.tscn` (1B). The 1A greybox `scenes/prototype/greybox_1a.tscn` stays as a regression scene. World: Y up, XZ ground, 1 unit = 1 m.
- The 1B scene is generated: edit layout in `tools/build_forest_landing.gd`, then `godot --headless --path . --script res://tools/build_forest_landing.gd`.
- 1B rules live in `scripts/game/` (no nodes; unit-testable). Scene scripts render `GameState1B`; tuning in `data/definitions/tuning_1b.json`.
- Saves: `SaveService` (SaveV1, atomic). Tests must use `user://test_saves/...`, never the player save.
- Before changing code: `godot --headless --path . --editor --import`
- Tests (must stay green): `godot --headless --path . --script res://tests/run_tests.gd`
- Add a suite by creating `tests/<unit|integration>/test_*.gd` with `func run(t)` and listing it in `tests/run_tests.gd`.
- Gameplay timing uses physics delta and state, never animation frames. Hits come from 3D collision (`ShotResolver`, `AimResolver`).
- Sprite frames are loaded only through `SpriteManifest` (1A: `assets/asset_manifest.json`; 1B: `SpriteManifest.load_phase_1b()`); keep manifest frame order.
- Collision layers: 1 world, 2 player, 3 enemy (bit value 4).
- Keep `build/` and `.godot/` out of git. Put `build/.gdignore` before exporting into the project folder.
- Phase scope: 1A = test room and combat; 1B = forest slice (ship, Lumen Follow/Work, ores, Standard recovery, SaveV1). Nests/eggs/incubator/breathing gear/Critical/Hardcore/camps are phase 2.
