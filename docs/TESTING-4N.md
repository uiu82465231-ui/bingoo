# Testing Phase 4N — Living Planet

Design: `docs/LIVING-PLANET.md`. Handoff: `docs/HANDOFF-4N.md`.

## Commands

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd            # main suite (+ test_planet_rules)
STARLIT_TEST_ONLY=test_planet_rules godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . -s res://tests/qa/test_phase4n_qa.gd        # 4N scene QA
godot --headless --path . -s res://tests/qa/test_phase4e_qa.gd        # 4E regression (planet start state)
godot --headless --path . -s res://tools/qa/make_save_fixture_4n.gd -- tests/fixtures/saves/save_v3_4n_web.json
godot --headless --path . -s res://tools/qa/benchmark_4n.gd -- 22 3   # 242 buildings, 3 rounds
node tests/web/web_playthrough_4n.mjs "http://127.0.0.1:8791/index.html?noenemy" out/
```

Tests only write `user://test_saves/...`. The Web suites run in fresh
Playwright browser contexts and never touch a player's browser profile.

## What each suite proves

| Suite | Checks |
|---|---|
| `tests/unit/test_planet_rules.gd` (67) | fresh state; pause on the moon; same seed + different frame steps give the same 40-min event log; another seed gives another log; continuous run == save + JSON + load + run; mid-rain reload keeps the storm and its time left; forecast/active/ending phases and the 4E view; both seasons and the spore-wind guarantee; rain waters a seeded surface bed once per event (not after harvest + replant, not after a reload, again on the next rain, never underground); wet season grows 25 % faster; crystal mist (full bag keeps the point, one claim, survives reload); factory noise (No Power is the quiet control, Working is noisy, turned off is quiet again); strict restore (9 corrupt cases, state untouched); SaveService round trip, pre-4N save, corrupt block refused whole. |
| `tests/qa/test_phase4n_qa.gd` (49) | HUD line in calm, forecast, wind and rain; no rain aboard the ship; light phases keep ambient and moon ≥ 0.42; moths roost in calm without pollinating, feed in the wind, shelter in rain; ready pod ring + glow; Lumen points at the pod; harvest hold (nothing at 1/3 s, moving cancels with nothing changed, a full bag with a pollen stack fits, a full bag with no room refuses and the pod stays ready); shellbacks shelter, a strider hunts and returns; population unchanged by weather; re-entry gives the same head count with unique ids and the cap kept; walkers stay out of ponds; a shellback beside a smelter: calm while it has No Power, backs off once it is Working, forages again once it is turned off; the trader shelters and its E point stays reachable, then returns; crystal mist: point, full bag, claim, no second claim, save/reload; mid-storm save/load; corrupt block refused. |
| `tests/web/web_playthrough_4n.mjs` | Real Web export, real keys and mouse only: fixture load; forecast on the HUD; WASD across the z = -3 seam (chunk window changes, explorer stays on the floor); spore wind HUD + motes; a moth opens a pod in game time; walk + RMB lock + E harvest (+1, pod recovering); [I] Bag; walk back, E plant, E water; K + reload keeps the bed, bag, clock (no restart) and the harvested pod; zero console errors. |

## Test changes (reason, before → after)

- `tests/qa/test_phase4e_qa.gd`
  - **Start state.** Before entering the marsh, the clock is set to the first spore wind's active phase with `PlanetState.qa_seek`. Reason: in 4N, moths carry pollen only while the spore wind blows. Before: a calm clock, and the moth fed. After: a spore-wind clock, and the moth feeds. The assertion "moth feeding pollinates wetland_pod_nw" is unchanged; one check was added ("4N start state"). Result: 35 → 36.
  - **Harvest wait.** After the two rapid E presses, the wait is now 70 frames instead of 6. Reason: the pod harvest is now a 0.9 s hold. The assertion "Rapid E awards exactly 1 wetland_pollen" is unchanged.
- **Frontier wildlife cap** (behaviour change, no test edits). The animals filling `MAX_WILDLIFE_TOTAL` used to depend on chunk load order. Now they are the nearest to the stream centre. The cap is unchanged. `test_frontier_wildlife_cave_qa` 21/0, `test_explorer_field` 23/0 and `test_phase4i_qa` 23/0 still pass.

## Results

(See `docs/HANDOFF-4N.md` for the SHA, CI run and numbers.)
