# STARLiT — Phase 4S Performance & Real-GPU Benchmark Report (`PERFORMANCE-4S.md`)

## 1. Hardware & Test Environment
- **Engine**: Godot `4.7.2-stable` (`gl_compatibility` renderer, Jolt Physics)
- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (`OpenGL API 3.3.0 NVIDIA 581.86`)
- **Benchmark Harness**: `tools/qa/benchmark_4s.gd` (`90` sampled frames per scenario, VSync OFF)
- **Memory & Stability Soak**: `tests/qa/test_phase4s_qa.gd` (**100 consecutive SaveV3 reloads** with 7 weapons, loadouts, quickbar, companion cargo, placed utilities & active Energy Capsule)

## 2. Real-GPU Benchmark Results (RTX 3050 — Before/After Phase 4R vs 4S)
| Scenario | Resolution | Avg FPS | 1% Low FPS | Mean (ms) | p95 (ms) | p99 (ms) | Draw Calls | VRAM (MB) | Static RAM (MB) | Nodes | Orphans |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **S1: Ship Hub + Capsule + Quickbar** | 1280×720 | **211.7** | 127.4 | 4.72 | 7.01 | 7.85 | 590 | 140.6 | 154.3 | 2,751 | **0** |
| **S1: Ship Hub + Capsule + Quickbar** | 1920×1080 | **220.2** | 147.3 | 4.54 | 6.57 | 6.79 | 590 | 174.6 | 156.1 | 2,751 | **0** |
| **S2: Forest + Multi-Weapon Combat FX** | 1280×720 | **225.8** | 157.1 | 4.43 | 6.17 | 6.37 | 520 | 141.8 | 155.7 | 2,913 | **0** |
| **S3: Vespara Boss Combat (4S Gear)** | 1280×720 | **248.4** | 137.8 | 4.03 | 5.78 | 7.26 | 392 | 142.3 | 156.4 | 2,913 | **0** |
| **S4: Kryolith Boss Combat (4S Gear)** | 1280×720 | **226.6** | 128.1 | 4.41 | 6.89 | 7.80 | 311 | 147.6 | 160.8 | 3,278 | **0** |
| **S5: Neravoss Underwater Boss (4S)** | 1280×720 | **242.1** | 146.6 | 4.13 | 6.58 | 6.82 | 216 | 149.8 | 161.4 | 3,164 | **0** |
| **S6: Batch Craft & Large Storage UI** | 1280×720 | **236.1** | 118.4 | 4.24 | 6.76 | 8.45 | 243 | 150.4 | 163.2 | 3,212 | **0** |
| **S7: 240-Bldg Factory+Raid+Rain+Cap** | 1280×720 | **133.3** | 40.5 | 7.50 | 10.66 | 24.68 | 942 | 146.5 | 166.3 | 3,826 | **0** |
| **S7: 240-Bldg Factory+Raid+Rain+Cap** | 1920×1080 | **122.5** | **64.1** | 8.16 | 12.22 | 15.61 | 943 | 180.2 | 168.2 | 3,826 | **0** |

## 3. Highlights & Optimizations
- **1080p Combined Stress 1% Low Exceeded 60 FPS**: `64.1 FPS` (`p99 = 15.61 ms`, `avg = 122.5 FPS`) vs Phase 4R's `47.0 FPS` (`p99 = 21.28 ms`).
- **Event-Driven Quickbar**: `_qb_rev != host.state.s4s.rev` ensures the 6-slot Quickbar performs **zero per-frame UI allocations** during normal gameplay.
- **Zero Orphan Nodes (`0`)** across all 9 benchmark runs and **zero RefCounted leaks** across 100 consecutive SaveV3 reloads.
