# STARLiT Phase 4P — Structural Support & Integrity Graph

## Overview
Multi-level factories obey a deterministic **Breadth-First Search (BFS) Structural Support Graph** implemented in [`scripts/game/construction_state.gd`](../scripts/game/construction_state.gd). No elevated deck, bridge, ramp, or upper-floor machine can float in mid-air, and dismantling a load-bearing pillar or foundation is safely blocked whenever doing so would orphan supported structures above.

## Elevation Constants
- `LEVEL_HEIGHT = 2.5` m (`Lv0 = 0.0 m`, `Lv1 = 2.5 m`, `Lv2 = 5.0 m`, `Lv3 = 7.5 m`)
- `MAX_ELEVATION = 3`
- `MAX_CANTILEVER = 2` (horizontal grid cells from a grounded vertical support column)

## Support Propagation Rules
1. **Ground Anchors (`Lv0`)**: Any `reinforced_foundation`, `support_pillar`, `industrial_wall`, `reinforced_wall`, `industrial_ramp`, or `industrial_stairs` placed at `elevation == 0` has `distance = 0` (directly grounded).
2. **Vertical Transfer**: `support_pillar`, `industrial_wall`, `reinforced_wall`, `industrial_ramp`, and `industrial_stairs` propagate support upward from `elevation - 1` to `elevation` at the same `(x, z)` cell with reset cantilever distance (`0`).
3. **Horizontal Cantilever Transfer**: `elevated_platform`, `support_beam`, `catwalk`, `industrial_bridge`, and `floor_hatch` propagate support laterally to 4-connected neighbors at the same elevation up to `MAX_CANTILEVER = 2` cells.
4. **Upper-Floor Machinery**: Industrial buildings and defense turrets placed at `elevation >= 1` require a walkable supported structural deck (`elevated_platform`, `catwalk`, `industrial_bridge`) directly beneath their footprint cells.

## Safe Dismantle Guard (`can_dismantle`)
Before removing any structure `sid`:
1. `ConstructionState.can_dismantle(sid)` simulates the support graph with `sid` excluded.
2. If any remaining elevated structure or upper-floor machine loses support, dismantle is rejected with a clear user-facing reason (`"Supports N upper structure(s) — dismantle above first"`).
3. No floating buildings, lost cargo, or partial deletions can ever occur.

## Verification
- Covered by [`tests/unit/test_construction_4p.gd`](../tests/unit/test_construction_4p.gd) (`31/31 PASS`): grounded foundation, pillar stack up to Lv3, cantilever limit enforcement, upper-level turret/machine placement, dismantle guard rejection & post-clearance acceptance, and SaveV3 reload consistency.
