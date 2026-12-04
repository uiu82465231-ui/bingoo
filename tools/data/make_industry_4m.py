#!/usr/bin/env python3
"""Phase 4M Industrial Automation data (idempotent).

Writes data/definitions/industry_4m.json (buildings, machine recipes, research DAG,
tuning) and adds the industrial items to data/definitions/content_1b.json (items)
and data/definitions/resources_4j.json (registry entries with icons).
Run from the project root:  python3 tools/data/make_industry_4m.py
Never edit industry_4m.json by hand.

Units: power in kW, energy in J (integers; kW x ms = J), time in ms.
Grid: logistics parts are 1 m cells (footprint 0.84 so neighbours can touch with the
0.15 m placement margin); machines cover whole cells (2x2 -> 1.84, 3x3 -> 2.84).
"""
import json
from collections import OrderedDict

CONTENT = "data/definitions/content_1b.json"
RES = "data/definitions/resources_4j.json"
OUT = "data/definitions/industry_4m.json"
ICON = "res://assets/sprites/industry_4m/icon_%s.png"

# --- Items (15 from the spec + 3 cargo drone airframes) -------------------------------------
# id, name, stack, rarity, description
ITEMS = [
    ("copper_conductor", "Copper Conductor", 12, "uncommon", "Drawn conductor wire from alloy and crystal fragments. Carries power and signals."),
    ("steel_plate", "Steel Plate", 10, "uncommon", "Rolled structural plate from Refined Alloy hardened with Basalt Core."),
    ("mechanical_gear", "Mechanical Gear", 12, "uncommon", "Cut steel gear for drives, arms and lifts."),
    ("electronic_circuit", "Electronic Circuit", 10, "rare", "Printed control board: copper traces on a Cavern Prism substrate."),
    ("reinforced_glass", "Reinforced Glass", 8, "uncommon", "Fused crystal glass in an alloy mesh. Used for sensors and panels."),
    ("motor_unit", "Motor Unit", 6, "rare", "Electric motor from steel plate and gears. Drives conveyors, inserters and drones."),
    ("industrial_bearing", "Industrial Bearing", 12, "uncommon", "Rolling bearing for anything that turns."),
    ("bio_polymer", "Bio Polymer", 10, "uncommon", "Synthetic resin cured from bio filament and Lumina sap."),
    ("energy_capacitor", "Energy Capacitor", 6, "rare", "Dense charge store. Burns in the Advanced Power Core."),
    ("crystal_processor", "Crystal Processor", 5, "epic", "Processor grown in Cavern Prism around an electronic circuit."),
    ("advanced_composite", "Advanced Composite", 6, "rare", "Steel, polymer and glass laminated into a light, hard panel."),
    ("drone_component", "Drone Component", 6, "rare", "Motor, circuit and composite airframe module for cargo drones."),
    ("ancient_tech_module", "Ancient Tech Module", 3, "legendary", "A module rebuilt from the Forgotten Civilization's designs."),
    ("transport_container", "Transport Container", 8, "uncommon", "Sealed crate for drones and the cargo lift."),
    ("industrial_fuel", "Industrial Fuel", 10, "uncommon", "Refined bio fuel for generators."),
    ("light_cargo_drone", "Light Cargo Drone", 1, "rare", "Tier 1 cargo drone airframe. Register it at a Cargo Drone Station."),
    ("industrial_cargo_drone", "Industrial Cargo Drone", 1, "epic", "Tier 2 cargo drone: more cargo, longer range."),
    ("heavy_transport_drone", "Heavy Transport Drone", 1, "legendary", "Tier 3 heavy lifter."),
]

