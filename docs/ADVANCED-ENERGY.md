# STARLiT Phase 4P — Advanced Energy Network

## Overview
Phase 4P upgrades STARLiT's integer-joule industrial power grid (`IndustryState._step_power`) with weather-reactive solar output, crystal resonance generation, tiered battery banks, shortage-only emergency backup, wide-range power distribution, priority load shedding, and live power-grid breakers.

## Key Source Files
- **Simulation**: [`scripts/game/industry_state.gd`](../scripts/game/industry_state.gd) (`_step_power`, `_solar_output_w`, `toggle_power_switch`, `_rebuild_power_networks`)
- **Planet Coupling (WeakRef)**: [`scripts/game/planet_state.gd`](../scripts/game/planet_state.gd) (`solar_light_pm()`, `current_weather()`) — held weakly by `IndustryState` (`WeakRef`) to prevent `RefCounted` cycles.
- **UI**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`[8]` -> **Power** tab: live network stats + breaker toggle buttons)
- **Automated Tests**: [`tests/unit/test_energy_4p.gd`](../tests/unit/test_energy_4p.gd) (`29/29 PASS`), [`tests/unit/test_industry_rules.gd`](../tests/unit/test_industry_rules.gd) (`134/134 PASS`)

## Advanced Energy Buildings
| Building ID | Role | Specs |
|---|---|---|
| `solar_collector` | Dynamic Solar Generator | Scales linearly with `PlanetState.solar_light_pm()` (day `100%`, dawn/dusk `55%`, night `0%`, rain `60%`, spore wind `75%`, crystal mist `85%`); `+25%` with `energy_solar` research |
| `crystal_resonance_gen` | High-Output Generator | `60 kW` clean resonant output (`+25%` with `energy_geothermal` research) |
| `small_battery_bank` | Compact Storage | `120 kJ` capacity for local peak smoothing |
| `industrial_battery_bank` | Bulk Grid Storage | `600 kJ` capacity for overnight solar buffering |
| `high_cap_energy_cell` | Aerospace-Grade Bank | `1,500 kJ` capacity for Shipyard & high-tier assembly |
| `emergency_backup_unit` | Shortage-Only Reserve | Discharges **only** when active grid demand exceeds primary supply + regular batteries |
| `power_distributor` | Wide-Area Hub | `14 m` link radius spanning multi-level factory wings |
| `priority_controller` | Smart Load Shedder | Reserves configurable battery % (`30%` default) for essential infrastructure (`research`, `turret`, `lift`, `drone_station`) |
| `power_switch` | Dynamic Grid Breaker | Toggles `closed` / `open` in real time (`[E]` or Power tab) to split or bridge sub-networks dynamically |

## Energy Conservation & SaveV3
- All generation, demand, battery charge/discharge, and surplus calculations execute in **whole integer watts and joules** on the fixed `100 ms` simulation tick (`ΔJ = W / 10`).
- `IndustryState.load_dict()` invalidates `_topo_rev = -1` so open `power_switch` breakers immediately isolate sub-networks on reload.
