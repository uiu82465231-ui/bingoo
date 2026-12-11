# STARLiT Phase 4M — Testing

All tests use `user://test_saves/...`, never the player save. Software-renderer (headless) timings are
**not** a GPU benchmark.

## Suites

| Suite | File | What it covers | Result |
|---|---|---|---|
| Unit: industry rules | `tests/unit/test_industry_rules.gd` | Machines, belts, flow parts, inserter race, storage filters/reserves, power (no phantom energy, fuel = energy, battery, controller), creature labor (supplier + hauler + operator together, reservations, downed, recall, save), drones (3 tiers, emergency return, save while flying), lift, research DAG and the Ancient core milestone, SaveV3 round trip + strict rejects | 134 passed |
| Unit: protected footprints | `tests/unit/test_outpost_protect.gd` | M0: nests and protected areas refuse buildings | in the main run |
| Integration: nests in every region | `tests/integration/test_nest_regions_scene.gd` | M0 nest playthroughs | in the main run |
| Integration: industry in the scene | `tests/integration/test_industry_scene.gd` | F5 scene, real physics: Build Mode `[9]`/`[0]` (typing is not hotkeys), research through the window buttons, Build Mode places a powered crusher line, ore → fragments, 8 tabs at 960/1280/1920 with no click-through, save + reload | 91 passed |
| QA 4M, sections A–M | `tests/qa/test_phase4m_qa.gd` | A data/DAG, B machines, C logistics, D power, E labor, F drones, G lift, H research + Ancient core, K UI, L saves (V1/V2/V3 fixtures, damaged blocks), M stress | 301 passed |
| Stress | `tools/qa/stress_industry_4m.gd` | small / medium (80 buildings) / large (240): conservation (counts ore inside running cycles), energy balance, determinism (two runs equal), save-resume equal to an unbroken run | PASS ×3 |
| Benchmark | `tools/qa/benchmark_4m.gd <seconds> <small\|medium\|large>` | frame time / physics / industry step; prints "NOT a GPU benchmark" when headless | see HANDOFF-4M |
| Web 4M | `tests/web/web_playthrough_4m.mjs` + fixture `tests/fixtures/saves/save_v3_4m_web.json` (`tools/qa/make_save_fixture_4m.gd`) | Real keys and clicks in the Web build: window `[8]` tabs, Build Mode category and search, E/C on machines, research, drone route, F3 SHA, save/load | 16 passed |

Run:

```
godot --headless --path . --script res://tests/run_tests.gd
STARLIT_TEST_ONLY=industry godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . -s res://tests/qa/test_phase4m_qa.gd
godot --headless --path . -s res://tools/qa/stress_industry_4m.gd -- 120 large
godot --headless --path . -s res://tools/qa/benchmark_4m.gd -- 30 large
node tests/web/web_playthrough_4m.mjs "http://127.0.0.1:8790/index.html?noenemy" out/
```

CI (`deploy-playtest.yml`) runs the 4M QA suite after 4L-II and the Web 4M playthrough after the 4L-II one.
The job timeout was raised from 50 to 75 min after measuring (65 was tried first; on a slow runner the job reached the 4M Web step after about 45 min and the step itself needs 10–15 min). GitHub's `ubuntu-latest` runners come in a fast group
and a slow group: on a slow runner every Web step takes about 35–40% longer (Web 4I 97–101 s instead of 65–77 s;
the same on 3a6356d and 81b5b08 before 4M). A pre-4M and a 4M build at spawn have the same frame cost (headless
medians, three rounds each, and the same SwiftShader fps), so this comes from the runner, not from 4M. On a slow runner the
job reached the end of Web 4L-II after about 45 min, so the 4M Web step and the deploy no longer fit in 50.

### Web 4M on slow runners

