# STARLiT Phase 4P — Vertical Logistics System

## Overview
Vertical Logistics extends the Phase 4M 100 ms integer-stepped factory simulation (`IndustryState`) across all 4 elevation tiers (`Lv0`–`Lv3`), enabling multi-story conveyor runs, covered protective belts, and high-speed vertical item lifts without losing or duplicating a single item.

## Key Source Files
- **Simulation**: [`scripts/game/industry_state.gd`](../scripts/game/industry_state.gd) (`_ck(layer, c, elev)`, `_step_belts`, `_step_item_lifts`, `_belt_out_cell`)
- **Definitions**: [`data/definitions/engineering_4p.json`](../data/definitions/engineering_4p.json) (`buildings` + `research` node `vertical_logistics`)
- **Visuals & Carriage Animation**: [`scripts/world/industry_controller.gd`](../scripts/world/industry_controller.gd) (`machine_vertical_item_lift.png` + oscillating carriage indicator)
- **Automated Tests**: [`tests/unit/test_vertical_logistics_4p.gd`](../tests/unit/test_vertical_logistics_4p.gd) (`42/42 PASS`), [`tests/unit/test_industry_rules.gd`](../tests/unit/test_industry_rules.gd) (`134/134 PASS`)

## Vertical Logistics Buildings
| Building ID | Name | Role | Behavior |
|---|---|---|---|
| `conveyor_elevated` | Elevated Conveyor | Upper-deck belt (`Lv1`–`Lv3`) | Moves items along elevated decks without colliding with ground belts below |
| `conveyor_covered` | Covered Conveyor | Weather-shielded belt | Protects cargo lines on exposed upper decks & bridges |
| `conveyor_ramp` | Conveyor Ramp (Up) | `+1` elevation transition | Delivers items from cell `(c, elev)` directly into `(c + dir, elev + 1)` |
| `conveyor_ramp_down` | Conveyor Ramp (Down) | `-1` elevation transition | Delivers items from `(c, elev)` down into `(c + dir, elev - 1)` |
| `vertical_item_lift` | Vertical Item Lift | Multi-floor shaft (`Lv0`↔`Lv3`) | Connects stacked lifts sharing `(layer, cell)` and transports items vertically with deterministic integer travel time |

## Elevation-Aware Grid Indexing
- Cell occupancy keys use `_ck(layer, c, elev)` so a ground-floor belt at `(x, z, Lv0)` and an elevated belt at `(x, z, Lv1)` operate independently without collision.
- Structural decks (`elevated_platform`, `catwalk`, `industrial_bridge`) are excluded from the industrial belt/machine collision map so machines and conveyors sit cleanly on top of them.
- **Exact Integer Item Conservation**: Every item in transit inside a ramp or `vertical_item_lift` is serialized in `industry_4m` and restored identically on SaveV3 reload (verified across multi-floor closed loops with zero drift).
