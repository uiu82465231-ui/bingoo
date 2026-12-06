# STARLiT Phase 4P — Cross-Layer Cargo Network

## Overview
Phase 4P elevates Cargo Drones (`IndustryDrones`) from single-layer shuttles into an **automated cross-layer logistics network** bridging Surface factories and Underground layers (`L-1`–`L-5`) via paired Transfer Hubs and Cargo Lifts, complete with stock policies, pickup reservations, live ETA, safe mid-flight dismantle recovery, and Minimap tracking.

## Key Source Files
- **Simulation**: [`scripts/game/industry_drones.gd`](../scripts/game/industry_drones.gd) (`set_cross_layer_route`, `on_structure_dismantled`, `_reserve_pickup`, `_estimate_eta_s`)
- **UI**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`[8]` -> **Drones** tab: route assignment, ETA display, Recall/Resume)
- **Minimap Integration**: [`scripts/ui/minimap_widget.gd`](../scripts/ui/minimap_widget.gd) & [`scripts/world/forest_landing.gd`](../scripts/world/forest_landing.gd) (`update_cargo_drones`)
- **Automated Tests**: [`tests/unit/test_cargo_network_4p.gd`](../tests/unit/test_cargo_network_4p.gd) (`27/27 PASS`)

## Cargo Network Buildings
| Building ID | Layer | Role |
|---|---|---|
| `remote_cargo_depot` | Surface / Underground | Remote outpost staging buffer for long-haul drone routes |
| `logistics_dispatch` | Surface / Underground | High-capacity cargo drone dispatch hub |
| `surface_transfer_hub` | Surface | Surface terminus for cross-layer underground transfers |
| `underground_transfer_hub` | Underground (`L-1`–`L-5`) | Subterranean terminus linked to the Surface Transfer Hub |
| `cross_layer_dock` | Surface / Underground | High-throughput inter-layer dock for bulk aerospace ore/alloys |

## Policies & Safety Guarantees
- **Stock Policies**: Configurable `min_stock` (dispatch threshold), `max_stock` (destination cap), and `batch_size` prevent pointless 1-item flights and destination overflows.
- **Runtime Pickup Reservations**: Multiple drones serving the same source storage reserve exact pickup quantities so two drones never contend for the same stack.
- **Safe Mid-Flight Dismantle Recovery**: Dismantling a drone station, source storage, or destination hub while a drone is mid-flight (`on_structure_dismantled`) immediately recovers all carried items into the player bag or nearest storage — zero items ever vanish.
- **Live Minimap & ETA**: Active cargo drones display live cyan triangles on the Minimap and remaining transit ETA in the Drones tab.
