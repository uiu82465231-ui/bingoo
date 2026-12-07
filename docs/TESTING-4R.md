# STARLiT — Phase 4R Verification & QA Report (`TESTING-4R.md`)

## 1. Automated Test Matrix
| Suite | Command | Result | Coverage |
| --- | --- | --- | --- |
| **Full Regression Suite (51 Suites)** | `godot --headless --path . -s res://tests/run_tests.gd` | **2,960 / 2,960 PASS (0 FAIL)** | All Phases 1A–4R unit + integration suites including `test_phase4r_guardians` (77/77), `test_save_compat_4o` (27/27), `test_spaceship_4p` (56/56), `test_phase4q_systems` |
| **Phase 4R Unit Suite** | `STARLIT_TEST_ONLY=test_phase4r_guardians godot --headless --path . -s res://tests/run_tests.gd` | **77 / 77 PASS (0 FAIL)** | 12 Guardian Materials, 19 semi-pixel icons, 6 Swappable Suit Modules (exact 1:1 conservation), 15 real-effect Guardian recipes, First-Clear vs Rematch + bag-full locker overflow + 0 duplicate Cores, Ship Guardian Energy Capsule (`+120 kW`, cancel 100% refund, mid-build save/reload), 4 Raid Frequency Modes, Exploration Clues, Legacy Save auto-attunement, Strict SaveV3 validation, WeakRef 0-cycle GC check |
| **Phase 4R Integrated 3D QA & 100-Load Soak** | `godot --headless --path . -s res://tests/qa/test_phase4r_qa.gd` | **22 / 22 PASS (0 FAIL)** | Live 3D Vespara combat -> pedestal claim -> Resonance Altar spawn -> Rematch Vespara -> Venom Pulse Rifle (`46.0` hit + ticking Venom DoT) -> Altar Rematch claim (0 duplicate Cores), 3D Tri-Chamber `GuardianEnergyCapsule3D` (`+120 kW`), Guardian Arsenal & Settings UI across 4 resolutions (`800×600..1920×1080`), Legacy SaveV1/V2/V3 fixtures, **100 consecutive SaveV3 reloads** (orphan delta `<= 4`, RAM delta `< 16 MB`) |
| **Phase 4O Save Compat Regression** | `STARLIT_TEST_ONLY=test_save_compat_4o godot --headless --path . -s res://tests/run_tests.gd` | **27 / 27 PASS (0 FAIL)** | SaveV1/V2/V3 backward compatibility + strict rejection |
| **Phase 4P Spaceship Regression** | `STARLIT_TEST_ONLY=test_spaceship_4p godot --headless --path . -s res://tests/run_tests.gd` | **56 / 56 PASS (0 FAIL)** | Modular spaceship + `+120 kW` capsule compatibility + 0 leaks |
| **WebGL Real-Input Playthrough 4R** | `node tests/web/web_playthrough_4r.mjs` | **11 / 11 PASS (0 FAIL)** | Boot + `window.__starlit.guardians_4r`, `[Esc]` -> `Menu_guardians` -> `< Back` -> `Menu_settings` -> `Menu_set_raid_mode` (`standard -> high`), `[Esc]` close -> state-synchronized WASD movement -> `[K]` Save -> full browser reload persistence, **0 console/page errors** |
| **RTX 3050 Real-GPU Benchmarks** | `godot --path . -s res://tools/qa/benchmark_4r.gd` | **9 / 9 PASS (0 orphans)** | 720p & 1080p Ship Hub + Capsule (`217.1` / `190.9 FPS`), Forest+Rain (`284.1 FPS`), Vespara/Kryolith/Neravoss/Rematch (`216.8–316.8 FPS`), 240-Bldg Stress (`90.4` / `87.5 FPS`) |
| **RTX 3050 HD-2D Visual Verification** | `godot --path . -s res://tools/qa/capture_4r_shots.gd` | **20 / 20 PNGs (0 errors)** | Saved under `docs/screenshots/4r/01..20*.png`; visually audited Vespara telegraph ring, 3D Ship Energy Capsule, Guardian Arsenal UI, and Inventory semi-pixel material icons |

## 2. CI/CD Pipeline Integration
- Wired `tests/qa/test_phase4r_qa.gd` into `build-and-headless` in `.github/workflows/deploy-playtest.yml`.
- Added parallel Web QA matrix group `core-gameplay-4r` running `tests/web/web_playthrough_4r.mjs` on port `8796` (state-synchronized for slow SwiftShader CI runners).
