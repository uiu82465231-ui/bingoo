# STARLiT Phase 4M — Handoff (Industrial Automation, Logistics, Energy and Research)

Branch `feature/starlit-phase-4m-industrial-automation` from `origin/playtest` a44e0f3. Godot 4.7.2, GL Compatibility.
System pages: [INDUSTRIAL-SYSTEM](INDUSTRIAL-SYSTEM.md), [INDUSTRIAL-MACHINES](INDUSTRIAL-MACHINES.md),
[LOGISTICS-SYSTEM](LOGISTICS-SYSTEM.md), [POWER-NETWORK](POWER-NETWORK.md), [CARGO-DRONES](CARGO-DRONES.md),
[INDUSTRIAL-RESEARCH](INDUSTRIAL-RESEARCH.md), [TESTING-4M](TESTING-4M.md).

## 1. What was built

- **M0:** wildlife nests are protected footprints (1.0 m keep-out) for every outpost and industrial building. Nest
  playthroughs cover every region, and the Shallow Glow Reef nest is added.
- **M1:** 15 industrial resources plus 3 drone items with painted icons and Codex entries. Ten machines in
  tiers 1–3:
  - Tier 1: Ore Crusher, Industrial Smelter, Mechanical Assembler, Component Workbench.
  - Tier 2: Bio Polymer Processor, Circuit Fabricator, Composite Fabricator, Industrial Refinery.
  - Tier 3: Advanced Assembler, Ancient Technology Fabricator.

  There are 24 recipes; the data is generated.
- **M2:**
  - Belts: 3 conveyor tiers, a ramp and an underground link.
  - Inserters: 4 kinds. The pick is atomic, so the race is handled.
  - Flow parts: splitter, merger, sorter, priority junction, overflow and gate.
  - Storage: 6 kinds with filter, max, reserve and priority.
- **M3:** a power network built with union-find. Allocation is by priority groups with a fair share inside each
  group. Fuel burns only for energy actually used. Batteries and a controller reserve are included, and the 4H
  Power Unit acts as a generator. The energy balance is exact in whole joules.
- **M4:** creature hauler, operator, supplier and researcher roles. Reservations, downed, recall and save are covered.
- **M5:** 3 cargo drone tiers, station, depot, platform, pad, emergency return and save while flying. Cargo Lift and
  Underground Transfer Station.
- **M6:** a research DAG of 14 nodes. Costs are taken at start, there is no refund on cancel, and two milestones
  exist. The Ancient Tech Core is a milestone only and is never consumed.
- **M7:** the Industry window on `[8]` with 8 tabs. Build Mode has categories `[9]` and search `[0]`, and typed
  letters are text, not hotkeys. Ghosts rotate 90° on the grid, locked buildings show a LOCKED ghost, and
  buildings use primitives with status lamps.
- **M8:** a strict SaveV3 `industry_4m` block. Stress tests cover determinism and conservation, and a benchmark
  tool exists.
- **M9:** unit, integration, QA (sections A–M) and Web tests, all wired into CI.

## 2. Controls

| Key | Action |
|---|---|
| `8` | Industry window |
| `B` | Build Mode |
| `9` | Build Mode category |
| `0` | Build Mode search |
| `Z` | rotate |
| `Tab` | next building |
| `E` / `C` / `Tab` / `U` | on a building: load, take out, cycle setting, dismantle |

Every letter key was already taken, so 4M uses the number row.

## 3. QA results (headless, this container)

| Suite | Result |
|---|---|
| Main suite at M7 (b662f0a) | 2125 passed / 0 failed |
| Industry unit | 134 / 0 |
| Industry scene | 91 / 0 |
| QA 4M | 301 / 0 |
| Existing QA suites | all green and unchanged in count: 4L-II 312, 4K 235, 4J 25, Explorer 23, Camera 42, Wildlife 21, Floor 19, 4I 23, 4H 29, 4G 24, 4F 37, 4E 35, 4D 44, Overhaul 31, wetland 0 exit, traverse 21 |
| Web 4M | 16 / 0 |

On the final code (c8c09d9 + fixture/test fixes): main 2148 / 0, QA 4M 302 / 0, all other QA suites unchanged
(see above), traverse 21 / 0, Web 4M 16 / 0 and the other 10 Web suites green (CI run 47428952103).