# --- Machines (recipes are listed per recipe with the machines that can run them) --------------
# id, name, tier, power_kw, footprint cells, cost, research, description
MACHINES = [
    ("ore_crusher", "Ore Crusher", 1, 6, 2, {"refined_alloy": 2, "basalt_core": 2, "alien_wood": 2}, "",
     "Crushes raw ore into fragments and dust."),
    ("industrial_smelter", "Industrial Smelter", 1, 10, 2, {"refined_alloy": 3, "basalt_core": 3}, "",
     "Smelts ore and alloy into plate and conductor."),
    ("mechanical_assembler", "Mechanical Assembler", 1, 8, 2, {"refined_alloy": 3, "treated_timber": 2, "battery": 1}, "",
     "Cuts gears and builds bearings and motors."),
    ("component_workbench", "Component Workbench", 1, 4, 2, {"treated_timber": 3, "refined_alloy": 1}, "",
     "Assembles containers and capacitors."),
    ("bio_polymer_processor", "Bio Polymer Processor", 2, 6, 2, {"steel_plate": 2, "fiber_weave": 2, "mechanical_gear": 1}, "bio_tech_1",
     "Cures bio polymer and refines industrial fuel."),
    ("circuit_fabricator", "Circuit Fabricator", 2, 10, 2, {"steel_plate": 2, "copper_conductor": 3, "mechanical_gear": 2}, "industry_2",
     "Prints circuits and grows crystal processors."),
    ("composite_fabricator", "Composite Fabricator", 2, 12, 2, {"steel_plate": 3, "mechanical_gear": 2, "copper_conductor": 2}, "industry_2",
     "Fuses reinforced glass and laminates advanced composite."),
    ("industrial_refinery", "Industrial Refinery", 2, 8, 2, {"steel_plate": 3, "industrial_bearing": 2}, "bio_tech_1",
     "Refines resin and deep minerals."),
    ("advanced_assembler", "Advanced Assembler", 3, 16, 3, {"steel_plate": 4, "motor_unit": 2, "electronic_circuit": 2}, "industry_3",
     "Builds multi-part components and drone airframes."),
    ("ancient_tech_fabricator", "Ancient Technology Fabricator", 3, 24, 3, {"advanced_composite": 2, "crystal_processor": 2, "void_alloy": 2}, "ancient_tech",
     "Rebuilds Ancient Tech Modules from recovered designs."),
]

