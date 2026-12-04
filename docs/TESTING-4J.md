# STARLiT — Phase 4J Quality Assurance & Performance Report (`TESTING-4J.md`)

> Comprehensive verification report for **Phase 4J: Resource Expansion, Harvesting, Crafting & Industrial Foundation** on Godot `4.7.2-stable` (`gl_compatibility`), Desktop + WebGL (Playwright Chromium/Edge).

---

## 1. Automated Headless Regression & Phase 4J QA Matrix

| Suite | Scope | Result |
| --- | --- | --- |
| `tests/run_tests.gd` | Core 1A–4B vertical slice (movement, dash, aim, mining, SaveV1–V3, Rover, Drone, Survey, Pet, Spore Moon) | **1,394 / 1,394 PASS** (0 fail) |
| `tests/qa/test_phase4j_qa.gd` | Phase 4J Sections A–H (Registry, Harvesting, Stump/Rubble Colliders, Tier 2/3 Gating, Seeded Frontier Nodes, Creature Loot & Zero-Duplication, Inventory/Crafting/Codex UI, 3 Processing Machines, Pre-4J SaveV3 Migration, Full End-to-End Playthrough) | **25 / 25 PASS** (0 fail) |
| `tests/qa/test_explorer_field.gd` | WASD movement, RMB target-lock (enemy & ore), solid tree/spire colliders, wildlife combat | **23 / 23 PASS** (0 fail) |
| `tests/qa/test_camera_rmb_boss_qa.gd` | 3/4 oblique camera, swim transitions, RMB lock-on, 3 Planet Guardian bosses (Vespara, Kryolith, Neravoss) | **42 / 42 PASS** (0 fail) |
| `tests/qa/test_phase4i_qa.gd` | Seeded Frontier determinism, cross-seam outpost building, bounded chunk streaming, SaveV3 | **23 / 23 PASS** (0 fail) |
| `tests/qa/test_frontier_floor_minimap_qa.gd` | North/West/Diagonal floor seams, Rover Gate & North-seam driving, scrolling minimap, HUD non-overlap | **19 / 19 PASS** (0 fail) |
| `tests/qa/test_frontier_wildlife_cave_qa.gd` | Curved ponds, Frontier wildlife, Luminous Cavern underground layer, 3-loop node stability (`2775 -> 2775 -> 2775`) | **21 / 21 PASS** (0 fail) |
| `tests/qa/test_phase4h_qa.gd` | Outpost OBB placement, Power Unit sharing, Water Condenser, Grow Bed, Ship Cargo Expansion | **29 / 29 PASS** (0 fail) |
| `tests/qa/test_phase4g_qa.gd` | Guardian Bosses, Weapon/Armor tiers, Navigation Core unlock | **24 / 24 PASS** (0 fail) |
| `tests/qa/test_phase4f_qa.gd` | Underwater diving, O2/Pressure, diving gear, 3 underwater zones, Ancient Signal | **37 / 37 PASS** (0 fail) |

---

## 2. Playwright WebGL QA Matrix (7 / 7 Suites, 0 Console Errors)

| Web Suite | Verified Real-Canvas Flows | Result |
| --- | --- | --- |
| `tests/web/web_boot.mjs` | WebGL boot, Explorer & Lumen ship state, 0 console errors | **4 / 4 PASS** |
| `tests/web/save_qa_1b.mjs` | SaveV3 integrity, corrupt-save lock, F9 new game, reload persistence | **4 / 4 PASS** |
| `tests/web/web_playthrough_4i.mjs` | Frontier Gate crossing, seed `40291` assignment, Frontier Outpost placement & reload | **6 / 6 PASS** |
| `tests/web/web_hotfix_floor_minimap.mjs` | North seam walk (`minY=0.000`), sub-chunk minimap scroll, far chunk `(19,0)` | **5 / 5 PASS** |
| `tests/web/web_playthrough_cave_frontier.mjs` | Frontier curved pond & wildlife, Luminous Cavern entry/mining/mid-cave reload/exit | **6 / 6 PASS** |
| `tests/web/web_wave3_camera_rmb_boss.mjs` | 3/4 oblique camera, WASD River Glade swim/climb, RMB lock Vespara -> cursor away -> LMB damage | **5 / 5 PASS** |
| `tests/web/web_playthrough_4j.mjs` | Starter tools & 24+ HarvestNodes, real `[E]` tree cutting -> `+1 Alien Wood` + Codex unlock, `[I]`/`[O]`/`[J]`/`Esc` modals, Save -> Browser Reload persistence, 0 console errors | **5 / 5 PASS** |

