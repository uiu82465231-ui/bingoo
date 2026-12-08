# STARLiT — Performance (Phase 4U)

**Hardware status:** the agent container has no GPU. Every number below is **headless (CPU frame cost only) — NOT a
GPU benchmark**. The RTX 3050 Laptop 6 GB target is **PENDING HARDWARE** (Neon, owner's machine):

```
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 high     # 1080p window, real GPU
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 medium
godot --path . -s res://tools/qa/benchmark_4u.gd -- 10 low
```

Targets on the real GPU: gameplay 1080p ≥ 60 FPS average, Guardian combat ≥ 60 FPS; record GPU, renderer,
resolution, VSync, seed, SHA, active objects (the script prints them).

## Headless run (code `7697efe`, preset High, 1280×720, seed 40291, 10 rounds)

Headless average FPS is capped by the main loop (~145); p95 / p99 / max and 1 % lows show the real CPU spikes.
Draw calls / VRAM are 0 headless (no renderer).

| Scenario | frames | avg FPS | mean ms | p95 ms | p99 ms | max ms | 1% low FPS | physics ms | process ms | nodes | static MB | note |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 01 Ship Hub + Energy Capsule | 726 | 145.1 | 6.89 | 9.81 | 10.28 | 12.12 | 91.0 | 3.91 | 2.61 | 2915 | 206.6 | capsule locked |
| 02 Dense Giant Root Forest | 726 | 145.0 | 6.90 | 11.12 | 12.10 | 17.36 | 71.7 | 10.74 | 3.08 | 3554 | 215.4 | |
| 03 Wetlands + rain | 726 | 145.0 | 6.89 | 10.73 | 11.63 | 13.20 | 82.0 | 5.40 | 2.09 | 3498 | 215.2 | |
| 04 Crystal Highlands | 726 | 145.0 | 6.90 | 10.72 | 11.09 | 20.11 | 74.2 | 7.11 | 2.25 | 3545 | 217.2 | |
| 05 Frontier streaming | 725 | 144.9 | 6.90 | 11.06 | 12.07 | 22.29 | 71.7 | 11.41 | 5.05 | 3375 | 214.4 | 9 chunks, 3 features |
| 06 Underground L-5 | 726 | 145.0 | 6.90 | 9.84 | 10.35 | 10.89 | 94.1 | 3.63 | 3.91 | 3650 | 216.3 | |
| 07 Underwater abyss | 721 | 144.1 | 6.94 | 11.26 | 11.99 | 27.66 | 62.5 | 12.69 | 4.75 | 3414 | 220.0 | depth 31.6 m |
| 08 Wildlife + companions | 726 | 145.1 | 6.89 | 11.25 | 12.54 | 16.67 | 69.4 | 8.55 | 3.72 | 3461 | 217.2 | 10 wildlife (cap) |
| 09 Vespara combat | 726 | 145.0 | 6.89 | 9.36 | 9.92 | 13.89 | 93.9 | 4.38 | 2.01 | 2993 | 216.3 | boss spawned |
| 10 Kryolith combat | 726 | 145.1 | 6.89 | 11.24 | 12.14 | 15.64 | 77.3 | 7.45 | 2.00 | 3434 | 220.7 | boss spawned |
| 11 Neravoss combat | 726 | 145.1 | 6.89 | 9.75 | 10.66 | 11.73 | 89.4 | 4.66 | 6.25 | 2926 | 216.1 | **PARTIAL: boss not spawned in this staging** (arena reached, encounter not triggered) |
| 12 Modular spaceship | 726 | 145.1 | 6.89 | 10.19 | 10.69 | 18.46 | 75.7 | 4.88 | 1.89 | 2942 | 216.2 | 2 rooms on a fresh save |
| 13 Factory 240 buildings | 858 | 142.9 | 7.00 | 16.62 | 20.50 | 23.48 | 44.6 | 13.53 | 70.50* | 5732 | 253.9 | 242 buildings; *one-time build of the lines inside the window |
| 14 Factory + raid + rain + capsule | 866 | 144.2 | 6.94 | 16.43 | 19.68 | 22.68 | 47.9 | 15.17 | 2.49 | 5467 | 252.8 | raid WARNING |
| 15 Settlement with NPCs | 718 | 143.3 | 6.98 | 17.16 | 20.28 | 23.96 | 45.6 | 16.15 | 4.11 | 5813 | 254.5 | Verdari Grove (factory still built) |

Transit + beacon rounds (10 after warm-up; surface → Frontier → Mistfall Grotto → back, plus a beacon round trip
each round): **PASS** — beacon round trips 11 / 11, nodes 5565 → 5565 (+0), orphans 0 → 0, objects 11615 → 11615
(+0), static RAM 254.5 → 254.5 MB (+0.0). Memory loop (`memory_loop_4o.gd`, 10): +0 nodes / orphans / objects.
100-load soak in `test_phase4u_qa`: orphans +0, static RAM +2.6 MB, beacon state intact.

## Costs added by 4U and how they are bounded

| Feature | Cost | Bound |
|---|---|---|
| Beacon visuals | 1 light + 8 primitives per placed beacon | rebuilt only on change (0.5 s sync), current layer only |
| Grotto | 1 shader quad, 1 CPU particle emitter (42 / 18 on Low), ~20 primitives | only while L-1 is resident |
| Underwater clue dressing | 3 lights, 3 small emitters, primitives | static, 3 sites |
| Habitat rules | pure function per calm animal per frame | existing wildlife cap (10) |
| Held weapon | 2 sprites | swapped only when the weapon changes |
| Telegraph v2 | ~20 meshes for ≤ 1 s per windup | self-freeing |
| Graphics Low | sun shadows off, MSAA off, particles ×0.4 | visual only |

Heaviest CPU case remains the large factory (p99 ≈ 20 ms headless). On the real GPU the Low preset and the 4P
analytics sampling are the levers; verification is PENDING HARDWARE.
