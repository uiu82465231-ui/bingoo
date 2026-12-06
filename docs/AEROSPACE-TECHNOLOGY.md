# STARLiT Phase 4P — Aerospace Technology & Recipe Chain

## Overview
Phase 4P adds a complete late-game **Aerospace Technology Tree** (21 DAG-validated research nodes), **12 aerospace materials**, and **12 multi-tier industrial recipes** linking raw subterranean/surface ores directly to modular spaceship rooms and external spacecraft components.

## Key Source Files
- **Generator**: [`tools/data/make_engineering_4p.py`](../tools/data/make_engineering_4p.py)
- **Generated Data**: [`data/definitions/engineering_4p.json`](../data/definitions/engineering_4p.json)
- **Loader & Research DAG**: [`scripts/game/industry_state.gd`](../scripts/game/industry_state.gd) (`defs_4p`, `research_nodes()`, `research_block()`)
- **Automated Tests**: [`tests/unit/test_vertical_logistics_4p.gd`](../tests/unit/test_vertical_logistics_4p.gd), [`tests/unit/test_spaceship_4p.gd`](../tests/unit/test_spaceship_4p.gd)

## 12 Aerospace Items & Materials
| Item ID | Name | Role |
|---|---|---|
| `titanium_alloy` | Titanium Alloy | High-strength airframe & deck beams |
| `carbon_composite` | Carbon Composite | Lightweight structural hull paneling |
| `aerospace_frame` | Aerospace Frame | Modular ship room chassis |
| `thermal_shield_plate` | Thermal Shield Plate | Atmospheric entry & solar heat protection |
| `precision_circuit` | Precision Circuit | Avionics, navigation & analytics logic |
| `crystal_processor` | Crystal Processor | Deep-space navigation & sensor computing |
| `energy_core` | Energy Core | High-density ship reactor & capacitor core |
| `propulsion_nozzle` | Propulsion Nozzle | Ion & RCS thruster exhaust assemblies |
| `cryogenic_fuel` | Cryogenic Fuel | Interplanetary launch propellant |
| `life_support_module` | Life Support Module | Closed-loop atmosphere & water reclamation |
| `navigation_core` | Navigation Core | Star Map interplanetary trajectory computer |
| `ship_hull_segment` | Ship Hull Segment | Pressurized modular ship hull bulkhead |

## 21 Research Nodes (Acyclic DAG)
Grouped into clean engineering tiers after Phase 4M (`Logistics II`, `Power I`, `Industrial Production II`, `Robotics I`):
- **Construction**: `structural_engineering`, `elevated_platforms`, `heavy_architecture`
- **Logistics & Blueprints**: `factory_blueprints`, `vertical_logistics`, `cross_layer_cargo`, `advanced_distribution`
- **Energy**: `energy_solar`, `energy_geothermal`, `energy_storage_2`, `smart_power_grid`
- **Analytics & Vehicles**: `factory_analytics`, `vehicle_workshop_tech`, `rover_upgrades_2`, `drone_upgrades_2`
- **Aerospace & Shipyard**: `aerospace_materials`, `precision_avionics`, `cryogenic_propulsion`, `modular_shipyard`, `orbital_systems`, `interplanetary_readiness`

All 21 nodes are verified acyclic by automated unit tests, and the Research UI displays every **READY TO START** node at the top of the panel so unlocked research is always one click away.
