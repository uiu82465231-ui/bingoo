# STARLiT — Phase 4G Testing & Benchmark Report

- **Date**: 2026-12-02
- **Engine**: Godot `4.7.2-stable` (`gl_compatibility`, Jolt Physics)
- **Branch / Base**: `fix/starlit-night-rover-qa` (base `4fd0784`, uncommitted working tree preserving Phases 4D + 4E + 4F + 4G)
- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (OpenGL 3.3.0 NVIDIA 581.86)
- **Test Saves**: Strictly isolated under `user://test_saves/...` (owner saves untouched)

---

## 1. Headless & Automated QA Suite Results

| Suite | Command | Result | Status |
| --- | --- | --- | --- |
| **Main Headless Suite** | `godot --headless -s res://tests/run_tests.gd` | **1393 / 1393** | PASS (0 failed) |
| **Phase 4G Planet Guardians QA** | `godot --headless -s res://tests/qa/test_phase4g_qa.gd` | **24 / 24** | PASS (0 failed) |
| **Phase 4F Underwater QA** | `godot --headless -s res://tests/qa/test_phase4f_qa.gd` | **37 / 37** | PASS (0 failed) |
| **Phase 4E Living Ecosystem QA** | `godot --headless -s res://tests/qa/test_phase4e_qa.gd` | **35 / 35** | PASS (0 failed) |
| **Wetland Ecology QA** | `godot --headless -s res://tests/qa/test_wetland_ecology.gd` | **6 / 6** | PASS (0 failed) |
| **Phase 4D Asset & Depth QA** | `godot --headless -s res://tests/qa/test_phase4d_qa.gd` | **44 / 44** | PASS (0 failed) |
| **Visual Overhaul QA** | `godot --headless -s res://tests/qa/test_overhaul_qa.gd` | **31 / 31** | PASS (0 failed) |
| **Feedback Ridge QA** | `godot --headless -s res://tests/qa/feedback_ridge.gd` | **11 / 11** | PASS (0 failed) |
| **Traverse Lab QA** | `godot --headless -s res://experiments/phase_3_traverse/test_traverse.gd` | **21 / 21** | PASS (0 failed) |

### Phase 4G QA Coverage (`test_phase4g_qa.gd` — 24/24)
- Guardian JSON definitions (`600 / 900 / 1200` HP), weapon tier damage (`30 / 52 / 85`), weak-point multiplier (`1.75x`).
- Crafting & equipping Weapon Tier 2, Weapon Tier 3, and Armor Tier 1 (`+2 Max HP`).
- Navigation Core activation blocked at `0/3` cores; pre-4G SaveV3 fixture migration.
- **Vespara**: spawns in Brood Sanctuary, BossPanel displays, Phase 1 → Phase 2 (`<=70%`) → Phase 3 (`<=35%`), defeat spawns Brood Core pedestal, single-claim duplicate protection.
- **Kryolith**: spawns when `CrystalHighlands` streams in, Drone scan unlocks weakness in Guardian Codex, damage & defeat, Crystal Core claimed.
- **Neravoss**: spawns in `CrystalAbyss` underwater, Crystal Abyss Oxygen Vent refills O2 during battle, defeat & `3/3` Guardian Cores collected.
- **Star Map & SaveV3**: Ship Navigation Core activates & unlocks `cinder_spire` (`Cinder Spire`), Star Map displays `3/3` Guardian Codex & unlock status, SaveV3 + reload preserves `3/3` cores, `nav_core_activated`, and defeated bosses never respawn.

---

## 2. Web Export & Web QA Suite Results

Exported via `godot --headless --export-release "Web" build/web/index.html` (`exit 0`, with `build/.gdignore` intact), verified over local HTTP (`127.0.0.1:8769`, stopped after tests):