---

## 3. Real-GPU Performance Benchmark (GL Compatibility, RTX 3050 Laptop GPU)

Measured inside an active Seeded Frontier scene (`35` active `HarvestNode`s, `6` active Frontier Wildlife, `2,911` total scene nodes):

| Resolution & Mode | Avg FPS | Avg Frame Time | 1% Low FPS | Max Frame Spike | Static RAM (Peak) |
| --- | --- | --- | --- | --- | --- |
| `1280x720` VSync OFF | **380.0 FPS** | `2.63 ms` | **233.5 FPS** | `4.28 ms` | `115.0 MB` (`123.8 MB`) |
| `1280x720` VSync ON (144Hz) | **144.1 FPS** | `6.94 ms` | **101.9 FPS** | `9.81 ms` | `115.0 MB` (`123.8 MB`) |
| `1920x1080` VSync OFF | **353.6 FPS** | `2.83 ms` | **220.3 FPS** | `4.54 ms` | `116.6 MB` (`123.8 MB`) |
| `1920x1080` VSync ON (144Hz) | **144.1 FPS** | `6.94 ms` | **110.2 FPS** | `9.07 ms` | `116.6 MB` (`123.8 MB`) |

### Multi-Loop Chunk Streaming Node & Memory Stability
Three consecutive out-and-back trips from Ship (`0, 4`) to Seeded Frontier (`72, 5`) and back:
- **Loop 1**: `2,501` scene nodes | `114.9 MB` Static RAM
- **Loop 2**: `2,501` scene nodes | `114.9 MB` Static RAM
- **Loop 3**: `2,501` scene nodes | `114.9 MB` Static RAM
- **Result**: **0 node drift, 0.0 MB RAM growth** across repeated chunk streaming cycles.

---

## 4. Bugs Caught & Fixed During Phase 4J Verification

1. **Lookout Return Ramp Obstruction**: Initial placement of `hn_start_tree_a` at `(-7.8, 0, 2.2)` blocked the Lookout Survey return path (`(-8.9, 2.0) -> (-6.5, 4.5)`). Relocated to `(-7.2, 0, -1.8)` — all 1,394 legacy tests pass cleanly.
2. **Rover North-Lane Clearance in Frontier `(0,0)`**: Added explicit clearance (`x ∈ [38.5..43.5], z < 3.0`) for procedural Frontier `HarvestNode`s in chunk `(0,0)` so the Rover traverses `(0,0) -> (0,-1)` unimpeded (`test_frontier_floor_minimap_qa.gd` 19/19 PASS).
3. **Starter Basalt Pond Edge Overlap**: Visual screenshot inspection spotted `hn_start_basalt_b` overlapping the Forest Pond rim. Relocated `hn_start_basalt_a/b` onto dry rocky ground at `(10.6, -3.4)` and `(14.8, -4.2)`.
4. **Headless `SceneTree` Host Lookup for Wildlife Loot**: Updated `WildlifeBody._host_scene()` to fall back to `root.get_children()` when `current_scene` is null in standalone `SceneTree` tests, guaranteeing identical creature loot behavior in F5, Web, and headless QA.
5. **CI SwiftShader Timing Hardening**: Updated `tests/web/web_wave3_camera_rmb_boss.mjs` to reduce inter-step idle pauses and use `waitForFunction` polling on RMB lock & LMB damage so slow software-WebGL CI runners never flake.
6. **Basic Mining Tool Inventory Icon**: Added fallback texture resolution for starter `mining_tool` in `Phase4JUI._icon_for()` so every tool slot renders a crisp icon.
