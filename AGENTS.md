# AGENTS.md · STARLiT

- Engine: Godot 4.7.2-stable, GDScript, Compatibility renderer, Jolt physics. No addons.
- Main scene: `scenes/prototype/greybox_1a.tscn`. World: Y up, XZ ground, 1 unit = 1 m.
- Before changing code: `godot --headless --path . --editor --import`
- Tests (must stay green): `godot --headless --path . --script res://tests/run_tests.gd`
- Add a suite by creating `tests/<unit|integration>/test_*.gd` with `func run(t)` and listing it in `tests/run_tests.gd`.
- Gameplay timing uses physics delta and state, never animation frames. Hits come from 3D collision (`ShotResolver`, `AimResolver`).
- Sprite frames are loaded only through `SpriteManifest` from `assets/asset_manifest.json`; keep manifest frame order.
- Collision layers: 1 world, 2 player, 3 enemy (bit value 4).
- Keep `build/` and `.godot/` out of git. Put `build/.gdignore` before exporting into the project folder.
- Phase scope: 1A = test room, player, training bug, basic combat. Ship/pets/Beacon/SaveV1 are 1B (`docs/STARLiT-Claude-Code-Kit-TH.md`).
