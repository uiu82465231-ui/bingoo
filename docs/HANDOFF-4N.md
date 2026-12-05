# STARLiT Phase 4N — Handoff (Living Planet & Dynamic Ecosystem)

Branch `feature/starlit-phase-4n-living-planet` from `origin/playtest` f5fdb37 (Phase 4M, live build verified).
Godot 4.7.2, GL Compatibility. Design and rules: [LIVING-PLANET](LIVING-PLANET.md). Tests: [TESTING-4N](TESTING-4N.md).
Screenshots: [`docs/screenshots/4n/`](screenshots/4n/CAPTIONS.md).

## 1. What a player sees

- **The HUD status panel has a new line** (top left): light phase · season · day, then the weather. The forecast
  turns amber about 20 s before an event ("Forecast: Spore wind in 14s (reeds lean east)") and a chime plays.
  Underground it reads "Surface: …"; on the Spore moon it is hidden (the planet clock pauses there).
- **Spore wind (the first loop):** mint motes drift and the marsh reeds lean harder. The moths leave the reeds and
  feed lily to lily, and each feed opens the paired bankside pod. A ready pod glows mint with a ring at its
  foot. Lumen (Follow) drifts toward it and the Lumen line reads "senses ready pollen N m away". RMB + E is a
  0.9 s harvest hold (moving, getting hurt or stepping away cancels it and changes nothing). +1 Wetland pollen
  goes to the bag and the Codex, and the pod shrinks to a navy bud (recovering). At a Grow Bed, E plants it and
  E waters it.
- **Alien rain:** streaks fall around the explorer (not aboard the ship, not underground). Open-air Grow Beds
  are watered once per rain event. Shellbacks tuck in at home, moths shelter low, and the Nomad Trader moves
  under the dome-tent front; its E point stays reachable.
- **Seasons:** spore season and wet season, 3 days each (one day is 8 min). Wet season: rain is more likely
  and Grow Beds grow 25 % faster. Every 3rd weather event is a spore wind, so pollen exists in every season.
- **Light:** misty dawn → blue dusk → deep night, twilight only. Ambient and moon light never drop below 0.42.
- **Animals:** the Shard Strider hunts other species at deep night and in the spore wind. The prey bolts and
  the strider goes home; there is no kill. Any animal backs off from a working machine (Working / Low Power /
  Moving) and comes back once it is quiet. "No Power" is quiet too. Walkers stay on low, flat floor; flocks
  keep a 1.2 m gap.
- **Crystal mist (rare):** from the 4th event on, 30 % of calm segments. A crystal point appears at a seeded site
  while it lasts. E claims 2 Crystal fragments once (all-or-nothing; with a full bag the point stays).

## 2. Where it lives

| Piece | File |
|---|---|
| Clock, weather segments, seasons, light, rain on beds, mist, factory noise grid | `scripts/game/planet_state.gd` (`state.planet`) |
| HUD line, light, rain/motes, Lumen hint, trader shelter, mist point | `scripts/world/planet_controller.gd` |
| Pod states, moth modes | `scripts/world/wetland_ecology.gd` |
| Pod harvest hold | `scripts/world/forest_landing.gd` (`_start_pod_harvest`, `_tick_pod_harvest`) |
| Wildlife behaviours, cap rebalance, separation | `scripts/world/frontier_controller.gd` |
| 4E views (`weather_ms`, `pollen_air`), Grow Bed rate | `ecosystem_state.gd`, `outpost_state.gd` |
| Tuning | `data/definitions/tuning_1b.json` → `planet` |
| Save | SaveV3 optional `planet_4n` block (strict, all-or-nothing) |

Controls are unchanged (E, RMB, I, K, V, F3); no new key.

## 3. Results (headless, this container)

| Gate | Baseline f5fdb37 | 4N |
|---|---|---|
| Main suite | 2148 / 0 | 2215 / 0 (+67 `test_planet_rules`) |
| QA 4N (new) | — | 62 / 0 |
| QA 4M | 302 / 0 | 302 / 0 |
| QA 4L-II | 312 / 0 | 312 / 0 |
| QA 4E | 35 / 0 | 36 / 0 (one start-state check added, see TESTING-4N) |
| Wildlife & cave | 21 / 0 | 21 / 0 |
| Floor & minimap hotfix | 19 / 0 | 19 / 0 |
| QA 4I | 23 / 0 | 23 / 0 |
| Web 4N (new, real export, real keys) | — | 19 / 19 |

**Owner bug spots** are checked under 4N weather, in QA 4N section 9:
- Walk + dash from (40, 0, 1) north across z = -3, in rain and in the spore wind: the explorer stays on the floor
  (min y 0.00), ends at z ≈ -7.7, and the minimap shows "Frontier (0,-1)".
- Walking straight at a trunk: the explorer never enters its cylinder.
- Marsh edge, four legs around the bank: no fall-through and no respawn.
- **RMB on moving animals:** 60 / 60 clicks resolve the animal they are drawn on. Before the fix it was 36 / 60,
  because flocked moths stacked on the same spot. Fix: wildlife keeps a 1.2 m gap.

The Web 4N playthrough also crosses z = -3 with real WASD and checks that the chunk window changes. It found that
the marsh is reached from the north pocket only through a 1 m gap at z ≈ -18, between the Crystal Highlands
west wall and the marsh rim wall. The route uses that gap (see §6).

## 4. Performance (headless, NOT a GPU benchmark)