On a slow CI runner SwiftShader drops to about 2 fps. `walkStep` (`tests/web/wasd_step.mjs`) holds a key for a wall-clock
time that shrinks with distance (down to 80 ms), so near a target a press can start and end inside one frame and the
explorer stops about 1 m short. The input storage stands south of the landing's low SouthEdge fence (z 18.5-19), on Seeded Frontier ground. Up to 4W-04 the
fixture spawned the explorer 2.0 m north of the storage, on the landing side of the fence, and [E] reached the storage through
the fence. Phase 4W-05A made [E] / [C] respect solid walls (`Interactable.has_line_of_sight_from`), so that spawn no longer works.
The 4M fixture now marks the Frontier chunks under the factory as discovered (world seed 40291, chunks -2,1 / -1,1 / -2,0), so the
real Frontier floor loads, and spawns the explorer 1.6 m west of the storage on that floor: inside the 2.4 m range with a clear
line of sight, so the first `E` needs no walk. (A checkpoint on undiscovered Frontier ground is sent back to the ship on load.)
`tests/qa/test_core_integrity_4w05a_qa.gd` covers both the wall (old spawn: no prompt, no transfer) and the repaired fixture.
Locally the playthrough takes about 195 s instead of about 13 min.
If the spawn ever moves, `web_playthrough_4m.mjs` approaches the input storage with presses of at least
300 ms until the storage's own prompt shows (inside its 2.4 m range). It also waits for conditions rather than fixed
sleeps (category, search, Esc, the save toast) and gives the game-time loops more room (crafting 240 s, drone 120 s).
Both loops stop as soon as their condition holds. The shared helper is unchanged. The crusher off/on check clicks the button again (up to 3 times) until the state changes. Once, on a
slow runner, the first click after the tab switch landed while the window was still laying out.

## Changes to existing tests (reason, before → after)

All of these follow from the M0 rule that wildlife nests have a 1.0 m keep-out, and from the new reef nest.
None of them weakens an assertion.

| Test | Before | After | Reason |
|---|---|---|---|
| `tests/qa/test_phase4h_qa.gd` outpost loop | Power Unit at (3.4, 5.8), condenser at (5.0, 5.8) | (2.6, 5.8) and (4.0, 5.8) | the condenser's edge was 0.55 m from the Crystal nest (6.2, 6.4) |
| `tests/qa/test_phase4j_qa.gd` processors | Alloy Furnace at (6.2, 7.6) | (6.2, 8.2) | edge 0.6 m from the same nest; still inside the Power Unit radius |
| `tests/integration/test_companion_scene.gd` | 3 surface nests | 4 (3 on land + the reef) | Phase 4M adds the Shallow Glow Reef nest on the surface layer |
| `tests/web/web_playthrough_4l_advanced.mjs` | riding flag wait 2.5 s; work-cycle wait 160 s (wall clock) | 8 s; 300 s | On a slow CI runner (game time at about 1/4 speed) the rider was already "RIDING" in the HUD and the miner was at 37.8 of 40 s when the waits ended. The checks themselves are unchanged. |
| `tests/web/web_wave3_camera_rmb_boss.mjs` | swim and west-bank loops: 45 s each (wall clock) | 90 s each | On a slow CI runner the explorer swam across and climbed out but stopped at x = -13.6, 0.4 m short of -14.0, when the 45 s ran out (it passed on the rerun). The check is unchanged. |
| `tests/web/save_qa_1b.mjs` | default wait 120 s (wall clock) | 240 s | On a slow CI runner the second game tab, opened while the first one runs, took 130 s to load the package. The checks are unchanged. |
| `tests/web/web_playthrough_4l.mjs` | 3 nests | 4, includes `nest_reef_a` | same |
| `tools/qa/make_save_fixture_4l.gd` + `save_v3_4l2_web.json` (4L-II fixture) | habitat (4.6, 7.8), storage (8.0, 7.6) | habitat (4.0, 8.2), storage (8.5, 7.6) | inside the new keep-out. A first move to (4.6, 8.8) put the habitat 1.5 m from the fixture's spawn (6.0, 9.4), so in the Web 4L-II run E beside the mount opened the habitat instead (3 of 13 failed); at (4.0, 8.2) it is 2.3 m away and Web 4L-II passes 13/13. Only the position was edited in the JSON, so the fixture stays a pre-4M save. |