# id, machines, inputs, outputs, ms, research
RECIPES = [
    ("crush_cyan", ["ore_crusher"], {"ore_cyan": 2}, {"crystal_fragment": 1}, 6000, ""),
    ("crush_violet", ["ore_crusher"], {"ore_violet": 2}, {"cave_crystal_dust": 2}, 6000, ""),
    ("crush_basalt", ["ore_crusher"], {"basalt_core": 2}, {"cave_crystal_dust": 1, "crystal_fragment": 1}, 8000, ""),
    ("smelt_alloy", ["industrial_smelter"], {"ore_cyan": 2, "basalt_core": 1}, {"refined_alloy": 1}, 8000, ""),
    ("smelt_steel", ["industrial_smelter"], {"refined_alloy": 1, "basalt_core": 1}, {"steel_plate": 1}, 9000, ""),
    ("smelt_conductor", ["industrial_smelter"], {"refined_alloy": 1, "crystal_fragment": 1}, {"copper_conductor": 2}, 8000, ""),
    ("cut_gear", ["mechanical_assembler"], {"steel_plate": 1}, {"mechanical_gear": 2}, 6000, ""),
    ("make_bearing", ["mechanical_assembler"], {"refined_alloy": 1, "mechanical_gear": 1}, {"industrial_bearing": 2}, 7000, ""),
    ("make_motor", ["mechanical_assembler", "advanced_assembler"], {"steel_plate": 1, "mechanical_gear": 2}, {"motor_unit": 1}, 10000, ""),
    ("make_container", ["component_workbench"], {"steel_plate": 1, "treated_timber": 1}, {"transport_container": 1}, 6000, ""),
    ("make_capacitor", ["component_workbench"], {"copper_conductor": 2, "battery": 1}, {"energy_capacitor": 1}, 9000, ""),
    ("cure_polymer", ["bio_polymer_processor"], {"bio_filament": 1, "lumina_sap": 1}, {"bio_polymer": 1}, 7000, ""),
    ("brew_fuel", ["bio_polymer_processor", "industrial_refinery"], {"bio_polymer": 1, "spore_dust": 1}, {"industrial_fuel": 2}, 8000, ""),
    ("refine_resin_fuel", ["industrial_refinery"], {"abyssal_resin": 1, "bio_fuel_cell": 1}, {"industrial_fuel": 3}, 9000, ""),
    ("refine_mineral", ["industrial_refinery"], {"dense_mineral_core": 1}, {"crystal_fragment": 2, "basalt_core": 1}, 9000, ""),
    ("print_circuit", ["circuit_fabricator"], {"copper_conductor": 1, "cavern_prism": 1}, {"electronic_circuit": 1}, 10000, ""),
    ("grow_processor", ["circuit_fabricator"], {"electronic_circuit": 1, "cavern_prism": 1}, {"crystal_processor": 1}, 14000, ""),
    ("fuse_glass", ["composite_fabricator"], {"crystal_fragment": 2, "refined_alloy": 1}, {"reinforced_glass": 1}, 8000, ""),
    ("laminate_composite", ["composite_fabricator", "advanced_assembler"], {"steel_plate": 1, "bio_polymer": 1, "reinforced_glass": 1}, {"advanced_composite": 1}, 12000, ""),
    ("make_drone_component", ["advanced_assembler"], {"motor_unit": 1, "electronic_circuit": 1, "advanced_composite": 1}, {"drone_component": 1}, 15000, ""),
    ("make_light_drone", ["mechanical_assembler", "advanced_assembler"], {"motor_unit": 2, "electronic_circuit": 1, "transport_container": 1}, {"light_cargo_drone": 1}, 16000, "robotics_1"),
    ("make_industrial_drone", ["advanced_assembler"], {"drone_component": 2, "crystal_processor": 1, "transport_container": 1}, {"industrial_cargo_drone": 1}, 20000, "robotics_2"),
    ("make_heavy_drone", ["advanced_assembler"], {"drone_component": 3, "energy_capacitor": 2, "advanced_composite": 2}, {"heavy_transport_drone": 1}, 26000, "robotics_3"),
    ("make_ancient_module", ["ancient_tech_fabricator"], {"crystal_processor": 1, "void_alloy": 1, "relic_core": 1}, {"ancient_tech_module": 1}, 30000, "ancient_tech"),
]

# --- Logistics, storage, power, transport, research buildings --------------------------------
B = OrderedDict()


def bld(bid, name, category, kind, cells, cost, research="", power_kw=0.0, priority=5, extra=None, desc="", underground=True):
    d = OrderedDict([("name", name), ("category", category), ("kind", kind),
                     ("footprint", [round(cells - 0.16, 2), round(cells - 0.16, 2)]), ("cells", cells), ("grid", True),
                     ("cost", cost), ("research", research), ("power_kw", power_kw), ("priority", priority),
                     ("underground_allowed", underground), ("industrial", True), ("description", desc)])
    if extra:
        d.update(extra)
    B[bid] = d


for mid, name, tier, kw, cells, cost, research, desc in MACHINES:
    bld(mid, name, "production", "machine", cells, cost, research, kw, 5,
        {"tier": tier, "input_limit_batches": 3, "output_capacity": 12}, desc)

# Conveyors: travel_ms per 1 m cell, capacity items per cell.
bld("conveyor_basic", "Basic Conveyor", "logistics", "conveyor", 1, {"refined_alloy": 1, "alien_wood": 1}, "logistics_1", 0.1, 6,
    {"travel_ms": 1000, "capacity": 4}, "Moves items one cell per second.")
