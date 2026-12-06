# STARLiT Phase 4P — Factory Analytics Dashboard

## Overview
Factory Analytics provides zero-overhead, fixed-memory production telemetry inside the Industry Window (`[8]` -> **Analytics** tab), helping players spot bottlenecks, track per-minute throughput, monitor machine utilization, and balance power surplus across large multi-level factories.

## Key Source Files
- **Telemetry Engine**: [`scripts/game/factory_analytics.gd`](../scripts/game/factory_analytics.gd) (`FactoryAnalytics`, held at `state.ind.analytics` via `WeakRef` back-ref)
- **UI Tab**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`_analytics`)
- **Automated Tests**: [`tests/unit/test_analytics_vehicles_4p.gd`](../tests/unit/test_analytics_vehicles_4p.gd) (`34/34 PASS`)

## Fixed-Memory Ring Buffer Architecture
- Uses **three fixed 60-slot circular ring buffers** (zero dynamic array growth, O(1) memory footprint):
  - **1-Minute Window (`1m`)**: `60 × 1 s` buckets — instant live production/consumption rates
  - **5-Minute Window (`5m`)**: `60 × 5 s` buckets — medium-term factory line balance
  - **30-Minute Window (`30m`)**: `60 × 30 s` buckets — macro aerospace fabrication trends
- **Tracked Metrics**:
  - Per-item `produced/min`, `consumed/min`, and `net/min` delta
  - Per-machine **Utilization %** (working vs idle/starved/blocked ticks)
  - Storage fill % and alert flags (`>= 90%` full)
  - Network power supply vs demand surplus/deficit (kW) & battery charge %
  - **Automatic Bottleneck Detector**: surfaces the top starved inputs, output-blocked machines, and low-power circuits with actionable status tags.
- **Non-Persistent Runtime Telemetry**: Analytics buffers reset cleanly on load and never bloat SaveV3 files or leak `GameState1B` references.
