# Phase 4L testing

## Headless

```
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd
# only the 4L suites:
STARLIT_TEST_ONLY=test_companion godot --headless --path . --script res://tests/run_tests.gd
```

- `tests/unit/test_companion_rules.gd` checks the rules: registry validation, discovery, capture odds and outcomes, taming, roster capacity, levels and XP dedup, atomic evolution, nests/eggs/incubator, breeding determinism and caps, gear/regions, needs/downed/Hardcore death, the one-follower rule, and strict SaveV3 restore.
- `tests/integration/test_companion_scene.gd` runs the real scene with Jolt at 60 Hz and sim input. It covers:
  - surface nests sit on the floor, and E takes an egg;
  - RMB lock gives OBSERVED, and holding it gives SCANNED;
  - Y capture, including the capsule spend and the refusals for range, another level and guardians;
  - taming with E;
  - H opens the UI; the summon is refused while Lumen follows; the UI fits at 960×540, 1280×720 and 1920×1080 (all tabs);
  - the actor follows the explorer and teleports back when far;
  - there are no hits through a wall or across levels, while a kill is credited and XP is given once;
  - downed + E revive, with E taking priority over loot;
  - the companion waits without a Thermal suit and follows again with it;
  - K save + load.

Tests write only to `user://test_saves/companion_it.json`.

## Web

```
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server 8788 --bind 127.0.0.1 --directory build/web &
NODE_PATH=... node tests/web/web_playthrough_4l.mjs "http://127.0.0.1:8788/index.html?noenemy" /tmp/web_qa_out
```

The suite uses real keys and mouse. Steps:
1. Boot.
2. Use the forest nest with E.
3. Use a frontier pond creature: RMB lock, scan, then capture with Y.
4. Press H, then click "Set active companion" with the real mouse. The explorer must not move (no click-through).
5. Press Esc.
6. Walk with WASD and check that the companion follows.
7. Press K, reload, and check the companion is still there.
8. Confirm there are no console errors.

CI runs it as the step "Web QA — 4L" in `.github/workflows/deploy-playtest.yml`, before deploying.

## Manual check (owner)

1. Craft Capture Capsules under O → Crafting → Companions (bio filament + cyan ore).
2. Walk to a wetland moth or moss shellback. RMB-lock it and hold the lock until the toast says "Scanned".
3. Press Y. The HUD shows the estimated chance; lowering its HP first improves the odds.
4. Press H, choose the creature, and click Set active companion. It follows you and helps on RMB-locked targets (mode ASSIST).
5. Take an egg from a nest with E. At the ship, open H, choose Incubate, then Add energy (1 cell). Wait, then press Hatch.