bld("conveyor_reinforced", "Reinforced Conveyor", "logistics", "conveyor", 1, {"steel_plate": 1, "mechanical_gear": 1}, "logistics_2", 0.15, 6,
    {"travel_ms": 700, "capacity": 4}, "Faster belt on steel rollers.")
bld("conveyor_fast", "High-Speed Conveyor", "logistics", "conveyor", 1, {"steel_plate": 1, "motor_unit": 1}, "logistics_3", 0.25, 6,
    {"travel_ms": 400, "capacity": 4}, "High-speed belt.")
bld("conveyor_underground", "Underground Conveyor Link", "logistics", "conveyor_link", 1, {"steel_plate": 2, "mechanical_gear": 1}, "logistics_3", 0.2, 6,
    {"travel_ms": 600, "capacity": 4, "max_span": 5}, "Pairs with the next link ahead (up to 5 cells) and carries items under whatever is between.")
bld("conveyor_ramp", "Conveyor Ramp", "logistics", "conveyor", 1, {"refined_alloy": 1, "steel_plate": 1}, "logistics_3", 0.15, 6,
    {"travel_ms": 900, "capacity": 3, "ramp": True}, "Sloped belt section (height is visual in this phase).")
bld("inserter_basic", "Basic Inserter", "logistics", "inserter", 1, {"refined_alloy": 1, "mechanical_gear": 1}, "logistics_1", 0.6, 6,
    {"swing_ms": 1200, "reach": 1, "stack": 1}, "Takes from behind, drops in front.")
bld("inserter_fast", "Fast Inserter", "logistics", "inserter", 1, {"motor_unit": 1, "electronic_circuit": 1}, "logistics_3", 1.0, 6,
    {"swing_ms": 600, "reach": 1, "stack": 1}, "Quick swing.")
bld("inserter_long", "Long-Reach Inserter", "logistics", "inserter", 1, {"motor_unit": 1, "steel_plate": 1}, "logistics_3", 0.9, 6,
    {"swing_ms": 1500, "reach": 2, "stack": 1}, "Reaches two cells.")
bld("inserter_filter", "Filter Inserter", "logistics", "inserter", 1, {"electronic_circuit": 2, "motor_unit": 1}, "logistics_3", 0.8, 6,
    {"swing_ms": 1000, "reach": 1, "stack": 1, "filtered": True}, "Moves only the chosen item.")
bld("splitter", "Splitter", "logistics", "flow", 1, {"steel_plate": 1, "mechanical_gear": 2}, "logistics_2", 0.2, 6,
    {"flow": "splitter"}, "Splits the input left and right in turn (round-robin, skips a blocked side).")
bld("merger", "Merger", "logistics", "flow", 1, {"steel_plate": 1, "mechanical_gear": 1}, "logistics_2", 0.2, 6,
    {"flow": "merger"}, "Joins belts from the back and sides into one forward belt.")
bld("item_sorter", "Item Sorter", "logistics", "flow", 1, {"steel_plate": 1, "electronic_circuit": 1}, "logistics_2", 0.3, 6,
    {"flow": "sorter"}, "Matching items (item or category) go left, everything else goes forward.")
bld("priority_junction", "Priority Junction", "logistics", "flow", 1, {"steel_plate": 1, "electronic_circuit": 1}, "logistics_3", 0.2, 6,
    {"flow": "priority"}, "Forward first; left, then right only when forward is blocked.")
bld("overflow_outlet", "Overflow Outlet", "logistics", "flow", 1, {"steel_plate": 1, "mechanical_gear": 1}, "logistics_3", 0.2, 6,
    {"flow": "overflow"}, "Forward; surplus goes right when forward is full.")
bld("logistics_gate", "Logistics Gate", "logistics", "flow", 1, {"steel_plate": 1, "electronic_circuit": 1}, "logistics_3", 0.2, 6,
    {"flow": "gate"}, "Passes items forward while open (manual, or while the storage ahead is below its threshold).")

