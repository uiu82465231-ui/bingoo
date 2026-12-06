# STARLiT Phase 4P — Verification, QA, Memory Soak & GPU Benchmarks

## Automated Test Suites (100% Pass, 0 Script Errors)

| Suite | File | Scope | Result |
|---|---|---|---|
| **Full Headless Regression** | [`tests/run_tests.gd`](../tests/run_tests.gd) | All 48+ unit & integration suites (Phase 1A–4P) | **2,855 / 2,855 PASS** |
| **P1 Construction Unit** | [`tests/unit/test_construction_4p.gd`](../tests/unit/test_construction_4p.gd) | 12 modules, Lv0–3, BFS support, dismantle guard, hatch, SaveV3 | **31 / 31 PASS** |
| **P2 Blueprint Unit** | [`tests/unit/test_blueprint_4p.gd`](../tests/unit/test_blueprint_4p.gd) | 16×16 capture, zero dup, rotate/mirror, atomic build, ghosts, SaveV3 | **21 / 21 PASS** |
| **P3 Vertical Logistics Unit** | [`tests/unit/test_vertical_logistics_4p.gd`](../tests/unit/test_vertical_logistics_4p.gd) | 18 buildings, 12 recipes, 21 DAG nodes, ramps, lifts, mid-transit save | **42 / 42 PASS** |
| **P4 Advanced Energy Unit** | [`tests/unit/test_energy_4p.gd`](../tests/unit/test_energy_4p.gd) | Solar weather/time curve, crystal gen, batteries, backup, breaker, SaveV3 | **29 / 29 PASS** |
| **P5 Cargo Network Unit** | [`tests/unit/test_cargo_network_4p.gd`](../tests/unit/test_cargo_network_4p.gd) | Cross-layer routes, stock policies, reservations, safe mid-flight dismantle | **27 / 27 PASS** |
| **P6+P7 Analytics & Vehicles** | [`tests/unit/test_analytics_vehicles_4p.gd`](../tests/unit/test_analytics_vehicles_4p.gd) | 60-slot ring buffers, bottlenecks, 8 Rover + 6 Drone upgrades, SaveV3 | **34 / 34 PASS** |
| **P8+P9 Modular Spaceship** | [`tests/unit/test_spaceship_4p.gd`](../tests/unit/test_spaceship_4p.gd) | 11 rooms, 10 comps, adjacency, build queue refund, fuel, 9/9 readiness | **56 / 56 PASS** |
| **Phase 4P Integrated Scene QA + 100-Load Soak** | [`tests/qa/test_phase4p_qa.gd`](../tests/qa/test_phase4p_qa.gd) | Real 3D walk on/under Lv1 decks, hatch, blueprints, ship rooms, 5 legacy saves, 100-load memory soak | **23 / 23 PASS** |
| **Phase 4P Web Playthrough** | [`tests/web/web_playthrough_4p.mjs`](../tests/web/web_playthrough_4p.mjs) | Real Edge WebGL: WASD, `[K]` save/reload, `[B]` + `]`/`[`, `[8]` 4 new tabs, F3 SHA, 0 console/page errors | **18 / 18 PASS** |
| **Phase 4M Web Regression** | [`tests/web/web_playthrough_4m.mjs`](../tests/web/web_playthrough_4m.mjs) | Real Edge WebGL: factory, crusher, drone, all 8 tabs, `Bio-Tech I` click, Build Mode search, save/reload, 0 errors | **16 / 16 PASS** |

## 100-Load Memory & Orphan Soak (`tests/qa/test_phase4p_qa.gd`)
Verified zero `RefCounted` cycles across all Phase 4P sub-states (`ConstructionState`, `BlueprintState`, `FactoryAnalytics`, `VehicleEngineering`, `SpaceshipState`, `IndustryState` WeakRef planet link):
- **Old `GameState1B` alive after 10 / 50 / 100 reloads**: `0` / `0` / `0`
- **Scene tree node count (`1 -> 100` loads)**: `2,939 -> 2,939` (`+0` drift)
- **Orphan nodes**: `0`
- **Static memory (`1 -> 100` loads)**: `206.2 MB -> 206.2 MB` (`+0.0 MB` drift)

