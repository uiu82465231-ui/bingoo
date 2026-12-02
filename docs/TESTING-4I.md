# STARLiT — Phase 4I Testing & Benchmark Report (Seeded Frontier)

- **Date**: 2026-12-02
- **Engine**: Godot `4.7.2-stable` (`gl_compatibility`, Jolt Physics)
- **Git Base**: branch `fix/starlit-night-rover-qa` at `4fd0784` (uncommitted local working tree containing Phases 4D–4I)
- **Build File Hashes (SHA256 prefix)**:
  - **4H Baseline Web Build**: `index.pck = 34DEA32C82F5F931`, `index.html = EA2A4798C6A5917E`
  - **4I Final Web Build** (after opening `QuarryPit` east Frontier Gate pass `z = 2.6..7.4`): `index.pck = E30DB3D2B64E22D9`, `index.html = FA20F077E3D9EDF2`
- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (OpenGL 3.3.0 NVIDIA 581.86)
- **Verified Stable Coordinate Range**: `cx, cz ∈ [-64, +64]` (`2,048 m × 2,048 m`, chunk size `16 m × 16 m`, origin `(36.0, -3.0)`).

---

## 1. Phase 4H Closure Items Verified
1. **Web 2C Camp Route A & Route B (Solo with server-ready check)**:
   - Diagnosed earlier timeout: `web_playthrough_2c.mjs` expects `A|B` as `argv[2]` and `url` as `argv[3]`.
   - Re-ran solo on separate ports (`8775`, `8776`): **Route A: 18/18 PASS**, **Route B: 13/13 PASS** (0 console errors).
2. **Cargo Locker Upgrade Clarity**:
   - Renamed user-facing label & toast to **`Explorer Bag Expansion (Bag 3->5 slots · 3 cyan, 2 violet, 1 cell)`** while keeping `craft_cargo_expansion`, `cargo_expansion`, cost, effect, and existing saves 100% compatible.
3. **4H Rover-to-Ridge RTX 3050 Baseline**:
   - `1280×720` VSync ON: `avg 16.67 ms | p99 19.26 ms | worst 23.70 ms | 100.2 MB | 1970 nodes`
   - `1280×720` VSync OFF: `avg 8.53 ms (117.2 FPS) | p99 15.10 ms | worst 21.66 ms | 100.2 MB`
   - `1920×1055` VSync OFF: `avg 8.55 ms (116.9 FPS) | p99 14.67 ms | worst 23.21 ms | 101.2 MB`

---

## 2. Headless & Automated QA Suite Results (11 Suites — 0 Failed)

| Suite | Result | Status |
| --- | --- | --- |
| **Main Headless Suite** (`tests/run_tests.gd`) | **1393 / 1393** | PASS (0 failed) |
| **Phase 4I Seeded Frontier QA** (`tests/qa/test_phase4i_qa.gd`) | **23 / 23** | PASS (0 failed) |
| **Phase 4H Outpost & Ship Upgrades QA** (`tests/qa/test_phase4h_qa.gd`) | **29 / 29** | PASS (0 failed) |
| **Phase 4G Planet Guardians QA** (`tests/qa/test_phase4g_qa.gd`) | **24 / 24** | PASS (0 failed) |
| **Phase 4F Underwater QA** (`tests/qa/test_phase4f_qa.gd`) | **37 / 37** | PASS (0 failed) |
| **Phase 4E Living Ecosystem QA** (`tests/qa/test_phase4e_qa.gd`) | **35 / 35** | PASS (0 failed) |
| **Wetland Ecology QA** (`tests/qa/test_wetland_ecology.gd`) | **6 / 6** | PASS (0 failed) |
| **Phase 4D Asset & Depth QA** (`tests/qa/test_phase4d_qa.gd`) | **44 / 44** | PASS (0 failed) |
| **Visual Overhaul QA** (`tests/qa/test_overhaul_qa.gd`) | **31 / 31** | PASS (0 failed) |
| **Feedback Ridge QA** (`tests/qa/feedback_ridge.gd`) | **11 / 11** | PASS (0 failed) |
| **Traverse Lab QA** (`experiments/phase_3_traverse/test_traverse.gd`) | **21 / 21** | PASS (0 failed) |

### Key Phase 4I QA Verifications (`test_phase4i_qa.gd` — 23/23)
- **Determinism**: Forward & reverse load orders produce identical chunk specs across `+`, `0`, and `-` coords (`(0,0)`, `(1,0)`, `(2,0)`, `(3,0)`, `(-1,2)`, `(2,-1)`); seed `77777` vs `40291` yields distinct chunks while keeping the main amber trail passable; 4-chunk corner `(52, 13)` noise delta = `0.00001`.
- **Cross-Seam Outposts**: `Field Storage` straddling seam `x = 52.0` (`45°`) + `Power Unit` in chunk `(0,0)` powering `Water Condenser` in chunk `(1,0)` for 60s → `3` water; Frontier wetland water blocks building.
- **Traversal & Unload/Reload**: Crossing 3 seams (`x = 36 → 52 → 68 → 84`) keeps active chunks strictly `<= 9` (`9`) and unloads behind (`4` unloads; `0` at Ship); 4-chunk diagonal corner `(52, 0, 13)` has solid floor collider; Bioluminescent Wetlands pool triggers `SWIM`.
- **Delta-Only SaveV3 & Recovery**: Save size inside Frontier = **`5,109 bytes`** (no tree/prop bloat); reload prepares floor BEFORE restoring Explorer & Rover (neither falls or resets to bay); bogus coordinates `(500, 0, 500)` in unvisited chunks still recover safely to Ship / Rover Bay (`run_tests.gd` 1393/1393); death in Frontier creates Beacon recoverable once after chunk unload/return.

