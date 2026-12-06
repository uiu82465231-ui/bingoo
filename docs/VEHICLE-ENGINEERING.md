# STARLiT Phase 4P — Vehicle Engineering & Upgrades

## Overview
Phase 4P connects factory production directly back into planetary exploration by introducing the **Vehicle Workshop** (`vehicle_workshop`) and **14 craftable upgrades** (8 for the Planetary Rover and 6 for the Survey Drone), plus instant workshop repair & battery recharge.

## Key Source Files
- **Rules & State**: [`scripts/game/vehicle_engineering.gd`](../scripts/game/vehicle_engineering.gd) (`VehicleEngineering`, held at `state.vehicles`)
- **Vehicle Integration**: [`scripts/game/rover_state.gd`](../scripts/game/rover_state.gd) & [`scripts/game/drone_state.gd`](../scripts/game/drone_state.gd) (read live bonuses via `WeakRef` to `VehicleEngineering`)
- **UI Tab**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`[8]` -> **Vehicles** tab)
- **Automated Tests**: [`tests/unit/test_analytics_vehicles_4p.gd`](../tests/unit/test_analytics_vehicles_4p.gd) (`34/34 PASS`), [`tests/unit/test_rover_rules.gd`](../tests/unit/test_rover_rules.gd) (`36/36 PASS`), [`tests/unit/test_drone_rules.gd`](../tests/unit/test_drone_rules.gd) (`33/33 PASS`)

## 8 Rover Upgrades
| Upgrade ID | Effect |
|---|---|
| `reinforced_chassis` | Increases Rover max hull integrity & impact resistance |
| `high_traction_wheels` | Boosts Rover top speed (`+20%`) and hill climb grip |
| `cargo_rack` | Expands Rover ore cargo capacity (`+8` stacks) |
| `advanced_battery` | Increases Rover battery reserve (`+60%`) |
| `terrain_scanner` | Extends ore & hazard detection radius while driving |
| `enhanced_headlights` | Widens and brightens Rover night headlamp cone |
| `utility_winch` | Improves recovery torque on steep quarry slopes |
| `protective_armor` | Reduces wildlife/spore hazard damage taken while driving |

## 6 Survey Drone Upgrades
| Upgrade ID | Effect |
|---|---|
| `extended_range_antenna` | Expands maximum flight tether radius (`+50%`) |
| `high_density_cell` | Increases Survey Drone flight battery capacity (`+60%`) |
| `wide_spectrum_scanner` | Boosts mineral vein & buried deposit scan radius |
| `turbo_rotors` | Increases Survey Drone cruising flight speed (`+25%`) |
| `stabilized_optics` | Reduces scan lock time and clarifies subterranean veins |
| `weather_shielding` | Prevents spore-wind / rain battery drain penalties |

## SaveV3 Persistence
- Persisted under optional strict SaveV3 block **`vehicles_4p`** (`version: 1`, installed Rover/Drone upgrade sets, integrity & charge state).
- Zero regressions when `vehicles_4p` is absent in legacy SaveV1/V2/V3 files (`RoverState` and `DroneState` fall back seamlessly to baseline stats).