# Storage (slots x item stacks)
bld("industrial_storage", "Industrial Storage", "storage", "storage", 2, {"steel_plate": 2, "refined_alloy": 2}, "logistics_2", 0, 9,
    {"slots": 16}, "Large general storage.")
bld("ore_silo", "Ore Silo", "storage", "storage", 2, {"steel_plate": 2, "basalt_core": 2}, "logistics_2", 0, 9,
    {"slots": 24, "allow_categories": ["raw_mineral"]}, "Ore and mineral store.")
bld("bio_storage", "Biological Storage", "storage", "storage", 2, {"steel_plate": 1, "bio_polymer": 2}, "bio_tech_1", 0, 9,
    {"slots": 16, "allow_categories": ["botanical", "xenobiology"]}, "Plant and creature materials.")
bld("component_warehouse", "Component Warehouse", "storage", "storage", 2, {"steel_plate": 3, "mechanical_gear": 2}, "logistics_3", 0, 9,
    {"slots": 20, "allow_categories": ["industrial", "processed"]}, "Produced parts.")
bld("logistics_container", "Logistics Container", "storage", "storage", 1, {"steel_plate": 1, "transport_container": 1}, "logistics_3", 0, 9,
    {"slots": 8, "transfer_point": True}, "Pick-up/drop point for drones and the cargo lift.")

# Power: generators (fuel J per item), nodes (link range m), battery, controller
bld("biofuel_generator", "Bio-Fuel Generator", "power", "generator", 2, {"refined_alloy": 3, "battery": 1, "mechanical_gear": 1}, "power_1", 0, 1,
    {"gen_kw": 20, "fuel": {"bio_fuel_cell": 600000, "industrial_fuel": 1500000}, "fuel_slots": 10, "link_m": 3.0},
    "Burns Bio-Fuel Cells or Industrial Fuel.")
bld("crystal_generator", "Crystal Energy Generator", "power", "generator", 2, {"steel_plate": 2, "electronic_circuit": 1, "cavern_prism": 2}, "power_2", 0, 1,
    {"gen_kw": 30, "fuel": {"crystal_fragment": 400000, "cave_crystal_dust": 250000, "deep_cavern_prism": 900000}, "fuel_slots": 10, "link_m": 3.0},
    "Discharges crystal into the network.")
bld("geothermal_generator", "Geothermal Generator", "power", "generator", 2, {"steel_plate": 4, "motor_unit": 1, "thermal_crystal": 2}, "deep_mining", 0, 1,
    {"gen_kw": 40, "fuel": {}, "ambient": "geothermal", "only_layer": "underground_l4", "link_m": 3.0},
    "Taps the heat of the Abyssal Mineral Depths (L-4 only). No fuel.", True)
bld("advanced_power_core", "Advanced Power Core", "power", "generator", 3, {"advanced_composite": 2, "crystal_processor": 1, "energy_capacitor": 2}, "power_3", 0, 1,
    {"gen_kw": 80, "fuel": {"energy_capacitor": 6000000, "industrial_fuel": 1500000}, "fuel_slots": 6, "link_m": 4.0},
    "High-output core. Burns capacitors or fuel.")
bld("solar_collector", "Solar Collector", "power", "generator", 2, {"reinforced_glass": 2, "copper_conductor": 2}, "power_2", 0, 1,
    {"gen_kw": 12, "fuel": {}, "ambient": "light", "link_m": 3.0},
    "Output follows the light: the night moon gives a quarter, caverns none. Weather arrives in Phase 4N.", False)
bld("power_cable", "Power Cable", "power", "power_node", 1, {"copper_conductor": 1}, "power_1", 0, 9,
    {"link_m": 1.6}, "Links to cables, poles and buildings in the next cell.")
bld("power_pole", "Power Pole", "power", "power_node", 1, {"copper_conductor": 2, "alien_wood": 1}, "power_1", 0, 9,
    {"link_m": 6.0}, "Links buildings and nodes within 6 m.")