`tools/qa/benchmark_4n.gd -- 22 3`: the same scene, seed and 242-building factory, the same warm-up. Each round
goes ship → (40, 0, 1) → marsh → cave L-1 → ship. Both runs were in this container with nothing else running.
These are CPU frame costs with the headless dummy renderer.

| Round | 4M f5fdb37 mean / p95 / physics | 4N mean / p95 / physics | 4N planet tick |
|---|---|---|---|
| 1 | 6.92 / 14.79 / 18.72 ms | 6.93 / 15.14 / 18.51 ms | 23.0 µs |
| 2 | 6.91 / 14.90 / 18.85 ms | 6.91 / 15.30 / 18.69 ms | 23.9 µs |
| 3 | 6.95 / 15.42 / 19.82 ms | 6.93 / 14.98 / 19.29 ms | 25.6 µs |

- Nodes: 4786 → 4795 (+9: the emitters, the mist point and the HUD line).
- Static RAM: 219.6 → 220.4 MB.
- Industry 100 ms step: 4.0–4.5 ms on both (the first 4M sample, 6.4 ms, was a warm-up outlier).
- The noise grid is rebuilt once per game second, not per frame.

**RTX 3050 check (to run on real hardware):** `godot --path . -s res://tools/qa/benchmark_4n.gd -- 22 3` on both
SHAs. Record the fps and p95 here.

## 5. Save

- Pre-4N saves load with a fresh clock.
- A mid-storm save, on headless and on Web, reloads into the same segment, phase and remaining time.
- A post-reward save keeps the mist claim and the rained-bed marks.
- A corrupt `planet_4n` block fails the whole load and leaves state untouched. The QA covers 9 corrupt cases.
- All other blocks (`industry_4m`, `companions_4l(2)`, `ecosystem`, …) still read; the main suite's save tests are
  green.

## 6. Known bugs / limits

- **The marsh gap is narrow (1 m, z ≈ -18, x 43–44.3).** Reaching the marsh from the north pocket on foot is
  possible but fiddly with click orders. This geometry predates 4N (the west wall is built by `_crystal_highlands()` in the generator).
  Repro: load `tests/fixtures/saves/save_v3_4n_web.json`, then RMB-walk from (42.2, 0, -12.5) toward
  (46.2, 0, -21.8). The explorer stops on the wall corner at (43.5, 0, -18).
  Suggested fix (not done, it is layout work): widen the gap or add a ramp.
- **Under SwiftShader (CI and the screenshots), game time runs about 4× slower than wall time.** The Web tests
  wait on game events with long wall-clock limits.
- The weather has no sound loop yet; there is only the forecast chime and tones.
- Frontier wildlife state is derived each frame and not saved. After a reload, animals resume from their
  homes. This is by design: the cap and the ids are deterministic.
- There is no offline catch-up: the clock only runs while the game runs.
- The future events (magnetic storm, eclipse, meteor shower) are documented in LIVING-PLANET and not built.

## 7. Commits, CI and deploy

| Commit | What |
|---|---|
| 1887a03 | Planet clock, weather segments, seasons, light, pod harvest hold, fauna behaviours, rain on beds, mist, factory noise, HUD line, SaveV3 `planet_4n`, unit + QA + Web tests, CI split into 3 jobs |
| 80228ca | Mid-storm Web reload check, owner bug-spot QA, readable moth flocks (1.2 m gap), capture script |
| 6edd599 | HUD layout QA at 3 sizes, robust Web waits, screenshots, handoff/testing docs |
| 791caf4 | CI: a feature-branch `workflow_dispatch` runs build + Web QA without deploying (deploy only on playtest; concurrency per branch); the Web 4N bed approach |
| 3bf84f2 | Web 4E: focus the canvas before K, then poll for the save |
| c2a0535 | Web suites: 120 s Playwright action timeout (screenshot waits on slow runners) |
| 71278e4 | Web 4M: retry the Research click like the crusher toggle; handoff CI notes |
| c0921a7 | Web 4M: diagnostics on the Research check |
| d50149f | Weather hints queue behind other toasts (game fix); Web 4N RMB retry on a steady screen point |

Feature-branch CI (QA only, no deploy):
- **47477049933** (791caf4): headless passed. Failures were the Web 4E save timing (newly in CI) and a wave3 screenshot
  timeout.
- **47479679885** (3bf84f2): headless passed; Web 4M, 4E, **4N 19/19** and the companions group passed. Two screenshot
  timeouts (`web_boot`, wave3).
- **47482730663** (c2a0535): headless and three Web groups passed, including `web_boot` and wave3. Web 4M failed its
  Research click once; that check had passed in both earlier runs. Fixed with the same retry the crusher toggle uses.
- **47485694964** (71278e4): Web 4M Research failed again.
- **47488742926** (c0921a7): with the diagnostics, Web 4M passed; the Start button worked and research ran at world
  45 s. Two real findings came out of these runs:
  - `save_qa_1b` waited forever for "Saved in another tab". A weather hint had replaced that toast; this is now a game
    fix, with hints queued behind visible toasts.
  - Web 4N RMB missed once while the camera was still easing; the test now waits for a steady screen point.

- **47492827392** (d50149f): **every job passed.** Build + headless took 14 min; the four Web groups ran in parallel in 6–17 min.
  The deploy was skipped, because this was a feature branch. This SHA's tree is what was merged into playtest.

The CI now runs as three jobs:
- `build-and-headless`: every headless suite, then one Web export uploaded as `web-build-<sha>`.
- `web-qa`: a matrix of 4 groups that all share that artifact.
- `deploy`: needs both; it publishes the same artifact to `gh-pages`.

The CI run, deploy and live check are recorded in the final report.
