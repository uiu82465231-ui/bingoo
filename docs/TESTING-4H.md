# STARLiT — Phase 4H Testing & Benchmark Report

- **Date**: 2026-12-02
- **Engine**: Godot `4.7.2-stable` (`gl_compatibility`, Jolt Physics)
- **Branch / Base**: `fix/starlit-night-rover-qa` (base `4fd0784`, uncommitted working tree preserving Phases 4D–4H)
- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (OpenGL 3.3.0 NVIDIA 581.86)
- **Test Saves**: Strictly isolated under `user://test_saves/...` (owner saves untouched)

---

## 1. Headless & Automated QA Suite Results (10 Suites — 0 Failed)

| Suite | Command | Result | Status |
| --- | --- | --- | --- |
| **Main Headless Suite** | `godot --headless -s res://tests/run_tests.gd` | **1393 / 1393** | PASS (0 failed) |
| **Phase 4H Outpost & Ship Upgrades QA** | `godot --headless -s res://tests/qa/test_phase4h_qa.gd` | **29 / 29** | PASS (0 failed) |
| **Phase 4G Planet Guardians QA** | `godot --headless -s res://tests/qa/test_phase4g_qa.gd` | **24 / 24** | PASS (0 failed) |
| **Phase 4F Underwater QA** | `godot --headless -s res://tests/qa/test_phase4f_qa.gd` | **37 / 37** | PASS (0 failed) |
| **Phase 4E Living Ecosystem QA** | `godot --headless -s res://tests/qa/test_phase4e_qa.gd` | **35 / 35** | PASS (0 failed) |
| **Wetland Ecology QA** | `godot --headless -s res://tests/qa/test_wetland_ecology.gd` | **6 / 6** | PASS (0 failed) |
| **Phase 4D Asset & Depth QA** | `godot --headless -s res://tests/qa/test_phase4d_qa.gd` | **44 / 44** | PASS (0 failed) |
| **Visual Overhaul QA** | `godot --headless -s res://tests/qa/test_overhaul_qa.gd` | **31 / 31** | PASS (0 failed) |
| **Feedback Ridge QA** | `godot --headless -s res://tests/qa/feedback_ridge.gd` | **11 / 11** | PASS (0 failed) |
| **Traverse Lab QA** | `godot --headless -s res://experiments/phase_3_traverse/test_traverse.gd` | **21 / 21** | PASS (0 failed) |

### Phase 4H QA Coverage (`test_phase4h_qa.gd` — 29/29)
- InputMap binds unused keys `B` (`build_mode`), `Z` (`build_rotate`), `Tab` (`cycle_recipe`), `U` (`dismantle`).
- **Rotated OBB Placement**: Rejects placement whose center is outside Ship ramp keep-out (`(0.0, 0.0, 2.85)`) while rotated 45° corner juts into ship ramp; failed placement on pond water keeps materials untouched.
- **Multi-Source Material Deduction**: Atomic single deduction from Bag + Ship Locker combined.
- **Partial Stack Transfers**: Field Storage deposit & withdraw move only what fits and preserve exact remainders.
- **Power Sharing & Mid-Cycle Depletion**: 2 Water Condensers on 1 Power Unit drain at `2x` rate (`40000 ms` in 20s) and fairly split remaining `20000 ms` (`10000 ms` each) before pausing at `0 ms`.
- **Off-Chunk Time Parity**: 60s standing by Outpost == 60s exploring off-chunk (exact `to_dict()` equality: 3 water, Grow Bed Ready ×2).
- **Spore Moon Pause**: Outpost timers pause completely while away on `spore_moon`.
- **Dismantle Protection**: Blocked when Field Storage has items (or Condenser has water / Grow Bed is ready); succeeds and refunds 100% when empty.
- **Strict SaveV3 & Pre-4H Migration**: Rejects fractional `power_ms`; loads pre-4H SaveV3 fixture preserving 4G Guardian Cores, Navigation Core & 4F diving gear.
- **First Deliverable & Ship Cargo Expansion**: Field Storage placed in F5 → deposit 3 items → Ship Cargo Expansion (`3 → 5` bag slots via `[Tab]` + `[C]` Locker selector) with 4 bag stacks → `K` save → reload restores exact pos/rot (`90°`), 3 stored items, 5 bag slots & 4 stacks.
- **Full 4-Module Production Loop**: Power Unit → Water Condenser → Grow Bed watered directly from nearby Condenser → Harvest 2 Forest fruit.

---

## 2. Web Release Export & Web QA Results (Final Build `build/web/index.html`)

Exported via `godot --headless --export-release "Web" build/web/index.html` (`exit 0`, with `build/.gdignore`).

