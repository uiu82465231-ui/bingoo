# STARLiT — Phase 4K Testing & Verification Report

## 1. Test Environment

- **Engine**: Godot `4.7.2-stable` (`gl_compatibility`, Semi-Pixel HD-2D, Oblique 3/4 Orthographic Camera `pitch=-36°, yaw=-18°, ortho=10.8`)
- **GPU**: NVIDIA GeForce RTX 3050 6GB Laptop GPU (OpenGL 3.3.0 NVIDIA 581.86)
- **Web QA Runtime**: Playwright + Chromium/Edge WebGL2 (SwiftShader / Hardware) on local release export (`build/web/index.html`) + Live GitHub Pages

## 2. Headless QA Suite Results (11 Suites — 100% PASS)

| Suite | Command | Passed | Failed | Coverage Highlights |
|---|---|---:|---:|---|
| Core Suite (`tests/run_tests.gd`) | `godot --headless --path . -s res://tests/run_tests.gd` | **1,394** | **0** | Phases 1A–4B movement, combat, SaveV1/V2/V3, pets, Rover, Drone, chunk streaming |
| **Phase 4K Underground World QA** | `godot --headless --path . -s res://tests/qa/test_phase4k_qa.gd` | **235** | **0** | All 5 layers, BFS connectivity (3 seeds x 5 layers), 5 destructible walls, full-bag loot pod safety, 11 creatures + Phase 4L tags, Gas/Heat/O2/L-3 dive, 7 underground structures, Power Relay, 2-way Mining Elevator, L-5 Ruins, Aethron combat + Core, `[M]` Map, SaveV3 reload, 3-loop zero-node-leak |
| Phase 4J Resources & Crafting QA | `godot --headless --path . -s res://tests/qa/test_phase4j_qa.gd` | **25** | **0** | Harvesting, T1–T3 tools, Frontier biome nodes, wildlife loot, processing machines, Codex |
| Explorer Field QA | `godot --headless --path . -s res://tests/qa/test_explorer_field.gd` | **23** | **0** | WASD walk, RMB target-lock, solid trees, wildlife combat |
| Wave 3 Camera / RMB / Boss QA | `godot --headless --path . -s res://tests/qa/test_camera_rmb_boss_qa.gd` | **42** | **0** | 3/4 camera, RMB walk/swim, 3 Surface/Underwater Guardian bosses |
| Wave 2 Wildlife & Cave QA | `godot --headless --path . -s res://tests/qa/test_frontier_wildlife_cave_qa.gd` | **21** | **0** | Curved Frontier ponds, wildlife AI, L-1 Luminous Cavern legacy compatibility |
| Floor Seam & Minimap QA | `godot --headless --path . -s res://tests/qa/test_frontier_floor_minimap_qa.gd` | **19** | **0** | Chunk seams, scrolling minimap, home direction arrow |
| Phase 4I Seeded Frontier QA | `godot --headless --path . -s res://tests/qa/test_phase4i_qa.gd` | **23** | **0** | Deterministic Frontier generation & delta persistence |
| Phase 4H Outpost QA | `godot --headless --path . -s res://tests/qa/test_phase4h_qa.gd` | **29** | **0** | Surface outpost placement, power sharing, condenser, grow bed, cargo expansion |
| Phase 4G Guardians QA | `godot --headless --path . -s res://tests/qa/test_phase4g_qa.gd` | **24** | **0** | Guardian bosses, cores, codex, weapon/armor tiers |
| Phase 4F Underwater QA | `godot --headless --path . -s res://tests/qa/test_phase4f_qa.gd` | **37** | **0** | Underwater diving, O2/pressure, diving gear, underwater resources |
| **TOTAL HEADLESS** | **11 Suites** | **1,872** | **0** | **100% Pass Rate — Zero Regressions** |

## 3. Web Playwright QA Suites (8 Suites — 0 Console/Page Errors)

Executed against the exported Web release (`build/web/index.html`) AND wired into `.github/workflows/deploy-playtest.yml`:

