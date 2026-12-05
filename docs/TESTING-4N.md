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
| `tests/qa/test_phase4n_qa.gd` (62) | HUD line in calm, forecast, wind and rain; no rain aboard the ship; light phases keep ambient and moon ≥ 0.42; moths roost in calm without pollinating, feed in the wind, shelter in rain; ready pod ring + glow; Lumen points at the pod; harvest hold (nothing at 1/3 s, moving cancels with nothing changed, a full bag with a pollen stack fits, a full bag with no room refuses and the pod stays ready); shellbacks shelter, a strider hunts and returns; population unchanged by weather; re-entry gives the same head count with unique ids and the cap kept; walkers stay out of ponds; a shellback beside a smelter: calm while it has No Power, backs off once it is Working, forages again once it is turned off; the trader shelters and its E point stays reachable, then returns; crystal mist: point, full bag, claim, no second claim, save/reload; mid-storm save/load; corrupt block refused; owner bug spots under 4N weather (walk + dash north from (40, 0, 1) across z = -3 in rain and in the spore wind, minimap chunk, a trunk, the marsh edge, RMB on moving animals 60/60); HUD layout at 960×540 / 1280×720 / 1920×1080 diving in the rain with F3 open (weather line inside the status panel; status/DivePanel never overlap minimap, bag or F3). |
| `tests/web/web_playthrough_4n.mjs` | Real Web export, real keys and mouse only: fixture load; forecast on the HUD; WASD across the z = -3 seam (chunk window changes, explorer stays on the floor) and through the z ≈ -18 gap to the marsh; spore wind HUD + motes; a moth opens a pod in game time; walk + RMB lock + E harvest (+1, pod recovering); [I] Bag; **K mid-storm + reload** (same segment, pod still recovering, pollen kept); walk back, E plant, E water; K + reload keeps the bed, bag, clock (no restart) and the pod's saved state; zero console errors (19 checks). |
| `tools/qa/capture_4n_screens.mjs` | Screenshot set with burned-in captions (`docs/screenshots/4n/`): marsh before / forecast / during / after, harvest + Bag, Grow Bed dry → rain-watered, factory running vs No Power, DivePanel + F3 and Bag at three sizes. `ONLY=marsh|growbed|factory`, `QA_SHA=` for a local export. |

## Test changes (reason, before → after)

- `tests/qa/test_phase4e_qa.gd`
  - **Start state.** Before entering the marsh, the clock is set to the first spore wind's active phase with `PlanetState.qa_seek`. Reason: in 4N, moths carry pollen only while the spore wind blows. Before: a calm clock, and the moth fed. After: a spore-wind clock, and the moth feeds. The assertion "moth feeding pollinates wetland_pod_nw" is unchanged; one check was added ("4N start state"). Result: 35 → 36.
  - **Harvest wait.** After the two rapid E presses, the wait is now 70 frames instead of 6. Reason: the pod harvest is now a 0.9 s hold. The assertion "Rapid E awards exactly 1 wetland_pollen" is unchanged.
- **Frontier wildlife cap** (behaviour change, no test edits). The animals filling `MAX_WILDLIFE_TOTAL` used to depend on chunk load order. Now they are the nearest to the stream centre. The cap is unchanged. `test_frontier_wildlife_cave_qa` 21/0, `test_explorer_field` 23/0 and `test_phase4i_qa` 23/0 still pass.

- **Web waits (4N only).** `waitFor` now polls from Node and treats a throwing predicate as "not yet", and the
  spore-wind and ready-pod waits go from 120 s / 150 s to 480 s of wall time. Reason: under SwiftShader, game time
  runs about 4× slower than wall time, so a 60 s game window can take over 4 min of wall time on a CI runner. The
  assertions are unchanged.
- **Web pod check.** Before: "the harvested pod did not re-open" after a long walk back. That was wrong whenever the
  18 s recovery ended during the walk. After: the pod's state after reload equals the state in the saved block, plus
  a new mid-storm reload check while the pod is still recovering. The new check is stronger, because it checks
  `recovering` both in the save and after the reload.

- **`tests/web/web_playthrough_4e.mjs`** (now in CI, group industry-living-planet). Before: K was pressed with no
  click to focus the canvas, then the save was read after a fixed 1.2 s. CI run 47477049933 failed "SaveV3 in
  localStorage persists ecosystem block" this way. After: the test clicks the canvas, presses K, and polls up to
  30 s for the save. The assertion is unchanged.

- **Playwright action timeout in the 12 CI Web suites**: `page.setDefaultTimeout(120000)`. Before: the
  Playwright default of 30 s. CI runs 47477049933 and 47479679885 failed in `web_boot` and `web_wave3_camera_rmb_boss`
  with "page.screenshot: Timeout 30000ms exceeded" after their checks had passed. Under SwiftShader the game renders
  about 1–2 fps, and a screenshot waits for the next frame. Locally, the wave3 boss screenshot takes 5.2 s on the 4M
  export and 5.4 s on the 4N export (same scene), so this is runner speed, not a 4N regression. Every explicit wait
  keeps its own limit; no assertion changed. `save_qa_1b` already used 240 s.

- **`tests/web/web_playthrough_4m.mjs` research click.** It is retried like the crusher toggle (up to 3 real clicks,
  each waiting for `research_active`). Before: a single click with a 5 s wait. CI run 47482730663 failed "Research tab:
  a real click starts Bio-Tech I" (and therefore the reload check), after the same check had passed in the two earlier
  runs; this is the first-click-after-tab-switch race that 4M already fixed for the crusher. Once research runs, its
  Start button is disabled, so a retry cannot start it twice. The assertion is unchanged.

- **Web 4N RMB lock.** Before: one real RMB click 0.5 s after the walk. CI run 47488742926 missed it once, while the E
  harvest right after still worked. At about 2 fps the camera is still easing, so the screen point goes stale. After:
  the test waits until the pod's screen point is steady (two reads within 3 px), then clicks; up to 3 real clicks
  until the lock holds. The assertion is unchanged.
- **Weather hints vs other toasts (game fix, found by `save_qa_1b` on CI run 47488742926).** A forecast or spore-wind
  hint used to replace whatever toast was on screen, such as "Game saved" or "Saved in another tab". `save_qa_1b`
  then waited forever for its toast. Now `PlanetController` queues hints (at most 3) and shows each one only when no
  toast is visible. QA 4N checks both halves: the hint waits, then shows (60 → 62).

## Results

Main 2215 / 0, QA 4N 62 / 0, Web 4N 19 / 19, plus the regression suites listed in `docs/HANDOFF-4N.md` §3.
Headless benchmark 4M vs 4N: `docs/HANDOFF-4N.md` §4 (not a GPU benchmark).
