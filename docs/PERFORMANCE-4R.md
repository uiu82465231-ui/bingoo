# STARLiT — Phase 4R Performance & Real-GPU Benchmark Report (`PERFORMANCE-4R.md`)

## 1. Hardware & Test Environment
- **Engine**: Godot `4.7.2-stable` (`gl_compatibility` renderer, Jolt Physics)
- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (`OpenGL API 3.3.0 NVIDIA 581.86`)
- **Benchmark Harness**: `tools/qa/benchmark_4r.gd` (`90` sampled frames per scenario, VSync OFF)
- **Memory & Stability Soak**: `tests/qa/test_phase4r_qa.gd` (**100 consecutive SaveV3 reloads** with active Energy Capsule, Rematch state, and Suit Modules)

## 2. Real-GPU Benchmark Results (RTX 3050)
| Scenario | Resolution | Avg FPS | 1% Low FPS | Mean (ms) | p95 (ms) | p99 (ms) | Draw Calls | VRAM (MB) | Static RAM (MB) | Nodes | Orphans |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **S1: Ship Hub + Active Tri-Chamber Capsule** | 1280×720 | **217.1** | 107.6 | 4.61 | 6.43 | 9.29 | 596 | 140.5 | 153.2 | 2,741 | **0** |
| **S1: Ship Hub + Active Tri-Chamber Capsule** | 1920×1080 | **190.9** | 113.5 | 5.24 | 7.80 | 8.81 | 597 | 174.5 | 155.1 | 2,741 | **0** |
| **S2: Dense Forest & Wetlands + Rain** | 1280×720 | **284.1** | 172.4 | 3.52 | 5.15 | 5.80 | 216 | 140.7 | 154.5 | 2,878 | **0** |
| **S3: Vespara Combat + Telegraph Ring** | 1280×720 | **238.8** | 62.1 | 4.19 | 5.88 | 16.10 | 380 | 141.6 | 155.9 | 2,909 | **0** |
| **S4: Kryolith Crystal Boss Combat** | 1280×720 | **216.8** | 126.5 | 4.61 | 6.85 | 7.91 | 297 | 146.8 | 159.7 | 3,269 | **0** |
| **S5: Neravoss Underwater Abyss Boss** | 1280×720 | **246.8** | 148.3 | 4.05 | 6.37 | 6.74 | 203 | 149.1 | 160.4 | 3,159 | **0** |
| **S6: Vespara Rematch Arena Combat** | 1280×720 | **316.8** | 170.6 | 3.16 | 4.97 | 5.86 | 322 | 145.0 | 158.9 | 2,921 | **0** |
| **S7: 240-Bldg Factory + Raid + Rain + Capsule** | 1280×720 | **90.4** | 53.0 | 11.07 | 15.25 | 18.86 | 1,659 | 145.6 | 168.7 | 4,714 | **0** |
| **S7: 240-Bldg Factory + Raid + Rain + Capsule** | 1920×1080 | **87.5** | 47.0 | 11.43 | 14.63 | 21.28 | 1,659 | 179.6 | 170.6 | 4,714 | **0** |

## 3. Key Findings & Memory Stability
- **Zero Orphan Nodes** (`0`) across every single benchmark scenario including heavy 240-building vertical factory + active raid + rain + active 3D Tri-Chamber Guardian Energy Capsule.
- **Zero `RefCounted` Cycles**: `GuardianProgression4R` and `SpaceshipState` communicate exclusively via `WeakRef`; verified `0` leaks across 20 lifecycle GC checks (`test_phase4r_guardians.gd`) and **100 consecutive SaveV3 reloads** (`test_phase4r_qa.gd`, static RAM delta `< 16 MB`, orphan delta `<= 4`).
- **Comfortably Above 60 FPS**: All core exploration, boss combat, telegraph ring, and rematch scenarios average **216–316 FPS** at 720p and **190 FPS** at 1080p; extreme 240-building combined stress holds **90.4 FPS** (720p) / **87.5 FPS** (1080p).
