# STARLiT Phase 4Q — Resource Flow & Industrial Progression Matrix

## End-to-End First Planet Supply Chains
1. **Ore Chain**: Surface/Cave `ore_cyan` & `ore_violet` -> `ore_crusher` (`crystal_fragment`) & `industrial_smelter` (`refined_alloy`, `steel_plate`) -> Tier 2–3 machines & `aerospace_alloy`.
2. **Timber Chain**: `alien_wood` -> `sawmill` (`treated_timber`) -> foundations, logistics & habitats.
3. **Bio-Energy Chain**: `lumina_sap` / `bio_filament` -> `bio_processor` (`bio_fuel_cell`, `industrial_fuel`) -> `biofuel_generator` (`20 kW` verified live output) + `cryogenic_fuel_cell` for Starship launch.
4. **High-Tier Power Chain**: `cavern_prism` -> `crystal_resonance_gen` (`60 kW` rated / `35 kW` battery charge saturation verified) + weather-reactive `solar_collector` + `industrial_battery_bank` + `emergency_backup_unit`.
5. **Aerospace Chain**: `aerospace_alloy`, `crystal_processor`, `thermal_ceramic`, `precision_circuit`, `cryogenic_fuel_cell` -> 11 Modular Ship Rooms + 10 External Components -> 9/9 Interplanetary Departure Readiness.

## Economy & Anti-Exploit Verification
- All inventory, conveyor, vertical lift, cargo drone, blueprint (`build_all`), and ship build-queue cancel operations enforce strict integer conservation (`0` duplication, `0` item loss).
- `EconomyState` dynamic settlement pricing prevents buy/sell infinite-credit loops (verified by `test_civilization_rules.gd`).
- Research DAG (8 Phase 4M + 21 Phase 4P = 29 nodes) verified acyclic with zero circular prerequisites.