## Real-GPU Benchmark Matrix (NVIDIA GeForce RTX 3050 6GB Laptop GPU, `gl_compatibility`)
Measured via [`tools/qa/benchmark_4p.gd`](../tools/qa/benchmark_4p.gd):

| Scenario | Description | Resolution / VSync | Avg FPS | Mean ms | p95 ms |
|---|---|---|---:|---:|---:|
| **A** | 240 structures multi-level factory (`Lv0`–`Lv2`) | 1280×720 VSync ON | **60.0** | 16.67 | 21.28 |
| **A** | 240 structures multi-level factory (`Lv0`–`Lv2`) | 1280×720 VSync OFF | **168.3** | 5.94 | 12.45 |
| **B** | Full 11-room + 10-comp Modular Ship + Shipyard UI | 1280×720 VSync ON | **60.0** | 16.66 | 17.49 |
| **B** | Full 11-room + 10-comp Modular Ship + Shipyard UI | 1280×720 VSync OFF | **222.1** | 4.50 | 6.18 |
| **C** | Blueprint capture + 3D translucent Ghost Plans | 1280×720 VSync ON | **60.0** | 16.67 | 18.88 |
| **C** | Blueprint capture + 3D translucent Ghost Plans | 1280×720 VSync OFF | **243.0** | 4.11 | 8.05 |
| **D** | Analytics Dashboard open + 176 live structures | 1280×720 VSync ON | **60.0** | 16.66 | 20.82 |
| **D** | Analytics Dashboard open + 176 live structures | 1280×720 VSync OFF | **202.3** | 4.94 | 10.20 |
| **E** | Combined Stress: 240 structs + 9/9 Modular Ship + Rain | 1280×720 VSync ON | **60.0** | 16.66 | 21.63 |
| **E** | Combined Stress: 240 structs + 9/9 Modular Ship + Rain | 1280×720 VSync OFF | **155.2** | 6.44 | 12.40 |
| **E (1080p)** | Combined Stress: 240 structs + 9/9 Modular Ship + Rain | 1920×1080 VSync ON | **60.0** | 16.67 | 21.01 |
| **E (1080p)** | Combined Stress: 240 structs + 9/9 Modular Ship + Rain | 1920×1080 VSync OFF | **154.3** | 6.48 | 12.35 |

## Visual Evidence Gallery (`docs/screenshots/4p/`)
- `01`–`29`: Real RTX 3050 1280×720 screenshots captured via [`tools/qa/capture_4p_shots.gd`](../tools/qa/capture_4p_shots.gd) covering multi-level construction, blueprints/ghosts, vertical logistics, solar/breaker grid, cross-layer cargo hubs, analytics dashboard, vehicle workshop & upgrades, all 9 cutaway ship rooms, exterior thrusters/antenna, 9/9 Departure Readiness & Star Map banner.
- `30`: Live GitHub Pages Web build F3 overlay verification (`https://uiu82465231-ui.github.io/bingoo/`).

## Commands
```bash
# Full headless suite (all 48+ suites)
godot --headless --path . --script res://tests/run_tests.gd

# Phase 4P integrated 3D QA + 100-load soak
godot --headless --path . --script res://tests/qa/test_phase4p_qa.gd

# Real-GPU benchmark matrix (A-E)
godot --path . --script res://tools/qa/benchmark_4p.gd

# Web playthrough QA (against local or live URL)
node tests/web/web_playthrough_4p.mjs --url "http://127.0.0.1:8799/index.html?noenemy"
node tests/web/web_playthrough_4m.mjs "http://127.0.0.1:8799/index.html?noenemy" /tmp/out
```