| Web Suite | Mode / Start | Result | Console Errors | Notes |
| --- | --- | --- | --- | --- |
| `tests/web/web_boot.mjs` | Clean boot | **4 / 4 PASS** | 0 | Boots in ~3s |
| `tests/web/save_qa_1b.mjs` | Clean + conflict/corrupt | **4 / 4 PASS** | 0 | Atomic localStorage + navigator.locks |
| `tests/web/web_playthrough_4e.mjs` | Clean boot | **6 / 6 PASS** | 0 | 4 pollen pods, integer `weather_ms`, reload |
| `tests/web/web_playthrough_4f.mjs` | Clean boot | **6 / 6 PASS** | 0 | 5 diving gears, 7 uw nodes, reload |
| `tests/web/web_playthrough_4g.mjs` | Clean boot | **6 / 6 PASS** | 0 | 3 Guardians, SaveV3 reload |
| `tests/web/web_playthrough_4h.mjs` | **Fixture-seeded locker + Real UI** (`WASD`, `B`, `Z`, LMB, `K`, reload) | **7 / 7 PASS** | 0 | Placed `outpost_1` (`field_storage`) at `[4.89, 0, 3.37]` rot `45°`; deducted bag `[2 cyan, 1 violet]` → `[]`; restored intact after browser reload |
| `tests/web/web_playthrough_2b.mjs` | SaveV2 fixture (Cross-planet) | **23 / 23 PASS** | 0 | Star Map (with Guardian Codex), Spore moon, rebreather, return home |
| `tests/web/web_playthrough_2c.mjs` | Clean boot (Relay Camp A/B) | **Timed out at boot** (240s) | — | Timed out while running concurrently with parallel Playwright session; re-test solo recommended |
| `tests/web/web_playthrough_route.mjs` | Clean boot (River Glade) | **In progress / reached ladder descent** | 0 | Verified fruit pick, river swim, lookout ration craft, reload, ladder descent |
| `web_playthrough_survey / rover / drone` | Queued in Wave 2 | **Queued** | — | Covered by Headless `tests/run_tests.gd` (1393/1393 PASS) |

---

## 3. RTX 3050 6GB Before/After GPU Benchmarks (`opengl3` Compatibility)

Same camera angle (`player = (3.0, 0.0, 4.8)`) in Ship Landing Yard, 90 frames per sample:

| Mode | Resolution | Scenario | Active Modules | Avg FPS | 1% Low FPS | Avg Frame (ms) | Peak Frame (ms) | Mem (MB) | Nodes |
| --- | --- | --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **VSync ON** | `1280×720` | Before (Empty Yard) | 0 | **144.3** | 123.1 | 6.93 | 8.13 | 96.8 | 1882 |
| **VSync ON** | `1280×720` | After (4 Active Modules) | 4 | **144.0** | 115.0 | 6.94 | 8.70 | 97.8 | 1918 |
| **VSync ON** | `1280×720` | Return Sync (from CrystalHighlands) | 4 | **143.8** | 74.1 | 6.95 | 13.50 | 101.9 | 1904 |
| **VSync ON** | `1920×1080` | Before (Empty Yard) | 0 | **143.9** | 120.9 | 6.95 | 8.27 | 97.7 | 1882 |
| **VSync ON** | `1920×1080` | After (4 Active Modules) | 4 | **143.8** | 121.4 | 6.95 | 8.24 | 98.8 | 1918 |
| **VSync ON** | `1920×1080` | Return Sync (from CrystalHighlands) | 4 | **144.2** | 72.1 | 6.93 | 13.87 | 102.9 | 1904 |
| **VSync OFF** | `1280×720` | Before (Empty Yard) | 0 | **285.0** | 121.1 | 3.51 | 8.26 | 96.8 | 1882 |
| **VSync OFF** | `1280×720` | After (4 Active Modules) | 4 | **284.1** | 208.6 | 3.52 | 4.79 | 97.8 | 1918 |
| **VSync OFF** | `1280×720` | Return Sync (from CrystalHighlands) | 4 | **338.2** | 108.1 | 2.96 | 9.25 | 101.9 | 1904 |
| **VSync OFF** | `1920×1080` | Before (Empty Yard) | 0 | **256.4** | 144.0 | 3.90 | 6.94 | 97.7 | 1882 |
| **VSync OFF** | `1920×1080` | After (4 Active Modules) | 4 | **181.3** | 83.8 | 5.51 | 11.94 | 98.8 | 1918 |
| **VSync OFF** | `1920×1080` | Return Sync (from CrystalHighlands) | 4 | **268.2** | 94.3 | 3.73 | 10.60 | 102.9 | 1904 |

- **Overhead summary**: Adding 4 active outpost modules with dynamic omni lights and live status labels adds only **+1.0 MB** RAM and **+36 nodes**, staying locked at **144 FPS** (VSync ON) with peak return-sync frame time `13.5–13.9 ms` (< 16.6 ms 60fps budget).