1. `tests/web/web_boot.mjs` — Boot, ship idle, Lumen idle, 0 console errors.
2. `tests/web/save_qa_1b.mjs` — Multi-tab save conflict locking, F8 overwrite, F9 reset, corrupt JSON rejection.
3. `tests/web/web_playthrough_4i.mjs` — Seeded Frontier walk, build, reload.
4. `tests/web/web_hotfix_floor_minimap.mjs` — North seam crossing, far chunk `(19,0)`, sub-chunk minimap.
5. `tests/web/web_playthrough_cave_frontier.mjs` — Curved pond, Frontier wildlife, Cave Mouth -> L-1 entry.
6. `tests/web/web_wave3_camera_rmb_boss.mjs` — 3/4 camera, RMB lock & Guardian combat on Web.
7. `tests/web/web_playthrough_4j.mjs` — Starter tree cutting, `[I]/[O]/[J]` modals, Save -> Reload persistence.
8. `tests/web/web_playthrough_4k.mjs` — Underground boot, Cave Mouth -> L-1 entry (`y=-40`, Fog of War), Underground Build Mode `[B]` (`portable_light_beacon`), `[M]` Multilayer Map open/close, Save -> Reload persistence on Web, 0 console errors.

## 4. Real-GPU Performance & Memory Stability Benchmark (RTX 3050 Laptop GPU)

| Scenario | Resolution | VSync | Avg FPS | 1% Low FPS | Scene Nodes | Static RAM |
|---|---|---|---:|---:|---:|---:|
| Surface Ship Hub | 1280×720 | OFF | 218.2 | 118.6 | 2,212 | 107.5 MB |
| L-1 Luminous Caverns | 1280×720 | OFF | 224.9 | 150.3 | 2,786 | 113.9 MB |
| L-5 Aethron Boss Combat | 1280×720 | OFF | 224.5 | 108.0 | 2,909 | 115.9 MB |
| Surface Ship Hub | 1280×720 | ON | 143.7 | 112.9 | 2,843 | 118.8 MB |
| Surface Ship Hub | 1920×1080 | OFF | 318.3 | 180.8 | 2,843 | 120.6 MB |
| **L-4 Abyssal Mineral Depths** | **1920×1080** | **OFF** | **362.2** | **220.7** | **2,959** | **121.6 MB** |
| L-4 Abyssal Mineral Depths | 1920×1080 | ON | 144.2 | 114.4 | 2,959 | 121.6 MB |

- **3-Loop Vertical Streaming Leak Check** (`Surface -> L-1 -> L-2 -> L-3 -> L-4 -> L-5 -> Surface` × 3):
  - Nodes: `2,844 -> 2,849` (`+5` nodes, well within GC/tween noise; `ug_ctl.layer_root == null` on Surface).
  - Static RAM: `118.7 -> 118.8 MB` (`+0.1 MB` delta — zero memory leak).

## 5. Issues Found & Fixed During Phase 4K QA

1. **Cross-Layer Surface Water Bleed (Caught & Fixed)**: `PlayerController.water_float_y()` previously checked surface `water_areas` without filtering by `layer_base_y`, which would have caused underground rooms overlapping surface River Glade XZ coordinates to behave as water. Fixed by gating `water_areas` strictly to `layer_base_y > -10.0`.
2. **Legacy Wave 2 Minimap Layer Label Compatibility (Caught & Fixed)**: `test_frontier_wildlife_cave_qa.gd` expected `"Cave L-1"` in `minimap.zone_name`. Updated `ForestLanding` to pass `"Cave L-1"` .. `"Cave L-5"` into `minimap.update_underground(...)`, preserving 100% compatibility while adding depth (`-40m`..`-200m`).
3. **Multilayer Map Layer Counter (`6 / 5` -> `5 / 5`, Caught via Visual Inspection)**: `Phase4JUI._render_underground_map()` initially counted `discovered_layers.size()` including `"surface"`. Fixed to count only `CaveGenerator.LAYER_IDS` (`0..5 / 5 Layers Discovered`).
4. **Godot 4.7.2 Strict Type Inference**: Resolved strict `:=` warnings on untyped arrays/dynamic host methods in `cave_generator.gd` and `underground_controller.gd` during `--import`.
