# STARLiT — Phase 4U Testing

Base `f0e7ec6` (playtest after 4T). Branch `neon/starlit-phase-4u-commercial-visuals`. Run
`godot --headless --path . --editor --import` once after checkout (new `class_name` scripts and sprites).

## Suites added in 4U

| Suite | Command | Result | Covers |
|---|---|---|---|
| E priority | `STARLIT_TEST_ONLY=test_interact_priority_4u godot --headless --path . -s res://tests/run_tests.gd` | 49 / 0 | markers vs ore / veins / nests / mineable rock by distance; stations, seats, cargo, doors, NPCs, beacons, cave entrances always win; real cave seam (4U-01/02) |
| Beacon fast travel | `… test_beacon_travel_4u` | 53 / 0 | visual + Interactable, activation, A→B / B→A, refusals (combat, vehicle, swim, Guardian, raid, away, same beacon), blocked / dismantled destination (explorer and items unchanged), panel + Esc + real mouse click, unloaded Frontier destination (4U-05), SaveV3 `beacons_4u` + strict validation, WeakRef |
| Waterfall cave | `… test_waterfall_cave_4u` | 20 / 0 | 10 seeds BFS + v1 rooms / ids unchanged, waterfall / pool / mist / terrace built, WASD walk in, swim, ramp, Tier-2 vein, discovery once, save + reload in the grotto, walk out |
| Habitats | `… test_habitats_4u` | 23 / 0 | rules table + determinism, Shard Strider rain / mist, chunk reload no duplicates, Glowfin rain / wind, Lantern Stalker flashlight, Root Weaver / Hollow Grazer rain / night / day |
| Aquatic discoveries | `… test_aquatic_4u` | 23 / 0 | clue dressing, dive with V, stick swimming, oxygen, pressure + gear, Lumen pet gear, claims, bag-full partial, save / reload while diving, surface, Neravoss still set up |
| Presentation | `… test_presentation_4u` | 23 / 0 | held weapon (7), family sound + colour, mining hides weapon, telegraph shapes + timing + cleanup, graphics presets visual-only, settings persistence |
| Integrated 4U QA (QA-A…J) | `godot --headless --path . -s res://tests/qa/test_phase4u_qa.gd` | 27 / 0 | asset manifest, weapon sprites, grotto 10 seeds, animation, Guardian telegraphs + cues, habitats, presets, audio kinds, UI at 800×600 / 960×540 / 1280×720 / 1920×1080, v1 / v2 / 4O / 4T / 4U saves, persistence, malformed refusal, 100-load soak |
| Asset audit (QA-A) | `python3 tools/art/asset_audit_4u.py --check` | exit 0 | 783 PNGs: 649 referenced clean, 134 unreferenced, 0 failing |
| Web QA-K | `node tests/web/web_playthrough_4u.mjs http://127.0.0.1:8799/index.html?noenemy <out>` | **22 / 22** | boot, menu, walk + dash, animation + held weapon, LMB fire + sound, RMB lock, mining, beacon A activation, inventory, map, graphics preset by clicks, capsule state, Frontier + beacon B, travel B→A by panel click, return A→B, companion ability, cave → Mistfall Grotto by WASD, grotto discovery, K, reload, persistence, 0 console / page errors |
| Benchmark | `godot --headless --path . -s res://tools/qa/benchmark_4u.gd -- 10` | 15 scenarios + transit PASS | `PERFORMANCE-4U.md` (headless only; GPU PENDING HARDWARE) |
| Screenshots | `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s res://tools/qa/capture_4u_screens.gd -- <dir>` | 47 in-game + 4T before | `docs/screenshots/4u/` + `captions.json`; shot 45 = live F3 SHA after deploy |

CI (`.github/workflows/deploy-playtest.yml`): "Run Phase 4U QA", "Phase 4U asset audit (QA-A)" in
`build-and-headless`; Web group `commercial-4u` (`web_playthrough_4u.mjs:8799`).

## Full regression (clean worktree at `8f7721d`, headless)

| Suite | 4T baseline (`f0e7ec6`) | 4U |
|---|---|---|
| Main `tests/run_tests.gd` | 3081 / 0 | **3272 / 0** (+191 4U checks) |
| 4U / 4T / 4S / 4R / 4Q / 4P QA | — / 24 / 13 / 22 / 12 / 23 | 27 / 24 / 13 / 22 / 12 / 23 |
| 4O QA / reload soak 100 | 130 / 20 | 130 / 20 |
| 4N / 4M / 4E / 4L-II / 4K / 4J / 4I QA | 62 / 314 / 36 / 312 / 235 / 25 / 23 | same, 0 failed |
| Floor+minimap / wildlife+cave / camera+RMB+boss / explorer field | 19 / 21 / 42 / 23 | same, 0 failed |
| Memory loop (10) | PASS | PASS (+0 nodes / orphans / objects) |
| Asset audit | — | exit 0 |

Later commits on the branch (`7697efe` weapon grip height, docs) were re-checked with `test_presentation_4u`
(23 / 0); CI runs every suite again on the merged SHA.

## Bugs found by these suites

4U-01, 4U-02 (E priority), 4U-03 (console error, Web only), 4U-04 (test route), 4U-05 (P1: travel to an unloaded
Frontier beacon refused — found by Web QA-K, missed by the headless test whose beacon sat in a static zone). See
`BUG-REGISTER-4U.md`.

## Limits

- No GPU: FPS numbers are headless; RTX 3050 PENDING HARDWARE.
- Public github.io not reachable from the container: live check is done on the deployed `gh-pages` tree served
  locally; the public URL is UNVERIFIED here.
- Fresh-save playtest is an agent run (`QAJ_FRESH=1`), not a 30-minute human session: PENDING HUMAN REVIEW.