bld("power_relay", "Power Relay", "power", "power_node", 1, {"copper_conductor": 3, "steel_plate": 1}, "power_2", 0, 9,
    {"link_m": 12.0}, "Long link (12 m).")
bld("power_junction", "Power Junction", "power", "power_node", 1, {"copper_conductor": 2, "electronic_circuit": 1}, "power_2", 0, 9,
    {"link_m": 4.0}, "Hub for many short links.")
bld("power_controller", "Power Controller", "power", "power_controller", 1, {"electronic_circuit": 2, "copper_conductor": 2}, "power_2", 0, 9,
    {"link_m": 3.0}, "Keeps a battery reserve for the top priorities (life support, medical, air, habitats).")
bld("industrial_battery", "Industrial Battery", "power", "battery", 1, {"battery": 3, "copper_conductor": 2}, "power_1", 0, 9,
    {"capacity_j": 2000000, "charge_kw": 20, "discharge_kw": 30, "link_m": 1.6}, "Stores surplus power and covers deficits.")

# Transport
bld("cargo_drone_station", "Cargo Drone Station", "transport", "drone_station", 2, {"steel_plate": 2, "electronic_circuit": 1, "transport_container": 1}, "robotics_1", 4, 7,
    {"slots": 12, "docks": 1}, "Home and loading point of one cargo drone. Charges it while powered.", False)
bld("drone_charging_pad", "Drone Charging Pad", "transport", "drone_pad", 1, {"copper_conductor": 2, "steel_plate": 1}, "robotics_1", 3, 7,
    {"charge_kw": 6}, "Doubles charging for drones docked at a station within 4 m.", False)
bld("logistics_landing_platform", "Logistics Landing Platform", "transport", "drone_station", 2, {"steel_plate": 2, "transport_container": 1}, "robotics_1", 0, 7,
    {"slots": 12, "docks": 0}, "Destination-only drone platform.", False)
bld("cargo_drone_depot", "Cargo Drone Depot", "transport", "drone_station", 3, {"steel_plate": 4, "drone_component": 1, "transport_container": 2}, "robotics_2", 8, 7,
    {"slots": 20, "docks": 3}, "Home for up to three drones.", False)
bld("cargo_lift", "Cargo Lift", "transport", "lift", 2, {"steel_plate": 4, "motor_unit": 2, "transport_container": 1}, "deep_mining", 15, 7,
    {"slots": 12, "capacity": 20, "layer_ms": 15000, "energy_j_per_item_layer": 2000}, "Sends containers up or down to another Cargo Lift.")
bld("underground_transfer_station", "Underground Transfer Station", "transport", "lift", 2, {"steel_plate": 3, "motor_unit": 1, "electronic_circuit": 1}, "robotics_2", 10, 7,
    {"slots": 16, "capacity": 30, "layer_ms": 12000, "energy_j_per_item_layer": 1500}, "Faster automated transfer between layers.")
bld("layer_logistics_container", "Layer Logistics Container", "transport", "storage", 1, {"steel_plate": 1, "transport_container": 2}, "deep_mining", 0, 9,
    {"slots": 10, "transfer_point": True}, "Collection crate beside a lift.")

# Research
bld("research_station", "Research Station", "research", "research", 2, {"refined_alloy": 2, "alien_wood": 4, "battery": 1}, "", 5, 4,
    {"slots": 8}, "Turns materials and time into technology.", False)

CATEGORIES = ["basic", "storage", "power", "logistics", "production", "companion", "underground", "transport", "research"]

