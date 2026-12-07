# STARLiT — Phase 4S Verification & QA Report (`TESTING-4S.md`)

## 1. Automated Test Matrix
| Suite | Command | Result | Coverage |
| --- | --- | --- | --- |
| **Phase 4S Unit Suite** | `STARLIT_TEST_ONLY=test_phase4s_sandbox godot --headless --path . -s res://tests/run_tests.gd` | **54 / 54 PASS (0 FAIL)** | S0 `+500 kJ` Energy Capsule reserve charge/discharge, S1 7 Weapon Families (falloff, chain decay, weak-point, underwater, 0-energy melee, comparison), S2 3 Loadouts + exact 1:1 module conservation + busy guard, S4 6 Species Abilities + Persistent Companion Cargo, S5 5 Base Utilities + 5 Themes + Trophy Display + 100% dismantle refund, S6 4 Supplies, S7 6-Slot Quickbar + Protected Bulk Deposit, S8 Batch Craft (`1/5/10/Max`) + Nearby Storage (`18m`/layer/reserved exclusion) + Recipe Pinning, S9 4 Expedition Profiles, SaveV3 strict validation, 0 RefCounted leaks |
| **Phase 4S Integrated 3D QA & 100-Load Soak** | `godot --headless --path . -s res://tests/qa/test_phase4s_qa.gd` | **13 / 13 PASS (0 FAIL)** | Live 3D combat + Resonance Altar Rematch across **all 3 Planet Guardians** (`Vespara`, `Kryolith`, `Neravoss` underwater, 0 dup Cores), Nomad Route A Energy Capsule (0 factory/farm), all 7 weapons live firing via `PlayerController.fire_at()`, Route C Companion Utility + Cargo, Route D Utility + Nearby Batch Craft, all 5 UI tabs + Quickbar across 4 resolutions (`800×600..1920×1080`), **100 consecutive SaveV3 reloads** (orphan delta `<= 4`, RAM delta `< 16 MB`) |
| **Phase 4R & 4P Regression** | `test_phase4r_guardians` + `test_spaceship_4p` | **77/77 + 56/56 PASS** | Full compatibility with Phase 4R Guardians/Capsule & Phase 4P Modular Spaceship |
| **WebGL Real-Input Playthrough 4S** | `node tests/web/web_playthrough_4s.mjs` | **12 / 12 PASS (0 FAIL)** | Boot + `window.__starlit.sandbox_4s`, live Quickbar click, `[Esc]` -> `Menu_sandbox_4s` across all 5 tabs, Loadout save, Companion ability, Base Theme switch, Recipe Pin, WASD movement, `[K]` Save -> full browser reload persistence, **0 console/page errors** |
| **RTX 3050 Real-GPU Benchmarks** | `godot --path . -s res://tools/qa/benchmark_4s.gd` | **9 / 9 PASS (0 orphans)** | 1080p Ship Hub `220.2 FPS`, 3 Guardians `226–248 FPS`, Batch Craft UI `236.1 FPS`, 1080p 240-Bldg Stress `122.5 FPS` (`1% low 64.1 FPS`) |
| **RTX 3050 HD-2D Visual Verification** | `godot --path . -s res://tools/qa/capture_4s_shots.gd` | **24 / 24 PNGs (0 errors)** | Saved under `docs/screenshots/4s/01..24*.png`; visually audited Weapon Comparison UI, Quickbar HUD strip, Batch Crafting & Expedition Prep UI, and Ship Energy Capsule |

## 2. CI/CD Pipeline Integration
- Wired `tests/qa/test_phase4s_qa.gd` into `build-and-headless` in `.github/workflows/deploy-playtest.yml`.
- Added `web_playthrough_4s.mjs:8797` to the parallel `core-gameplay-4r` Web QA job (state-synchronized for SwiftShader CI).
