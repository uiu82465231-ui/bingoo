# STARLiT — Testing (Phase 4V)

All tests write only under `user://test_saves/`. Run `godot --headless --path . --editor --import` first.

## New 4V suites

| Suite | Command | Checks |
|---|---|---|
| Asset pipeline | `STARLIT_TEST_ONLY=test_asset_pipeline_4v godot --headless --path . -s res://tests/run_tests.gd` | 20: slots, fallbacks, synthetic delivered sheets (Lumen, explorer, weapon), tool family poses, incomplete Guardian set ignored |
| Audio | `STARLIT_TEST_ONLY=test_audio_4v …` | 47: 8 buses + sends, volumes applied / persisted / old settings files, routing, voice limits + repeat guard, context precedence, seamless loops, scene switching, focus pause, Guardian `defeated` → victory, Settings rows |
| UX | `STARLIT_TEST_ONLY=test_ux_4v …` | 29: bag 5 / 8 + evaluation + V1 / V2 / cargo saves, Guardian summary, automatic tips, HUD tracker, icons, layout, tier tip, Diagnostics review / save / no private data |
| 4V QA | `godot --headless --path . -s res://tests/qa/test_phase4v_qa.gd` | 29: QA-A assets (+ importer self-test), B player, C companions, D Guardians, E slot batches, H audio in the real scene, I UI, J saves + 100-reload soak |
| Web 4V | `node tests/web/web_playthrough_4v.mjs http://127.0.0.1:8800/index.html?noenemy <out>` | 22 real-input steps (see the file header) |
| Importer | `python3 tools/art/import_assets_4v.py --self-test` | 8 / 8 |

## Tools

| Tool | Purpose |
|---|---|
| `tools/qa/memory_audit_4v.gd -- 300` | loads the 4U fixture N times, samples every 25 after a 10-load warm-up, growth per 100 |
| `tools/qa/benchmark_4v.gd -- <rounds> [preset]` | 17 scenarios + transit / beacon rounds, audio metrics; Guardians must engage before measuring |
| `tools/qa/bag_eval_4v.gd [-- 3 5 6 8]` | early-route forced returns per bag size |
| `tools/qa/ui_resolution_4v.gd -- <dir>` (Xvfb) | HUD / Settings at 4 resolutions, overlap + bounds checks |
| `tools/qa/capture_4u_screens.gd` + `capture_4v_extra.gd` + `assemble_4v_screens.py` | the 31-shot set |

## CI (`.github/workflows/deploy-playtest.yml`)

Added in the headless job:
- Phase 4V QA;
- importer self-test and `--status`;
- slot table regeneration with `git diff --exit-code`.

Added to the Web matrix: group `alpha-4v`, running `web_playthrough_4v.mjs` on port 8800.

## Results (agent runs)

| Run | Result |
|---|---|
| Baseline `aa0e86b` main suite | 3272 passed / 0 failed; 19 QA suites, memory loop and asset audit green |
| Bag change before test fixes | 21 checks in 7 suites assumed a 3-slot bag: fixed (BUG-REGISTER-4V) |
| `test_asset_pipeline_4v` | 20 / 0 |
| `test_audio_4v` | 47 / 0 |
| `test_ux_4v` | 29 / 0 |
| `test_phase4v_qa` | 29 / 0 |
| `test_phase4h_qa` (updated) | 29 / 0 |
| Final regression at `0a47a30` (clean worktree) | main 3368 / 0; 21 QA suites green after the 4N, 4E and 4J full-bag fixes (4N 62/0, 4E 36/0, 4J 25/0, re-run on the fixed tests); memory loop PASS; asset audit, importer self-test, slot table diff OK |
| Web 4V playthrough | 22 / 22, 0 console / page errors |
| Agent fresh-save Web run (4T route) | 16 / 16, 0 errors, 504 s real |
| benchmark_4v (3 rounds) | 17 scenarios measured, Guardians engaged, transit PASS (see PERFORMANCE-4V) |
| `test_presentation_4u`, `test_beacon_travel_4u`, `test_forest_landing`, `test_lookout_survey`, 1B / 2A / route / survey / rover rules | green |
| UI resolution QA | PASS, 0 issues at 800×600, 960×540, 1280×720, 1920×1080 |
| Memory audit (300 loads) | static RAM +0.00 / +0.04 / +0.04 MB per 100 loads; nodes, orphans, resources, audio players +0; replaced states alive 0 |
