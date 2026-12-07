# STARLiT — Performance (Phase 4T)

**Environment limit:** this container has no GPU. Every number below is **headless (no rendering), CPU frame
cost only** (draw calls and VRAM read 0). They are not comparable with the Phase 4S RTX 3050 figures
(122.5 FPS combined stress at 1080p, 1% low 64.1, p99 15.61 ms, 943 draw calls, 180.2 MB VRAM). The 1080p GPU run
must be done on the owner's machine:

```bash
godot --path . -s res://tools/qa/benchmark_4t.gd -- 10      # window 1920x1080, real GPU
```

Headless average FPS is capped by the loop (~145); p95 / p99 / max and 1 % lows show the real CPU spikes.

| Scenario | frames | avg FPS | mean ms | p95 ms | p99 ms | max ms | 1% low FPS | physics ms | process ms | nodes | static MB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| warmup | 292 | 145.7 | 6.86 | 9.92 | 11.12 | 16.29 | 72.0 | 4.451 | 3.630 | 2824 | 201.4 |
| 01_dense_forest | 726 | 145.1 | 6.89 | 11.29 | 12.45 | 15.61 | 72.9 | 11.315 | 2.542 | 3477 | 210.1 |
| 02_wetlands_rain | 726 | 145.0 | 6.89 | 11.31 | 11.98 | 13.84 | 79.9 | 7.105 | 2.090 | 3423 | 210.0 |
| 03_crystal_highlands | 726 | 145.1 | 6.89 | 11.74 | 12.47 | 15.94 | 69.8 | 8.906 | 3.412 | 3462 | 212.1 |
| 04_frontier_streaming | 725 | 145.0 | 6.90 | 11.53 | 13.85 | 22.40 | 59.0 | 10.339 | 5.329 | 3300 | 209.3 |
| 05_cave_chamber | 726 | 145.1 | 6.89 | 10.03 | 11.51 | 15.35 | 78.2 | 10.923 | 3.220 | 3347 | 212.2 |
| 06_underground_l5 | 726 | 145.1 | 6.89 | 9.90 | 11.89 | 16.13 | 77.0 | 10.142 | 3.269 | 3479 | 213.3 |
| 07_underwater | 726 | 144.9 | 6.90 | 11.76 | 12.40 | 16.45 | 72.0 | 10.169 | 2.784 | 3451 | 213.2 |
| 08_wildlife_companion | 725 | 144.9 | 6.90 | 11.99 | 14.75 | 25.52 | 57.5 | 12.197 | 4.276 | 3478 | 213.0 |
| 09_guardian_combat | 726 | 145.1 | 6.89 | 9.88 | 10.27 | 14.54 | 80.0 | 6.304 | 1.975 | 3010 | 212.1 |
| 10_factory_raid_weather | 870 | 144.8 | 6.90 | 13.21 | 17.12 | 29.23 | 49.5 | 12.717 | 40.002 | 4235 | 230.1 |

Workload notes: 04 streams 4 feature chunks (9 resident chunks, 3 features); 08 has 10 active Frontier animals;
10 is 11 factory lines (121 buildings) + raid warning + alien rain - the heaviest case (process 40 ms average is
the industry step in the headless loop; p99 17 ms, max 29 ms).

## Transit and memory

10 transit rounds after a warm-up (ship -> 4 Frontier feature chunks -> cave L-1 in and out -> ship):

`transit rounds=10 after_warmup nodes 4192 -> 4192 (+0) orphans 0 -> 0 objects 9399 -> 9399 (+0) static_mb 230.4 -> 230.4 (-0.0) resident_chunks 0 -> 0`  -> transit_result PASS (chunks, colliders, wildlife, nodes, discovery markers all released when the
explorer returns to the ship; no orphan nodes, no object or RAM drift).

Save / load soak (100 loads, `tests/qa/test_reload_soak_4o.gd`, now with the exploration_4t block in every
save): see TESTING-4T for the run on the final SHA (old GameState1B freed at 10 / 50 / 100, nodes / orphans /
objects / RAM flat).

## Costs added by 4T and how they are bounded

- Feature generation is pure and per chunk; it runs once per chunk load. Build Mode keep-out circles are
  cached by (seed, discovered chunks, suppressed features); minimap discovery pips by (seen, claimed).
- Each feature adds 3-12 static colliders and a few sprites; they live under the chunk root and are freed with it.
- No new particles or per-frame physics queries; the seen check runs every 0.4 s over resident discoveries.
