# STARLiT Phase 4P — Modular Spaceship Construction & Departure Readiness

## Overview
The crowning goal of Phase 4P unites resource gathering, multi-level factory automation, research, energy, and aerospace manufacturing into **Modular Spaceship Construction**: players expand their landed starship with **11 modular interior rooms** and **10 external aerospace components**, fuel cryogenic tanks, and fulfill a **9-item Interplanetary Departure Readiness Checklist** integrated with the Cockpit Star Map.

## Key Source Files
- **Rules & State**: [`scripts/game/spaceship_state.gd`](../scripts/game/spaceship_state.gd) (`SpaceshipState`, held at `state.ship`)
- **3D Cutaway Expansion & Terminal**: [`scripts/world/spaceship_controller.gd`](../scripts/world/spaceship_controller.gd) (`SpaceshipController`)
- **Shipyard UI**: [`scripts/ui/industry_panel.gd`](../scripts/ui/industry_panel.gd) (`[8]` -> **Shipyard** tab)
- **Cockpit Star Map Readiness Banner**: [`scripts/world/phase2b_controller.gd`](../scripts/world/phase2b_controller.gd)
- **Automated Tests**: [`tests/unit/test_spaceship_4p.gd`](../tests/unit/test_spaceship_4p.gd) (`56/56 PASS`), [`tests/integration/test_phase2b_scene.gd`](../tests/integration/test_phase2b_scene.gd) (`54/54 PASS`), [`tests/qa/test_phase4p_qa.gd`](../tests/qa/test_phase4p_qa.gd)

## 11 Modular Ship Rooms (Grid & Port Adjacency)
Starting from the **2 existing core rooms** (`cockpit` and `core_hub`, preserving all Ship Hub stations: Locker, Bench, Incubator, Battery Station, Pet Pad, Star Map), players expand along valid port-adjacent slots:
1. `cockpit` (Core — pre-built)
2. `core_hub` (Core — pre-built)
3. `power_room` (`+180 kW` onboard ship reactor — powers full 11-room + 10-component build with `+38 kW` surplus)
4. `engine_bay` (Main propulsion deck)
5. `fuel_storage` (Cryogenic fuel vault — enables fuel loading up to `100%`)
6. `life_support` (Oxygen & thermal scrubbers)
7. `research_lab` (Deep-space aerospace laboratory)
8. `cargo_bay` (Bulk interplanetary cargo deck)
9. `crew_quarters` (Explorer & companion deep-space habitat)
10. `medical_bay` (Trauma & bio-stabilization chamber)
11. `workshop_bay` (Onboard fabrication & repair bay)

## 10 External Aerospace Components
`reinforced_hull_plating`, `thermal_heat_shield`, `main_ion_thruster`, `rcs_maneuver_thrusters`, `deep_space_antenna`, `orbital_sensor_array`, `solar_wing_array`, `deflector_shield_grid`, `docking_collar`, `navigation_computer`.

## Telemetry & 9-Item Departure Readiness Checklist
Full build telemetry: **`mass = 995 t`**, **`hull_integrity = 2115`**, **`power_balance = +38 kW`**, **`thrust = 900 kN`**, **`fuel = 100/100`**.
1. Structural Hull Reinforced (`reinforced_hull_plating` + `thermal_heat_shield`)
2. Propulsion Online (`engine_bay` + `main_ion_thruster` + `rcs_maneuver_thrusters`)
3. Ship Power Positive (`power_room` + net power `>= 0 kW`)
4. Cryogenic Fuel Loaded (`fuel_storage` + `100%` cryogenic fuel)
5. Life Support Active (`life_support` + `crew_quarters`)
6. Navigation & Comms Linked (`navigation_computer` + `deep_space_antenna` + `orbital_sensor_array`)
7. Shielding & Docking Ready (`deflector_shield_grid` + `docking_collar`)
8. Scientific & Cargo Decks Equipped (`research_lab` + `cargo_bay` + `workshop_bay` + `medical_bay`)
9. Zero Active Construction Queue (all modules finalized)

## Build Queue & SaveV3
- Construction advances strictly in **gameplay simulation time** (`delta`), never wall-clock time; cancelling an active build job explicitly refunds `100%` of queued materials.
- Persisted under optional strict SaveV3 block **`ship_4p`** (`version: 1`).
