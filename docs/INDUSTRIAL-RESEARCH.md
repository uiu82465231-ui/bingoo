# STARLiT Industrial Research (Phase 4M)

Rules: `IndustryState` (`research_block`, `start_research`, `_research_step`). UI: Industry window → Research tab
(`C` at a Research Station opens it). Overview: [INDUSTRIAL-SYSTEM](INDUSTRIAL-SYSTEM.md).

## How it works

1. Build a **Research Station** (tier 1, no research needed; 5 kW, priority 4) and power it. The old Power Unit
   is enough at the start.
2. Put the node's materials into the station: `E` with them in the bag, or an inserter/hauler/drone. The station
   accepts only items that some unfinished node costs.
3. **Start** in the Research tab. The cost is taken from the stations at that moment. Progress runs in game time ×
   the best station's power satisfaction, plus researcher creatures' bonus. Without power it stops.
4. One node at a time. **Cancel** stops it; the materials were already spent (the button says so).
5. When it finishes, its buildings and recipes unlock at once. Locked buildings show "(LOCKED)" in Build Mode and are refused.

The Research tab lists every node by category, with time, cost, prerequisites and why it cannot start
(another node running, a prerequisite, a milestone, no station, missing materials).

## The tree

| Node | Category | Time | Cost | Needs | Milestone |
|---|---|---|---|---|---|
| Logistics I (`logistics_1`) | logistics | 45 s | 2 refined_alloy, 4 alien_wood | — | — |
| Power I (`power_1`) | power | 45 s | 2 refined_alloy, 2 battery | — | — |
| Logistics II (`logistics_2`) | logistics | 60 s | 2 steel_plate, 2 mechanical_gear | Logistics I | — |
| Bio Technology I (`bio_tech_1`) | bio | 60 s | 2 bio_filament, 2 lumina_sap, 1 steel_plate | Power I | — |
| Industrial Production II (`industry_2`) | industry | 75 s | 3 steel_plate, 2 copper_conductor | Logistics I, Power I | — |
| Power II (`power_2`) | power | 90 s | 2 electronic_circuit, 1 energy_capacitor | Power I, Industrial Production II | — |
| Logistics III (`logistics_3`) | logistics | 90 s | 2 electronic_circuit, 1 motor_unit | Logistics II, Industrial Production II | — |
| Robotics I (`robotics_1`) | robotics | 90 s | 2 motor_unit, 2 electronic_circuit | Logistics II, Industrial Production II | — |
| Industrial Production III (`industry_3`) | industry | 120 s | 2 motor_unit, 1 advanced_composite, 2 electronic_circuit | Industrial Production II, Robotics I | — |
| Robotics II (`robotics_2`) | robotics | 120 s | 2 drone_component, 1 crystal_processor | Robotics I, Logistics III, Industrial Production III | — |
| Deep Mining Logistics (`deep_mining`) | deep_mining | 120 s | 4 steel_plate, 2 motor_unit | Robotics I | reached_l4 |
| Power III (`power_3`) | power | 150 s | 2 advanced_composite, 1 crystal_processor | Power II, Industrial Production III | — |
| Robotics III (`robotics_3`) | robotics | 150 s | 3 drone_component, 2 energy_capacitor | Robotics II | — |
| Ancient Technology (`ancient_tech`) | ancient | 180 s | 2 crystal_processor, 2 advanced_composite | Industrial Production III | aethron_defeated |

The graph has no cycles (checked in the QA suite, section A).

## Milestones

- **Deep Mining Logistics** needs the explorer to have reached L-4 (the Abyssal Mineral Depths, `ug.discovered_layers`).
- **Ancient Technology** needs Aethron defeated (`ug.aethron_core_claimed` or `aethron_defeated`). The Ancient Tech
  Core is a **milestone, never a cost**: researching does not consume or move it (QA section H checks the item count).