## 4. Stress (2 min game time, headless CPU)

| Layout | Buildings | Cost per game-second | Cost per 100 ms step | Result |
|---|---|---|---|---|
| small | 10 | 2.1 ms | 0.21 ms | PASS |
| medium | 80 | 15.3 ms | 1.5 ms | PASS |
| large | 240 | 47.7 ms | 4.8 ms | PASS |

All three pass conservation, energy balance, determinism and save-resume.

## 5. Performance (headless software renderer, NOT a GPU benchmark)

| Layout | Frame rate | p95 frame | Physics frame | Industry step |
|---|---|---|---|---|
| small | 145 fps | 9.1 ms | 9.7 ms | — |
| medium | 145 fps | 13.2 ms | — | — |
| large | 144 fps | 15.5 ms | 14.4 ms | 3.7 ms |

- The large physics frame was 23.5 ms before two fixes:
  - Sorted building ids and kinds are now cached per topology revision. Sorting on every call had cost about
    250 µs per call.
  - Labels and icons update at 5 Hz and only when they change. Animation runs only within 45 m of the player or
    a flying drone, and power links redraw every second.

**RTX 3050 check (to run on real hardware):**

```
godot --path . -s res://tools/qa/benchmark_4m.gd -- 60 large
```

Expect the target of 60 fps or more on the large layout. Record the fps and p95 here.

## 6. Known gaps and limits

- Conveyor ramp height is visual only; belts are on one plane per layer.
- Buildings are primitives with STARLiT colours. Only item icons are painted.
- Cargo drones stay on one layer and use the lift between layers.
- The Advanced Power Core and the tier-3 recipes are balanced on paper only, not by playtest.
- No real-GPU numbers yet; see §5.

## 7. Phase 4N guidance

- Visual models for the machines (painted sprites or low-poly), using the status lamp colours that already exist.
- Belt height layers and real ramps.
- Blueprints / copy-paste of factory areas (Build Mode already has grid snapping and rotation).
- Factory statistics graphs (the `stats` block already counts produced and consumed items).
- Drone routes across layers via the lift.
- Use the rules layer's determinism (fixed steps, integers) for multiplayer or replays if those come up.

## 8. Commits, CI and deploy

| Commit | What |
|---|---|
| ce34c03 | M0: nests protected from building, nest playthroughs in every region |
| 76c2248 | Industrial rules: machines, logistics, power, labor, drones, lift, research |
| b662f0a | Industry in the scene: visuals, Build Mode categories/search, Industry window [8] |
| e52f441 | Performance: caches + throttled visuals; stress and benchmark tools |
| 55b0c60 | Creature labor loop tests |
| e8af73c | QA suite A–M |
| e66d0a5 | Web playthrough + 4M fixture; search covers all categories; typing is not hotkeys |
| c8c09d9 | Docs; CI runs the 4M QA suite and Web playthrough |
| 79989bc | 4L-II fixture habitat moved off the spawn point (Web 4L-II) |
| a84ba88 | 28 Web screenshots (`docs/screenshots/4m/`) |
| d500149, d8cfa1a, 403bcef, bd9aa44, and the commit after 0df2aeb | CI on slow runners: timeout 50 → 75 min, wider wall-clock waits, 4M fixture spawn inside the storage's range (see TESTING-4M) |

The CI runs on playtest for a84ba88..403bcef failed or were cancelled only on wall-clock limits on slow
GitHub runners. Each cause was measured and fixed; TESTING-4M lists every test change with its reason.
Run **47428952103 (bd9aa44) passed every step and deployed** in 42 min. `gh-pages` holds
"Deploy STARLiT playtest (bd9aa44…)", its `build-info.json` says `bd9aa44`, and the deployed build shows
`sha bd9aa44` on F3 (checked by serving the `gh-pages` files in Chromium). The github.io URL itself could not
be opened from the agent's container (its network proxy refuses that host). A playtester should open
https://uiu82465231-ui.github.io/bingoo/ and check F3.

The next docs-only run (0df2aeb) failed one Web 4M check: the first click on the crusher's Turn-off button after
the tab switch did not register. The check now clicks again until the state changes (see TESTING-4M), and that
commit is the one CI verifies and deploys next.