# --- Research DAG ------------------------------------------------------------------------------
# id, name, category, deps, cost, seconds, milestone, description
RESEARCH = [
    ("logistics_1", "Logistics I", "logistics", [], {"refined_alloy": 2, "alien_wood": 4}, 45, "",
     "Basic Conveyor and Basic Inserter."),
    ("power_1", "Power I", "power", [], {"refined_alloy": 2, "battery": 2}, 45, "",
     "Bio-Fuel Generator, Power Cable, Power Pole, Industrial Battery."),
    ("logistics_2", "Logistics II", "logistics", ["logistics_1"], {"steel_plate": 2, "mechanical_gear": 2}, 60, "",
     "Splitter, Merger, Item Sorter, Reinforced Conveyor, Industrial Storage, Ore Silo."),
    ("bio_tech_1", "Bio Technology I", "bio", ["power_1"], {"bio_filament": 2, "lumina_sap": 2, "steel_plate": 1}, 60, "",
     "Bio Polymer Processor, Industrial Refinery, Biological Storage."),
    ("industry_2", "Industrial Production II", "industry", ["logistics_1", "power_1"], {"steel_plate": 3, "copper_conductor": 2}, 75, "",
     "Circuit Fabricator, Composite Fabricator."),
    ("power_2", "Power II", "power", ["power_1", "industry_2"], {"electronic_circuit": 2, "energy_capacitor": 1}, 90, "",
     "Crystal Generator, Solar Collector, Power Relay, Power Junction, Power Controller."),
    ("logistics_3", "Logistics III", "logistics", ["logistics_2", "industry_2"], {"electronic_circuit": 2, "motor_unit": 1}, 90, "",
     "High-Speed Conveyor, Underground Conveyor Link, Ramp, Fast/Long/Filter Inserters, Priority Junction, Overflow Outlet, Gate, Component Warehouse, Logistics Container."),
    ("robotics_1", "Robotics I", "robotics", ["logistics_2", "industry_2"], {"motor_unit": 2, "electronic_circuit": 2}, 90, "",
     "Cargo Drone Station, Drone Charging Pad, Landing Platform, Light Cargo Drone."),
    ("industry_3", "Industrial Production III", "industry", ["industry_2", "robotics_1"], {"motor_unit": 2, "advanced_composite": 1, "electronic_circuit": 2}, 120, "",
     "Advanced Assembler."),
    ("robotics_2", "Robotics II", "robotics", ["robotics_1", "logistics_3", "industry_3"], {"drone_component": 2, "crystal_processor": 1}, 120, "",
     "Industrial Cargo Drone, Cargo Drone Depot, Underground Transfer Station."),
    ("deep_mining", "Deep Mining Logistics", "deep_mining", ["robotics_1"], {"steel_plate": 4, "motor_unit": 2}, 120, "reached_l4",
     "Cargo Lift, Layer Logistics Container, Geothermal Generator."),
    ("power_3", "Power III", "power", ["power_2", "industry_3"], {"advanced_composite": 2, "crystal_processor": 1}, 150, "",
     "Advanced Power Core."),
    ("robotics_3", "Robotics III", "robotics", ["robotics_2"], {"drone_component": 3, "energy_capacitor": 2}, 150, "",
     "Heavy Transport Drone."),
    ("ancient_tech", "Ancient Technology", "ancient", ["industry_3"], {"crystal_processor": 2, "advanced_composite": 2}, 180, "aethron_defeated",
     "Ancient Technology Fabricator and the Ancient Tech Module. Needs the Ancient Technology Core recovered from Aethron (kept, not spent)."),
]

TUNING = OrderedDict([
    ("sim_step_ms", 100), ("max_steps_per_tick", 40),
    ("light_surface", 0.25), ("light_underground", 0.0), ("light_spore_moon", 1.0),
    ("power_offline_below", 0.05), ("battery_reserve_fraction", 0.2),
    ("legacy_power_unit_kw", 8), ("legacy_power_unit_j_per_ms", 8),
    ("drone_stats", OrderedDict([
        ("light_cargo_drone", {"tier": 1, "name": "Light Cargo Drone", "capacity": 10, "speed_mps": 6.0, "energy_j": 300000, "j_per_m": 900, "range_m": 160, "charge_kw": 6, "load_ms": 2000}),
        ("industrial_cargo_drone", {"tier": 2, "name": "Industrial Cargo Drone", "capacity": 24, "speed_mps": 8.0, "energy_j": 700000, "j_per_m": 1400, "range_m": 260, "charge_kw": 10, "load_ms": 2500}),
        ("heavy_transport_drone", {"tier": 3, "name": "Heavy Transport Drone", "capacity": 48, "speed_mps": 6.5, "energy_j": 1600000, "j_per_m": 2600, "range_m": 320, "charge_kw": 16, "load_ms": 3000}),
    ])),
    ("drone_emergency_ms", 20000),
    ("inserter_pick_ms_fraction", 0.4),
])


