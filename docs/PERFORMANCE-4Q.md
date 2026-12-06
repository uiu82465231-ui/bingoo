# STARLiT Phase 4Q — Real-GPU Performance & Stability Report

## Test Hardware & Environment
- **GPU**: NVIDIA GeForce RTX 3050 6GB Laptop GPU (`OpenGL API 3.3.0 NVIDIA 581.86`)
- **Engine / Renderer**: Godot 4.7.2-stable, `gl_compatibility`, Jolt Physics
- **Benchmark Script**: [`tools/qa/benchmark_4q.gd`](../tools/qa/benchmark_4q.gd)

## Real-GPU Benchmark Matrix (RTX 3050)

| Scenario | Resolution / VSync | Avg FPS | 1% Low | Mean ms | p95 ms | p99 ms | Max Spike | Draw Calls | VRAM (MB) | RAM (MB) | Nodes | Orphans |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **S1**: Ship Hub + Opening | 1280×720 VSync OFF | **252.0** | 144.1 | 3.97 | 5.79 | 6.94 | 6.94 | 556 | 140.2 | 152.0 | 2,729 | **0** |
| **S1**: Ship Hub + Opening | 1920×1080 VSync OFF | **254.5** | 165.3 | 3.93 | 5.76 | 6.05 | 6.05 | 556 | 174.2 | 153.8 | 2,729 | **0** |
| **S2**: Wetlands + Rain Weather | 1280×720 VSync OFF | **167.3** | 86.6 | 5.98 | 11.15 | 11.54 | 11.54 | 187 | 140.5 | 153.3 | 2,865 | **0** |
| **S3**: Combined Stress (228 Multi-Level Structs + Full 11-Room/10-Comp Ship + Active Raid + Rain) | 1280×720 VSync ON | **59.3** | 22.2 | 16.85 | 18.93 | 45.08 | 45.08 | 1,666 | 141.6 | 164.4 | 4,738 | **0** |
| **S3**: Combined Stress | 1280×720 VSync OFF | **89.4** | 65.8 | 11.19 | 14.19 | 15.20 | 15.20 | 1,666 | 141.6 | 164.4 | 4,737 | **0** |
| **S3**: Combined Stress | 1920×1080 VSync ON | **60.0** | 52.0 | 16.66 | 18.58 | 19.23 | 19.23 | 1,664 | 175.7 | 166.3 | 4,738 | **0** |
| **S3**: Combined Stress | 1920×1080 VSync OFF | **82.0** | 48.5 | 12.20 | 16.49 | 20.61 | 20.61 | 1,664 | 175.7 | 166.3 | 4,737 | **0** |

## Target Check
- **1080p Target (>= 60 FPS on RTX 3050)**: **PASSED** (`254.5 FPS` Ship Hub, `82.0 FPS` VSync OFF / locked `60.0 FPS` VSync ON under extreme Combined Stress with 228 multi-level structures + full Modular Ship + active Raid + Rain).
- **100-Load Memory Soak (`test_phase4q_qa.gd`)**: `0` old `GameState1B` alive at 10/50/100 loads, `nodes 2795->2795`, `orphans 0`, `static_mb 205.4->205.5 MB`.