---

## 3. Web QA Results

| Web Suite | Build Hash (`index.pck`) | Result | Console Errors | Notes |
| --- | --- | --- | --- | --- |
| `web_playthrough_4i.mjs` (Real UI `W/D` + `B/Z/LMB` + `K` + reload) | `E30DB3D2B64E22D9` (Final) | **6 / 6 PASS** | 0 | Crossed open Frontier Gate (`pos=[39,0,4.08]`), assigned `seed=40291`, placed `outpost_1` (`45°`) at `[41.67,0,1.36]`, restored exact floor/pos/seed/box after browser reload |
| `web_boot.mjs` | `2AABDCD54621D26F` | **4 / 4 PASS** | 0 | Boots cleanly |
| `save_qa_1b.mjs` | `2AABDCD54621D26F` | **4 / 4 PASS** | 0 | Atomic localStorage + navigator.locks |
| `web_playthrough_4e.mjs` | `2AABDCD54621D26F` | **6 / 6 PASS** | 0 | Living Ecosystem |
| `web_playthrough_4f.mjs` | `2AABDCD54621D26F` | **6 / 6 PASS** | 0 | Underwater Exploration |
| `web_playthrough_4g.mjs` | `2AABDCD54621D26F` | **6 / 6 PASS** | 0 | Planet Guardians |
| `web_playthrough_4h.mjs` | `2AABDCD54621D26F` | **7 / 7 PASS** | 0 | Outpost Real UI |
| `web_playthrough_2c.mjs` Route A & B | `34DEA32C82F5F931` | **18/18 & 13/13 PASS** | 0 | Solo runs on separate ports `8775`/`8776` |
| `web_playthrough_2b.mjs` | `34DEA32C82F5F931` | **23 / 23 PASS** | 0 | Cross-planet Star Map & Spore moon |

*(Note: The sole delta between `2AABDCD54621D26F` and final `E30DB3D2B64E22D9` is splitting `QuarryPit/WallEast` in `scenes/world/quarry_pit.tscn` into `WallEastNorth` + `WallEastSouth` to open the 4.8 m Frontier Gate pass.)*

---

## 4. RTX 3050 6GB Multi-Loop Frontier Streaming Benchmarks (`opengl3`)

Driving Ship (`x = -3`) → Ridge → Frontier (`x = 90`) and back twice (`120` frames per leg) to verify frame stability and **zero RAM/node accumulation**:

| Mode | Resolution | Leg | Active Chunks | Avg (ms) | p99 (ms) | Worst (ms) | Avg FPS | RAM (MB) | Nodes |
| --- | --- | --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **VSync ON** | `1280×720` | First Visit (`-3 → 90m`) | 9 | 16.67 | 22.51 | 34.81 | 60.0 | **104.0** | **2043** |
| **VSync ON** | `1280×720` | Return (`90 → -3m`) | 9 | 16.66 | 18.62 | 34.42 | 60.0 | **103.6** | **2005** |
| **VSync ON** | `1280×720` | Revisit Loop 2 (`-3 → 90m`) | 9 | 16.66 | 19.28 | 32.66 | 60.0 | **104.0** | **2043** |
| **VSync ON** | `1280×720` | Return Loop 2 (`90 → -3m`) | 9 | 16.66 | 18.54 | 33.11 | 60.0 | **103.6** | **2005** |
| **VSync OFF** | `1280×720` | First Visit (`-3 → 90m`) | 9 | **8.23** | 20.79 | 30.75 | **121.5** | **104.0** | **2043** |
| **VSync OFF** | `1280×720` | Revisit Loop 2 (`-3 → 90m`) | 9 | **8.26** | 11.72 | 26.80 | **121.1** | **104.0** | **2043** |
| **VSync OFF** | `1920×1055` | First Visit (`-3 → 90m`) | 9 | **8.56** | 14.15 | 28.14 | **116.8** | **105.1** | **2043** |
| **VSync OFF** | `1920×1055` | Revisit Loop 2 (`-3 → 90m`) | 9 | **8.46** | 13.08 | 26.51 | **118.3** | **105.1** | **2043** |

- **Leak Check**: Loop 1 and Loop 2 end at the **exact same node count (`2043` / `2005`) and RAM (`104.0 MB` / `103.6 MB`)** — **0.0 MB RAM leak, 0 node leak**.
- **Comparison vs 4H Baseline**: `720p VSync OFF` avg frame time `8.23 ms` (4I) vs `8.53 ms` (4H baseline); `1080p VSync OFF` `8.56 ms` (4I) vs `8.55 ms` (4H baseline) — **zero average frame-time regression**.