def main():
    c = json.load(open(CONTENT), object_pairs_hook=OrderedDict)
    have = {i["id"] for i in c["items"]}
    for iid, name, stack, _r, _d in ITEMS:
        if iid not in have:
            c["items"].append(OrderedDict([("id", iid), ("name", name), ("kind", "resource"), ("max_stack", stack)]))
    with open(CONTENT, "w") as f:
        json.dump(c, f, indent=2, ensure_ascii=False)
        f.write("\n")
    all_items = {i["id"] for i in c["items"]}

    r = json.load(open(RES), object_pairs_hook=OrderedDict)
    rid = {e["item_id"] for e in r["resources"]}
    for iid, name, stack, rarity, desc in ITEMS:
        if iid in rid:
            continue
        tags = ["industrial", "processed"] + (["drone"] if "drone" in iid else [])
        r["resources"].append(OrderedDict([
            ("item_id", iid), ("display_name", name), ("description", desc), ("category", "industrial"),
            ("rarity", rarity), ("max_stack", stack), ("icon_path", ICON % iid), ("source", "Industrial production (Phase 4M)"),
            ("biome", ["base_outpost"]), ("required_tool", "none"), ("required_tool_tier", 0), ("harvest_time", 0),
            ("harvest_quantity", 1), ("regeneration_rule", OrderedDict([("enabled", False), ("respawn_ms", 0)])),
            ("crafting_tags", tags)]))
    with open(RES, "w") as f:
        json.dump(r, f, indent=2, ensure_ascii=False)
        f.write("\n")

    recipes = []
    for rid_, machines, ins, outs, ms, research in RECIPES:
        for k in list(ins) + list(outs):
            assert k in all_items, (rid_, k)
        for m in machines:
            assert m in B, (rid_, m)
        recipes.append(OrderedDict([("id", rid_), ("machines", machines), ("inputs", ins), ("outputs", outs),
                                    ("ms", ms), ("research", research)]))
    for bid, b in B.items():
        for k in b["cost"]:
            assert k in all_items, (bid, k)
        if b["research"]:
            assert b["research"] in [x[0] for x in RESEARCH], (bid, b["research"])
        for f in b.get("fuel", {}):
            assert f in all_items, (bid, f)
    research = []
    for nid, name, cat, deps, cost, secs, ms, desc in RESEARCH:
        for k in cost:
            assert k in all_items, (nid, k)
        unlocks = [bid for bid, b in B.items() if b["research"] == nid]
        recs = [x[0] for x in RECIPES if x[5] == nid]
        research.append(OrderedDict([("id", nid), ("name", name), ("category", cat), ("deps", deps), ("cost", cost),
                                     ("ms", secs * 1000), ("milestone", ms), ("unlocks_buildings", unlocks),
                                     ("unlocks_recipes", recs), ("description", desc)]))
    out = OrderedDict([("version", 1), ("_note", "Generated by tools/data/make_industry_4m.py. Do not edit by hand."),
                       ("categories", CATEGORIES), ("buildings", B), ("recipes", recipes),
                       ("research", research), ("tuning", TUNING)])
    with open(OUT, "w") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("industry_4m: %d buildings, %d recipes, %d research nodes, %d items" % (len(B), len(recipes), len(research), len(ITEMS)))


if __name__ == "__main__":
    main()
