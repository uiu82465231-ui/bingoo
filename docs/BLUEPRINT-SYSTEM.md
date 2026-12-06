# STARLiT Phase 4P — Factory Blueprint System

## Overview
The Factory Blueprint System lets players capture multi-level factory layouts, transform them (90° rotation and X-axis mirroring), manage a saved blueprint library, and deploy them either atomically (`Build All`) or as non-functional 3D hologram plans (`Place Ghost Plan`) to complete progressively as materials become available.

## Key Source Files
- **Rules & State**: [`scripts/game/blueprint_state.gd`](../scripts/game/blueprint_state.gd) (`BlueprintState`, held at `state.blueprints`)
- **3D Hologram Ghost Rendering**: [`scripts/world/industry_controller.gd`](../scripts/world/industry_controller.gd) (`_sync_ghosts`)
- **UI Tab**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`[8]` -> **Blueprints** tab)
- **Automated Tests**: [`tests/unit/test_blueprint_4p.gd`](../tests/unit/test_blueprint_4p.gd) (`21/21 PASS`), [`tests/qa/test_phase4p_qa.gd`](../tests/qa/test_phase4p_qa.gd)

## Capabilities & Safety Guarantees
- **Capture Limits**: Up to `16 × 16 m` footprint and `128` buildings across all elevation levels (`Lv0`–`Lv3`).
- **Zero-Exploit Sanitization**: Captures *only* layout metadata (`module_id`, relative `(dx, dz)`, `elevation`, `rot_deg`, recipe ID, sorter/storage filters, priority, lift target). **Never** captures stored items, fuel, power charge, or craft progress — preventing any item-duplication exploit.
- **Transformations**:
  - `rotate_cw(bp_id)`: 90° clockwise coordinate & facing rotation preserving relative alignment.
  - `mirror_x(bp_id)`: Horizontal reflection with correct directional facing remap.
  - `rename()`, `duplicate_bp()`, `delete_bp()`: Full library management.
- **Atomic Deployment (`build_all`)**:
  - Validates research unlocks, structural support, collision footprints, nest protection zones, and complete material availability across the entire blueprint *before* mutating state.
  - Succeeds 100% or rolls back 100% with zero materials spent and zero partial buildings.
- **Ghost Plans (`build_plan` / `complete_ghost` / `clear_ghosts`)**:
  - Places translucent cyan 3D hologram markers (`IndustryController._sync_ghosts`) that consume zero power, zero items, and do not run simulation ticks.
  - Completing a ghost validates materials and replaces the hologram with the real structure cleanly.
- **SaveV3 Block**: Optional strict **`blueprints_4p`** block (`version: 1`) persisting both saved blueprints and active ghost plans with strict schema checks.