| Web Suite | Result | Console Errors |
| --- | --- | --- |
| `tests/web/web_boot.mjs` | **4 / 4 PASS** | 0 |
| `tests/web/save_qa_1b.mjs` | **4 / 4 PASS** | 0 |
| `tests/web/web_playthrough_4e.mjs` | **6 / 6 PASS** | 0 |
| `tests/web/web_playthrough_4f.mjs` | **6 / 6 PASS** | 0 |
| `tests/web/web_playthrough_4g.mjs` | **6 / 6 PASS** | 0 |

---

## 3. RTX 3050 6GB GPU Benchmarks (`opengl3` Compatibility)

Measured over 90 frames per combat scenario across all 3 Guardian arenas (including Phase 3 combat VFX and underwater Crystal Abyss):

### VSync ON (144 Hz Display Lock)
| Resolution | Scenario | Avg FPS | 1% Low FPS | Avg Frame (ms) | Peak Frame (ms) | Memory (MB) | Nodes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `1280×720` | Vespara Idle | **144.0** | 115.5 | 6.94 | 8.66 | 100.0 | 2019 |
| `1280×720` | Vespara Combat Phase 3 | **143.9** | 124.4 | 6.95 | 8.04 | 100.3 | 2024 |
| `1280×720` | Kryolith Combat Phase 3 | **143.8** | 120.5 | 6.95 | 8.30 | 105.3 | 2144 |
| `1280×720` | Neravoss Underwater Phase 3 | **144.1** | 86.8 | 6.94 | 11.52 | 105.5 | 1943 |
| `1920×1080` | Vespara Idle | **143.7** | 113.1 | 6.96 | 8.84 | 100.8 | 2019 |
| `1920×1080` | Vespara Combat Phase 3 | **144.0** | 120.9 | 6.94 | 8.27 | 101.1 | 2024 |
| `1920×1080` | Kryolith Combat Phase 3 | **143.8** | 113.4 | 6.95 | 8.82 | 106.3 | 2144 |
| `1920×1080` | Neravoss Underwater Phase 3 | **144.0** | 98.5 | 6.94 | 10.15 | 106.5 | 1943 |

### VSync OFF (Uncapped GPU Throughput)
| Resolution | Scenario | Avg FPS | 1% Low FPS | Avg Frame (ms) | Peak Frame (ms) | Memory (MB) | Nodes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `1280×720` | Vespara Idle | **299.8** | 137.3 | 3.34 | 7.29 | 100.0 | 2021 |
| `1280×720` | Vespara Combat Phase 3 | **328.3** | 226.4 | 3.05 | 4.42 | 100.2 | 2022 |
| `1280×720` | Kryolith Combat Phase 3 | **342.9** | 176.1 | 2.92 | 5.68 | 102.8 | 2163 |
| `1280×720` | Neravoss Underwater Phase 3 | **307.2** | 159.9 | 3.26 | 6.25 | 102.9 | 1946 |
| `1920×1080` | Vespara Idle | **250.7** | 113.0 | 3.99 | 8.85 | 100.9 | 2021 |
| `1920×1080` | Vespara Combat Phase 3 | **276.9** | 179.7 | 3.61 | 5.57 | 101.1 | 2022 |
| `1920×1080` | Kryolith Combat Phase 3 | **293.3** | 162.4 | 3.41 | 6.16 | 103.7 | 2162 |
| `1920×1080` | Neravoss Underwater Phase 3 | **282.1** | 145.8 | 3.55 | 6.86 | 103.7 | 1941 |

---

## 4. Visual & HUD Verification Checks

- Inspected 11 live screenshots across `1280×720`, `1920×1080`, and `960×540`.
- Fixed Toast vs `BossPanel` vertical overlap (`_toast.offset_top` dynamically shifts to `128` whenever `BossPanel` is visible).
- Verified `BossPanel` + `DivePanel` + `MinimapPanel` coexist cleanly with zero overlap at `1280×720`, `1920×1080`, and `960×540`.
- Verified Star Map Guardian Codex (`3/3 Cores`) and `★ Ship Navigation Core ACTIVE · Next Sector Unlocked: Cinder Spire`.
