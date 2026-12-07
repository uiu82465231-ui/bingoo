# STARLiT — Phase 4T Testing (World Exploration)

Base `39cb5ac` (playtest, Phase 4S). Final code commit `b4f0987` on `claude/starlit-phase-4t-world-exploration`.
Run `godot --headless --path . --editor --import` once after checkout (new `class_name` scripts).

## Suites added in 4T

| Suite | Command | Result | Covers |
|---|---|---|---|
| Rules (QA-A/D/E/F, saves) | `STARLIT_TEST_ONLY=test_world_4t_rules godot --headless --path . -s res://tests/run_tests.gd` | 46 / 0 | Determinism per (seed, chunk), 8 variants present, legacy `fn_/fh_/fw_` + landmarks unchanged, 10 seeds keep every required resource, 12 discovery types, rewards once / partial pickup / conditions, never a Guardian Core, shortcuts, waypoints (24 cap), `exploration_4t` strict validation, legacy migration (suppressed features), cave connectivity 10 seeds x 5 layers, aquatic discoveries, WeakRef owner |
| Scene (QA-B/C) | `STARLIT_TEST_ONLY=test_world_4t_scene godot --headless --path . -s res://tests/run_tests.gd` | 21 / 0 | Features stream with chunks, root bridge walk both ways, ramps / plateaus walkable, checkpoint on feature tops, discovery E claim + toast, 4Q caches in the world, ruin door, shortcut opening, Build Mode keep-out |
| Integrated QA (QA-B/C/F/G/H/I) | `godot --headless --path . -s res://tests/qa/test_phase4t_qa.gd` | 24 / 0 | Live walk route, drone scan reveal, 6 companion abilities reveal discoveries, [M] Surface map click -> waypoint, minimap guidance, save / reload of claims + waypoints, Build Mode, 4 resolutions |
| Web QA-J | `node tests/web/web_playthrough_4t.mjs http://127.0.0.1:8798/index.html?noenemy <outdir>` | 16 / 0 | Real input on the Web export: boot, `window.__starlit.exploration_4t`, walk to a feature, E claim, [M] map + click waypoint, minimap guidance, cave enter / claim / exit, [K] + page reload persistence, 0 console errors. `QAJ_FRESH=1` = fresh-save run (T13) |
| Benchmark (T14) | `godot --headless --path . -s res://tools/qa/benchmark_4t.gd` | 10 scenarios + 10-round transit PASS | See `PERFORMANCE-4T.md` |
| Screenshots | `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s res://tools/qa/capture_4t_screens.gd -- <dir>` | 23 / 23 | `docs/screenshots/4t/01..23*.jpg` + `captions.json` (seed, position, resolution, renderer, SHA) |

CI: `.github/workflows/deploy-playtest.yml` runs `test_phase4t_qa.gd` in `build-and-headless` ("Run Phase 4T QA") and
the Web group `world-4t` (`web_playthrough_4t.mjs:8798`).

## Full regression on the 4T tree (headless, container)

| Suite | Baseline `39cb5ac` | 4T (`839f34d`, all suites) / `b4f0987` (main) |
|---|---|---|
| `tests/run_tests.gd` (main) | 3014 / 0 | 3081 / 0 (+67 new 4T checks) |
| 4T QA | — | 24 / 0 |
| 4S / 4R / 4Q / 4P QA | 13 / 22 / 12 / 23 | 13 / 22 / 12 / 23 |
| 4O QA / reload soak (100) | 130 / 20 | 130 / 20 |
| 4N / 4M / 4E / 4L-II / 4K / 4J / 4I QA | 62 / 314 / 36 / 312 / 235 / 25 / 23 | same, 0 failed |
| Frontier floor+minimap / wildlife+cave / camera+RMB+boss / explorer field | 19 / 21 / 42 / 23 | same, 0 failed |
| Memory loop (10) | PASS | PASS (nodes / orphans / objects +0) |

Regression found during this run and fixed before merge: **4T-D5** (rover / survey E captured by 4Q cache markers,
23 main-suite failures); see `BUG-REGISTER-4T.md`.

## Limits

- No GPU in the container: FPS figures are headless (CPU only). Real-GPU numbers on the RTX 3050 are UNVERIFIED for 4T.
- T13 playtest is an agent run (`QAJ_FRESH=1`, 7.8 min real time), not a 30-minute human session: PARTIAL.
