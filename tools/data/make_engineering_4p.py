#!/usr/bin/env python3
"""Phase 4P Advanced Engineering & Spaceship Construction data generator (idempotent).

Writes data/definitions/engineering_4p.json (construction modules, vertical logistics,
advanced energy, cargo network buildings, aerospace recipes, research branches, vehicle
upgrades, modular spaceship rooms & external components, readiness rules) and idempotently
appends the 12 Phase 4P aerospace resources to content_1b.json and resources_4j.json.

Run from the project root:  python tools/data/make_engineering_4p.py
"""
import json
from collections import OrderedDict

CONTENT = "data/definitions/content_1b.json"
RES = "data/definitions/resources_4j.json"
IND = "data/definitions/industry_4m.json"
OUT = "data/definitions/engineering_4p.json"
ICON = "res://assets/sprites/engineering_4p/icon_%s.png"

# --- 12 Advanced Industrial / Aerospace Resources (Section 10.1) --------------------------
ITEMS = [
    ("aerospace_alloy", "Aerospace Alloy", 8, "rare",
     "Lightweight titanium-crystal alloy forged for structural hulls and high-stress frames."),
    ("reinforced_hull_plate", "Reinforced Hull Plate", 6, "rare",
     "Multi-layered armored plating rated for atmospheric re-entry and orbital debris."),
    ("thermal_ceramic", "Thermal Ceramic", 10, "uncommon",
     "Heat-dissipating sintered ceramic tile for thrusters, reactors and radiators."),
    ("precision_circuit", "Precision Circuit", 8, "epic",
     "Micro-etched crystal logic board for navigation, drones and ship avionics."),
    ("navigation_matrix", "Navigation Matrix", 3, "epic",
     "Tri-axis astrogation core capable of charting interplanetary transfer orbits."),
    ("reactor_core_assembly", "Reactor Core Assembly", 2, "legendary",
     "Contained crystal-fusion core delivering sustained megawatt shipboard power."),
    ("thruster_assembly", "Thruster Assembly", 3, "epic",
     "Gimbaled main propulsion bell with thermal lining and magnetic nozzle."),
    ("oxygen_membrane", "Oxygen Membrane", 8, "rare",
     "Semi-permeable bio-polymer membrane for closed-loop ship life support."),
    ("fuel_catalyst", "Fuel Catalyst", 10, "rare",
     "High-energy catalyst compound that stabilizes cryogenic propellant burn."),
    ("radiation_shield", "Radiation Shield", 4, "epic",
     "Layered crystal-lead shielding protecting crew and companions in deep space."),
    ("gravity_stabilizer", "Gravity Stabilizer", 3, "legendary",
     "Resonant field dampener that keeps ship decks stable under burn."),
    ("cryogenic_fuel_cell", "Cryogenic Fuel Cell", 6, "epic",
     "Pressurized deep-space propellant cell refined for interplanetary launch."),
]

# --- P1: 12 Multi-Level Construction Modules (Section 2.1) --------------------------------
# id, name, footprint [w, d], height_m, cost, research, role, extra, desc
CONSTRUCTION = [
    ("const_foundation", "Foundation Block", [2.0, 2.0], 0.5,
     {"steel_plate": 2, "basalt_core": 2}, "", "foundation",
     {"ground_only": True, "provides_support": True, "rover_capable": True, "walkable": True, "hp": 120},
     "Solid ground-anchored base that supports multi-level structures above."),
    ("const_metal_floor", "Metal Floor", [2.0, 2.0], 0.2,
     {"steel_plate": 1, "refined_alloy": 1}, "", "floor",
     {"provides_support": True, "walkable": True, "hp": 80},
     "Modular steel decking for ground or supported elevated floors."),
    ("const_reinforced_floor", "Reinforced Floor", [2.0, 2.0], 0.25,
     {"steel_plate": 2, "advanced_composite": 1}, "struct_foundation", "floor",
     {"provides_support": True, "rover_capable": True, "walkable": True, "hp": 150},
     "Heavy-duty reinforced floor rated for vehicles, turrets and tier-3 machines."),
    ("const_pillar", "Structural Pillar", [0.6, 0.6], 2.5,
     {"steel_plate": 2}, "", "pillar",
     {"provides_support": True, "vertical_support": True, "hp": 100},
     "Vertical load-bearing column transferring support up one elevation level (2.5 m)."),
    ("const_beam", "Reinforced Beam", [2.0, 0.5], 0.4,
     {"steel_plate": 1, "mechanical_gear": 1}, "struct_elevated", "beam",
     {"provides_support": True, "span_m": 4.5, "hp": 90},
     "Horizontal girder extending structural support laterally across 4.5 m."),
    ("const_platform", "Elevated Platform", [2.0, 2.0], 0.25,
     {"steel_plate": 2, "refined_alloy": 1}, "struct_elevated", "platform",
     {"min_elevation": 1, "provides_support": True, "walkable": True, "rover_capable": True, "under_passable": True, "hp": 100},
     "Elevated industrial deck at levels 1-3 with clear headroom underneath."),
    ("const_stair", "Industrial Stair", [1.6, 2.6], 2.5,
     {"steel_plate": 2, "treated_timber": 1}, "", "stair",
     {"connects_up": True, "walkable": True, "hp": 80},
     "Walkable industrial stairway connecting one elevation level to the next."),
    ("const_ramp", "Industrial Ramp", [2.2, 3.6], 2.5,
     {"steel_plate": 3, "basalt_core": 2}, "struct_elevated", "ramp",
     {"connects_up": True, "walkable": True, "rover_capable": True, "hp": 120},
     "Wide sloped ramp allowing both explorers and the Rover to climb levels."),
    ("const_walkway", "Walkway", [1.2, 2.0], 0.2,
     {"steel_plate": 1}, "", "walkway",
     {"provides_support": True, "walkable": True, "under_passable": True, "hp": 60},
     "Compact elevated catwalk for fast inspection across factory floors."),
    ("const_bridge", "Modular Bridge", [2.2, 4.0], 0.25,
     {"steel_plate": 3, "aerospace_alloy": 1}, "struct_modular", "bridge",
     {"provides_support": True, "walkable": True, "rover_capable": True, "under_passable": True, "span_m": 4.5, "hp": 140},
     "Long-span vehicle-rated bridge spanning gaps, roads or lower factory lanes."),
    ("const_railing", "Safety Railing", [2.0, 0.25], 1.0,
     {"refined_alloy": 1}, "", "railing",
     {"walkable": False, "hp": 40},
     "Edge guardrail keeping explorers safe along elevated catwalks and platforms."),
    ("const_hatch", "Platform Hatch", [1.6, 1.6], 0.25,
     {"steel_plate": 2, "mechanical_gear": 1}, "struct_elevated", "hatch",
     {"min_elevation": 1, "provides_support": True, "walkable": True, "interactive": True, "hp": 80},
     "Toggleable floor access hatch ([E] open/close) between construction levels."),
]

# --- P3/P4/P5/P7: New Industrial / Engineering Buildings ----------------------------------
BUILDINGS = OrderedDict()


def bld(bid, name, category, kind, cells, cost, research="", power_kw=0.0, priority=5, extra=None, desc="", underground=True):
    d = OrderedDict([
        ("name", name), ("category", category), ("kind", kind),
        ("footprint", [round(cells - 0.16, 2), round(cells - 0.16, 2)]),
        ("cells", cells), ("grid", True), ("cost", cost), ("research", research),
        ("power_kw", power_kw), ("priority", priority),
        ("underground_allowed", underground), ("industrial", True), ("description", desc),
    ])
    if extra:
        d.update(extra)
    BUILDINGS[bid] = d


# P3: Vertical Logistics
bld("conveyor_ramp_down", "Conveyor Ramp Down", "logistics", "conveyor", 1,
    {"refined_alloy": 1, "steel_plate": 1}, "log_vertical", 0.15, 6,
    {"travel_ms": 900, "capacity": 3, "ramp": True, "port_dz": -1},
    "Sloped belt stepping items down one construction elevation level.")
bld("conveyor_elevated", "Elevated Conveyor", "logistics", "conveyor", 1,
    {"steel_plate": 1, "mechanical_gear": 1}, "log_vertical", 0.15, 6,
    {"travel_ms": 600, "capacity": 4, "elevated_capable": True},
    "Reinforced belt engineered for multi-level overhead routing.")
bld("conveyor_covered", "Covered Conveyor", "logistics", "conveyor", 1,
    {"steel_plate": 1, "reinforced_glass": 1}, "log_vertical", 0.2, 6,
    {"travel_ms": 500, "capacity": 4, "weather_shielded": True, "elevated_capable": True},
    "Enclosed weatherproof high-speed conveyor for exposed elevated runs.")
bld("vertical_item_lift", "Vertical Item Lift", "logistics", "item_lift", 1,
    {"steel_plate": 2, "motor_unit": 1, "mechanical_gear": 2}, "log_vertical", 2.0, 6,
    {"transfer_ms": 1200, "buffer_slots": 4, "direction": "up"},
    "Elevates or lowers items between construction levels 0-3 at the same grid cell.")

# P4: Advanced Energy Network
bld("crystal_resonance_gen", "Crystal Resonance Generator", "power", "generator", 2,
    {"aerospace_alloy": 2, "crystal_processor": 2, "thermal_ceramic": 2}, "energy_reactor", 0.0, 1,
    {"output_kw": 60.0, "link_m": 5.0, "fuel": {"cavern_prism": 1200000, "crystal_fragment": 500000}, "slots": 10},
    "High-output crystal resonance generator (60 kW) with deep-crystal fuel efficiency.")
bld("small_battery_bank", "Small Battery Bank", "power", "battery", 1,
    {"steel_plate": 1, "battery": 2, "copper_conductor": 2}, "energy_storage", 0.0, 2,
    {"capacity_j": 1000000, "charge_kw": 12.0, "discharge_kw": 18.0, "link_m": 2.4},
    "Compact 1 MJ battery cell for local sub-networks.")
bld("industrial_battery_bank", "Industrial Battery Bank", "power", "battery", 2,
    {"steel_plate": 3, "energy_capacitor": 2, "copper_conductor": 3}, "energy_storage", 0.0, 2,
    {"capacity_j": 5000000, "charge_kw": 35.0, "discharge_kw": 50.0, "link_m": 3.5},
    "Heavy 5 MJ grid storage bank with rapid charge and discharge.")
bld("high_cap_energy_cell", "High-Capacity Energy Cell", "power", "battery", 2,
    {"aerospace_alloy": 2, "energy_capacitor": 3, "thermal_ceramic": 2}, "energy_reactor", 0.0, 2,
    {"capacity_j": 10000000, "charge_kw": 60.0, "discharge_kw": 80.0, "link_m": 4.0},
    "10 MJ aerospace-grade capacitor bank supporting large factories and shipyards.")
bld("power_distributor", "Power Distributor", "power", "power_node", 1,
    {"steel_plate": 2, "copper_conductor": 3, "electronic_circuit": 1}, "energy_storage", 0.0, 2,
    {"link_m": 14.0},
    "Long-range 14 m power distribution hub linking multi-level factory wings.")
bld("priority_controller", "Priority Controller", "power", "power_controller", 1,
    {"steel_plate": 1, "precision_circuit": 1}, "energy_storage", 0.0, 2,
    {"link_m": 5.0, "reserve_pct": 30, "priority_cutoff": 4},
    "Configurable priority governor reserving battery capacity for critical systems.")
bld("emergency_backup_unit", "Emergency Backup Unit", "power", "battery", 2,
    {"steel_plate": 2, "energy_capacitor": 1, "fuel_catalyst": 1}, "energy_storage", 0.0, 1,
    {"capacity_j": 3000000, "charge_kw": 15.0, "discharge_kw": 45.0, "link_m": 4.0, "emergency_only": True},
    "Standby 3 MJ backup cell that discharges automatically during grid shortages.")
bld("power_switch", "Power Switch", "power", "power_switch", 1,
    {"steel_plate": 1, "copper_conductor": 2}, "power_1", 0.0, 2,
    {"link_m": 6.0},
    "Toggleable grid breaker ([C] or Power tab) that isolates or bridges two networks.")

# P5: Advanced Cargo Network
bld("remote_cargo_depot", "Remote Cargo Depot", "transport", "drone_station", 2,
    {"steel_plate": 3, "electronic_circuit": 2, "transport_container": 2}, "log_cross_layer", 5.0, 7,
    {"docks": 2, "slots": 16, "remote_depot": True},
    "Forward logistics depot with 2 docks and 16 slots for outpost supply lines.")
bld("logistics_dispatch", "Logistics Dispatch Terminal", "transport", "drone_station", 2,
    {"steel_plate": 3, "precision_circuit": 1, "motor_unit": 1}, "log_distribution", 6.0, 4,
    {"docks": 2, "slots": 16, "dispatch_hub": True},
    "Coordinates cross-layer drone routes, min/max stock targets and priority deliveries.")
bld("surface_transfer_hub", "Surface Transfer Hub", "transport", "lift", 2,
    {"steel_plate": 4, "motor_unit": 2, "electronic_circuit": 2}, "log_cross_layer", 12.0, 7,
    {"time_per_layer_ms": 10000, "batch": 24, "slots": 20, "hub_role": "surface"},
    "High-capacity surface cargo transfer hub linking surface drones to underground lifts.", underground=False)
bld("underground_transfer_hub", "Underground Transfer Hub", "transport", "lift", 2,
    {"steel_plate": 4, "motor_unit": 2, "electronic_circuit": 2}, "log_cross_layer", 10.0, 7,
    {"time_per_layer_ms": 10000, "batch": 24, "slots": 20, "hub_role": "underground"},
    "Subterranean cargo hub receiving cross-layer deliveries on L-1 through L-5.")
bld("cross_layer_dock", "Cross-Layer Cargo Dock", "transport", "lift", 2,
    {"aerospace_alloy": 2, "precision_circuit": 1, "motor_unit": 2}, "log_distribution", 14.0, 7,
    {"time_per_layer_ms": 8000, "batch": 32, "slots": 24, "drone_dock_bridge": True},
    "Express cross-layer dock allowing automated cargo transfers between surface and deep strata.")

# P7: Vehicle Workshop
bld("vehicle_workshop", "Vehicle Workshop", "transport", "vehicle_workshop", 2,
    {"steel_plate": 4, "mechanical_gear": 3, "electronic_circuit": 2}, "veh_workshop", 6.0, 5,
    {"service_radius_m": 10.0},
    "Outpost bay for repairing, recharging and installing upgrades on Rover and Survey Drone.", underground=False)

# --- P9: Aerospace & Advanced Recipes (run on existing Tier 2-3 machines) -----------------
RECIPES = [
    ("make_aerospace_alloy", ["industrial_smelter", "composite_fabricator"],
     {"steel_plate": 2, "advanced_composite": 1, "crystal_fragment": 2}, {"aerospace_alloy": 1}, 12000, "struct_hull"),
    ("make_hull_plate", ["composite_fabricator", "advanced_assembler"],
     {"aerospace_alloy": 2, "steel_plate": 2}, {"reinforced_hull_plate": 1}, 14000, "aero_hull"),
    ("make_thermal_ceramic", ["industrial_smelter", "industrial_refinery"],
     {"basalt_core": 2, "cave_crystal_dust": 2}, {"thermal_ceramic": 2}, 9000, "struct_hull"),
    ("make_precision_circuit", ["circuit_fabricator"],
     {"electronic_circuit": 2, "crystal_processor": 1, "copper_conductor": 2}, {"precision_circuit": 1}, 14000, "log_distribution"),
    ("make_nav_matrix", ["advanced_assembler", "ancient_tech_fabricator"],
     {"precision_circuit": 2, "crystal_processor": 1, "reinforced_glass": 2}, {"navigation_matrix": 1}, 20000, "aero_navigation"),
    ("make_reactor_core", ["advanced_assembler", "ancient_tech_fabricator"],
     {"aerospace_alloy": 2, "energy_capacitor": 2, "thermal_ceramic": 2, "crystal_processor": 1}, {"reactor_core_assembly": 1}, 24000, "aero_reactor"),
    ("make_thruster_assembly", ["advanced_assembler"],
     {"aerospace_alloy": 2, "thermal_ceramic": 2, "motor_unit": 2}, {"thruster_assembly": 1}, 18000, "aero_thrusters"),
    ("make_oxygen_membrane", ["bio_polymer_processor", "composite_fabricator"],
     {"bio_polymer": 2, "reinforced_glass": 1, "lumina_sap": 2}, {"oxygen_membrane": 2}, 10000, "aero_life_support"),
    ("make_fuel_catalyst", ["industrial_refinery"],
     {"industrial_fuel": 2, "cave_crystal_dust": 2}, {"fuel_catalyst": 2}, 10000, "aero_thrusters"),
    ("make_radiation_shield", ["composite_fabricator", "advanced_assembler"],
     {"reinforced_hull_plate": 1, "thermal_ceramic": 2, "cavern_prism": 1}, {"radiation_shield": 1}, 16000, "aero_life_support"),
    ("make_gravity_stabilizer", ["ancient_tech_fabricator", "advanced_assembler"],
     {"precision_circuit": 2, "aerospace_alloy": 2, "energy_capacitor": 1}, {"gravity_stabilizer": 1}, 22000, "aero_interplanetary"),
    ("make_cryo_fuel_cell", ["industrial_refinery", "advanced_assembler"],
     {"industrial_fuel": 2, "fuel_catalyst": 1, "energy_capacitor": 1}, {"cryogenic_fuel_cell": 1}, 14000, "aero_thrusters"),
]

# --- P9: 5 Engineering & Aerospace Research Branches (Section 10.2) -----------------------
# id, name, category, deps, cost, seconds, milestone, desc
RESEARCH = [
    # Structural Engineering
    ("struct_foundation", "Advanced Foundation", "structural", ["logistics_1"],
     {"steel_plate": 3, "basalt_core": 4}, 45, "",
     "Heavy reinforced foundations and floors rated for vehicles and tier-3 machinery."),
    ("struct_elevated", "Elevated Platforms", "structural", ["struct_foundation"],
     {"steel_plate": 4, "mechanical_gear": 2}, 60, "",
     "Multi-level platforms, beams, ramps and hatches up to 3 construction elevations."),
    ("struct_hull", "Reinforced Hull Alloys", "structural", ["struct_elevated", "industry_2"],
     {"steel_plate": 4, "advanced_composite": 2}, 75, "",
     "Aerospace alloy smelting and thermal ceramic sintering."),
    ("struct_modular", "Modular Construction", "structural", ["struct_hull"],
     {"aerospace_alloy": 2, "mechanical_gear": 3}, 90, "",
     "Long-span modular bridges and multi-tier industrial deck engineering."),

    # Logistics Engineering
    ("log_blueprint", "Factory Blueprints", "logistics", ["logistics_2"],
     {"electronic_circuit": 2, "steel_plate": 2}, 60, "",
     "Capture, rotate, mirror and stamp reusable factory layouts up to 16x16."),
    ("log_vertical", "Vertical Logistics", "logistics", ["log_blueprint", "struct_elevated"],
     {"steel_plate": 3, "motor_unit": 2}, 75, "",
     "Elevation-aware conveyor ramps, covered belts and vertical item lifts."),
    ("log_cross_layer", "Cross-Layer Cargo", "logistics", ["log_vertical", "robotics_1"],
     {"motor_unit": 2, "electronic_circuit": 2, "transport_container": 2}, 90, "",
     "Automated drone routes bridging surface outposts and underground layers via transfer hubs."),
    ("log_distribution", "Advanced Distribution", "logistics", ["log_cross_layer", "logistics_3"],
     {"electronic_circuit": 3, "crystal_processor": 1}, 105, "",
     "Precision circuits, logistics dispatch hubs and high-throughput cross-layer docks."),

    # Energy Engineering
    ("energy_solar", "Solar Power Optimization", "energy", ["power_2"],
     {"reinforced_glass": 2, "copper_conductor": 3}, 60, "",
     "Boosts solar collector efficiency (+25%) and weather tracking."),
    ("energy_geothermal", "Geothermal Regulation", "energy", ["power_2", "deep_mining"],
     {"steel_plate": 4, "thermal_ceramic": 2}, 75, "",
     "Thermal controls expanding geothermal reliability and output (+25%)."),
    ("energy_storage", "Industrial Energy Storage", "energy", ["power_2"],
     {"energy_capacitor": 2, "steel_plate": 3}, 75, "",
     "Small & Industrial Battery Banks, Power Distributors, Priority Controllers and Backup Units."),
    ("energy_reactor", "Advanced Resonance Reactor", "energy", ["energy_storage", "power_3", "struct_hull"],
     {"aerospace_alloy": 2, "energy_capacitor": 2, "crystal_processor": 1}, 120, "",
     "Crystal Resonance Generator (60 kW) and 10 MJ High-Capacity Energy Cells."),

    # Vehicle Engineering
    ("veh_workshop", "Rover Workshop", "vehicles", ["industry_2"],
     {"steel_plate": 3, "mechanical_gear": 3, "motor_unit": 1}, 60, "",
     "Unlocks the Vehicle Workshop and chassis, wheel, cargo and battery Rover upgrades."),
    ("veh_drone", "Advanced Drone Systems", "vehicles", ["veh_workshop", "robotics_1"],
     {"electronic_circuit": 2, "drone_component": 1}, 75, "",
     "Extended battery, advanced scanner, cargo carrier and cave navigation for Survey Drone."),
    ("veh_env", "Vehicle Environmental Protection", "vehicles", ["veh_drone", "bio_tech_1"],
     {"bio_polymer": 2, "reinforced_glass": 2, "aerospace_alloy": 1}, 90, "",
     "Protective armor, utility winch, environmental sealing and full terrain mapping."),

    # Aerospace Engineering
    ("aero_hull", "Hull Fabrication", "aerospace", ["struct_modular"],
     {"aerospace_alloy": 3, "thermal_ceramic": 2}, 90, "",
     "Reinforced Hull Plates and Shipyard exterior hull & cargo bay construction."),
    ("aero_thrusters", "Thruster Assembly", "aerospace", ["aero_hull", "industry_3"],
     {"aerospace_alloy": 2, "motor_unit": 2, "thermal_ceramic": 2}, 105, "",
     "Main Thrusters, Maneuvering Thrusters, Fuel Tanks and Cryogenic Fuel Cells."),
    ("aero_life_support", "Orbital Life Support", "aerospace", ["aero_hull", "bio_tech_1"],
     {"bio_polymer": 3, "reinforced_glass": 2, "aerospace_alloy": 1}, 105, "",
     "Oxygen Membranes, Radiation Shields, Life Support Room and Companion Habitat Deck."),
    ("aero_navigation", "Navigation Matrix", "aerospace", ["log_distribution", "aero_hull"],
     {"precision_circuit": 2, "crystal_processor": 1}, 120, "",
     "Navigation Room, Sensor Array, Communication Antenna and astrogation cores."),
    ("aero_reactor", "Space Reactor", "aerospace", ["energy_reactor", "aero_thrusters"],
     {"aerospace_alloy": 2, "energy_capacitor": 2, "thermal_ceramic": 2}, 135, "",
     "Shipboard Power Room, Reactor Core Assembly and Cooling Radiators."),
    ("aero_interplanetary", "Interplanetary Readiness", "aerospace", ["aero_thrusters", "aero_life_support", "aero_navigation", "aero_reactor"],
     {"navigation_matrix": 1, "reactor_core_assembly": 1, "thruster_assembly": 1}, 150, "aethron_defeated",
     "Final integration certification preparing STARLiT for interplanetary departure (Phase 5)."),
]

# --- P7: Vehicle Upgrades (8 Rover + 6 Survey Drone) --------------------------------------
ROVER_UPGRADES = OrderedDict([
    ("reinforced_chassis", OrderedDict([
        ("name", "Reinforced Chassis"), ("slot", "chassis"), ("research", "veh_workshop"),
        ("cost", {"steel_plate": 3, "refined_alloy": 2}), ("hp_bonus", 40), ("mass_kg", 60),
        ("desc", "+40 Rover durability and reduced collision wear.")])),
    ("high_traction_wheels", OrderedDict([
        ("name", "High-Traction Wheels"), ("slot", "wheels"), ("research", "veh_workshop"),
        ("cost", {"steel_plate": 2, "mechanical_gear": 2, "bio_polymer": 2}), ("speed_mult", 1.2), ("accel_mult", 1.25), ("ramp_grip", 1.3),
        ("desc", "+20% top speed, +25% acceleration and steady grip on ramps and bridges.")])),
    ("cargo_rack", OrderedDict([
        ("name", "Cargo Rack"), ("slot", "cargo"), ("research", "veh_workshop"),
        ("cost", {"steel_plate": 2, "transport_container": 2}), ("cargo_slots_bonus", 4),
        ("desc", "Expands Rover cargo hold by +4 slots (2 -> 6 slots).")])),
    ("advanced_battery", OrderedDict([
        ("name", "Advanced Battery"), ("slot", "power"), ("research", "veh_workshop"),
        ("cost", {"energy_capacitor": 1, "copper_conductor": 2}), ("energy_cap_bonus", 100), ("drain_mult", 0.75),
        ("desc", "+100% energy reserve and -25% drive power consumption.")])),
    ("terrain_scanner", OrderedDict([
        ("name", "Terrain Scanner"), ("slot", "sensor"), ("research", "veh_drone"),
        ("cost", {"electronic_circuit": 2, "reinforced_glass": 1}), ("scan_range_m", 18.0),
        ("desc", "Highlights nearby ore veins, thermal vents and hazards within 18 m.")])),
    ("enhanced_headlights", OrderedDict([
        ("name", "Enhanced Headlights"), ("slot", "lights"), ("research", "veh_workshop"),
        ("cost", {"reinforced_glass": 2, "battery": 1}), ("light_range_m", 22.0),
        ("desc", "Wide-beam amber/cyan halogen lamps for deep-night Frontier driving.")])),
    ("utility_winch", OrderedDict([
        ("name", "Utility Winch"), ("slot", "utility"), ("research", "veh_env"),
        ("cost", {"motor_unit": 1, "steel_plate": 2}), ("unstuck_pull", True),
        ("desc", "Self-recovery winch that pulls the Rover cleanly out of steep banks or ruts.")])),
    ("protective_armor", OrderedDict([
        ("name", "Protective Armor"), ("slot", "armor"), ("research", "veh_env"),
        ("cost", {"aerospace_alloy": 2, "thermal_ceramic": 1}), ("hp_bonus", 60), ("dmg_reduction_pm", 400),
        ("desc", "+60 durability and 40% damage reduction against raiders and wildlife.")])),
])

DRONE_UPGRADES = OrderedDict([
    ("extended_battery", OrderedDict([
        ("name", "Extended Battery"), ("slot", "power"), ("research", "veh_drone"),
        ("cost", {"energy_capacitor": 1, "copper_conductor": 1}), ("battery_mult", 1.75), ("range_bonus_m", 35.0),
        ("desc", "+75% flight battery and +35 m operating radius.")])),
    ("advanced_scanner", OrderedDict([
        ("name", "Advanced Scanner"), ("slot", "sensor"), ("research", "veh_drone"),
        ("cost", {"electronic_circuit": 2, "reinforced_glass": 1}), ("scan_radius_bonus_m", 6.0),
        ("desc", "+6 m survey scan radius for faster resource and anomaly detection.")])),
    ("cargo_carrier", OrderedDict([
        ("name", "Cargo Carrier"), ("slot", "cargo"), ("research", "veh_drone"),
        ("cost", {"transport_container": 1, "motor_unit": 1}), ("carry_slots", 2),
        ("desc", "Lightweight ventral clamp carrying 2 sample stacks back to the explorer.")])),
    ("cave_navigation", OrderedDict([
        ("name", "Cave Navigation Module"), ("slot", "nav"), ("research", "veh_drone"),
        ("cost", {"electronic_circuit": 1, "crystal_fragment": 2}), ("cave_flight", True),
        ("desc", "Lidar obstacle avoidance allowing safe scouting inside underground caverns.")])),
    ("env_protection", OrderedDict([
        ("name", "Environmental Protection"), ("slot", "shield"), ("research", "veh_env"),
        ("cost", {"bio_polymer": 2, "thermal_ceramic": 1}), ("weather_immune", True),
        ("desc", "Seals avionics against alien rain, spore storms and deep thermal heat.")])),
    ("mapping_module", OrderedDict([
        ("name", "Mapping Module"), ("slot", "mapping"), ("research", "veh_env"),
        ("cost", {"precision_circuit": 1, "reinforced_glass": 1}), ("reveal_radius_m", 28.0),
        ("desc", "Auto-charts Frontier chunks and underground fog within 28 m of flight path.")])),
])

# --- P8: Modular Spaceship Rooms (11) & External Components (10) (Section 9) --------------
# Slot grid matches the user's modular ship concept diagram:
#   Cockpit at (0, -1) [built-in core]
#   Row 0 (z=0): (-1, 0) bio_lab,      (0, 0) workshop [built-in],  (1, 0) research_lab
#   Row 1 (z=1): (-1, 1) cargo_bay,    (0, 1) power_room,           (1, 1) companion_habitat
#   Row 2 (z=2): (-1, 2) life_support, (0, 2) engine_room,          (1, 2) navigation_room
#   Row 3 (z=3): ( 0, 3) airlock
SHIP_ROOMS = OrderedDict([
    ("cockpit", OrderedDict([
        ("name", "Cockpit"), ("slot", [0, -1]), ("builtin", True), ("research", ""),
        ("cost", {}), ("build_ms", 0), ("mass", 40), ("power_w", -4), ("integrity", 100),
        ("ports", ["S"]), ("role", "star_map"),
        ("desc", "Command bridge housing Star Map, astrogation telemetry and departure controls.")])),
    ("workshop", OrderedDict([
        ("name", "Workshop"), ("slot", [0, 0]), ("builtin", True), ("research", ""),
        ("cost", {}), ("build_ms", 0), ("mass", 50), ("power_w", -6), ("integrity", 100),
        ("ports", ["N", "S", "E", "W"]), ("role", "crafting"),
        ("desc", "Core shipboard fabrication deck (preserves Cargo Locker, Clone Bay & Workbench).")])),
    ("bio_lab", OrderedDict([
        ("name", "Bio Laboratory"), ("slot", [-1, 0]), ("builtin", False), ("research", "aero_life_support"),
        ("cost", {"aerospace_alloy": 2, "bio_polymer": 3, "reinforced_glass": 2}), ("build_ms", 20000),
        ("mass", 45), ("power_w", -8), ("integrity", 90), ("ports", ["E", "S"]), ("role", "bio_lab"),
        ("desc", "Specimen containment, botanical synthesis and xeno-biology research bay.")])),
    ("research_lab", OrderedDict([
        ("name", "Research Laboratory"), ("slot", [1, 0]), ("builtin", False), ("research", "aero_navigation"),
        ("cost", {"aerospace_alloy": 2, "precision_circuit": 2, "reinforced_glass": 2}), ("build_ms", 22000),
        ("mass", 45), ("power_w", -12), ("integrity", 90), ("ports", ["W", "S"]), ("role", "research"),
        ("desc", "Shipboard research lab accelerating aerospace & ancient technology analysis (+25%).")])),
    ("cargo_bay", OrderedDict([
        ("name", "Cargo Bay"), ("slot", [-1, 1]), ("builtin", False), ("research", "aero_hull"),
        ("cost", {"reinforced_hull_plate": 2, "steel_plate": 4, "transport_container": 2}), ("build_ms", 18000),
        ("mass", 65), ("power_w", -4), ("integrity", 120), ("cargo_bonus_slots", 24),
        ("ports", ["N", "E", "S"]), ("role", "cargo"),
        ("desc", "Expanded +24-slot pressurized hold with direct factory drone intake.")])),
    ("power_room", OrderedDict([
        ("name", "Power Room"), ("slot", [0, 1]), ("builtin", False), ("research", "aero_reactor"),
        ("cost", {"reactor_core_assembly": 1, "reinforced_hull_plate": 2, "energy_capacitor": 2}), ("build_ms", 26000),
        ("mass", 80), ("power_w", 120), ("integrity", 130), ("ports", ["N", "S", "E", "W"]), ("role", "power"),
        ("desc", "Main shipboard crystal-fusion reactor supplying +120 kW to all ship modules.")])),
    ("companion_habitat", OrderedDict([
        ("name", "Companion Habitat"), ("slot", [1, 1]), ("builtin", False), ("research", "aero_life_support"),
        ("cost", {"aerospace_alloy": 2, "oxygen_membrane": 2, "bio_polymer": 2}), ("build_ms", 20000),
        ("mass", 50), ("power_w", -8), ("integrity", 100), ("companion_slots", 4),
        ("ports", ["N", "W", "S"]), ("role", "companion"),
        ("desc", "Climate-controlled crew deck supporting up to 4 companions for off-world travel.")])),
    ("life_support", OrderedDict([
        ("name", "Life Support Room"), ("slot", [-1, 2]), ("builtin", False), ("research", "aero_life_support"),
        ("cost", {"oxygen_membrane": 3, "radiation_shield": 1, "aerospace_alloy": 2}), ("build_ms", 22000),
        ("mass", 55), ("power_w", -14), ("integrity", 110), ("life_support_score", 100),
        ("ports", ["N", "E"]), ("role", "life_support"),
        ("desc", "Closed-loop O2 scrubbers, water reclamation and radiation shielding.")])),
    ("engine_room", OrderedDict([
        ("name", "Engine Room"), ("slot", [0, 2]), ("builtin", False), ("research", "aero_thrusters"),
        ("cost", {"thruster_assembly": 2, "reinforced_hull_plate": 2, "thermal_ceramic": 3}), ("build_ms", 28000),
        ("mass", 95), ("power_w", -24), ("integrity", 140), ("thrust_kn", 400),
        ("ports", ["N", "E", "W", "S"]), ("role", "engine"),
        ("desc", "Main interplanetary drive bay distributing propellant to aft thrusters.")])),
    ("navigation_room", OrderedDict([
        ("name", "Navigation Room"), ("slot", [1, 2]), ("builtin", False), ("research", "aero_navigation"),
        ("cost", {"navigation_matrix": 1, "precision_circuit": 2, "aerospace_alloy": 2}), ("build_ms", 24000),
        ("mass", 45), ("power_w", -12), ("integrity", 100), ("nav_score", 100),
        ("ports", ["N", "W"]), ("role", "navigation"),
        ("desc", "Deep-space astrogation suite integrating Guardian Cores and Star Map vectors.")])),
    ("airlock", OrderedDict([
        ("name", "Airlock"), ("slot", [0, 3]), ("builtin", False), ("research", "aero_hull"),
        ("cost", {"reinforced_hull_plate": 1, "steel_plate": 2, "mechanical_gear": 2}), ("build_ms", 14000),
        ("mass", 30), ("power_w", -2), ("integrity", 110), ("ports", ["N"]), ("role", "airlock"),
        ("desc", "Pressurized EVA and cargo docking airlock for hostile planetary surfaces.")])),
])

SHIP_COMPONENTS = OrderedDict([
    ("hull_panels", OrderedDict([
        ("name", "Hull Panels"), ("category", "hull"), ("research", "aero_hull"),
        ("cost", {"aerospace_alloy": 2, "steel_plate": 3}), ("build_ms", 12000),
        ("mass", 40), ("power_w", 0), ("integrity", 80), ("requires_room", "workshop"),
        ("desc", "Streamlined outer hull cladding sealing the expanded ship frame.")])),
    ("reinforced_hull", OrderedDict([
        ("name", "Reinforced Hull"), ("category", "hull"), ("research", "aero_hull"),
        ("cost", {"reinforced_hull_plate": 3, "thermal_ceramic": 2}), ("build_ms", 18000),
        ("mass", 70), ("power_w", 0), ("integrity", 160), ("requires_comp", "hull_panels"),
        ("desc", "Orbital-grade armored superstructure rated for interplanetary flight.")])),
    ("main_thrusters", OrderedDict([
        ("name", "Main Thrusters"), ("category", "propulsion"), ("research", "aero_thrusters"),
        ("cost", {"thruster_assembly": 2, "thermal_ceramic": 2}), ("build_ms", 20000),
        ("mass", 65), ("power_w", -16), ("integrity", 100), ("requires_room", "engine_room"), ("thrust_kn", 500),
        ("desc", "Twin high-impulse orbital escape thrusters mounted aft.")])),
    ("maneuvering_thrusters", OrderedDict([
        ("name", "Maneuvering Thrusters"), ("category", "propulsion"), ("research", "aero_thrusters"),
        ("cost", {"thruster_assembly": 1, "precision_circuit": 1}), ("build_ms", 14000),
        ("mass", 25), ("power_w", -6), ("integrity", 70), ("requires_room", "engine_room"),
        ("desc", "RCS attitude control pods for orbital insertion and landing alignment.")])),
    ("fuel_tank", OrderedDict([
        ("name", "Cryogenic Fuel Tank"), ("category", "fuel"), ("research", "aero_thrusters"),
        ("cost", {"reinforced_hull_plate": 2, "fuel_catalyst": 2}), ("build_ms", 16000),
        ("mass", 50), ("power_w", -4), ("integrity", 90), ("fuel_capacity", 100), ("requires_room", "engine_room"),
        ("desc", "Insulated 100-unit cryogenic tank storing interplanetary launch propellant.")])),
    ("cooling_radiator", OrderedDict([
        ("name", "Cooling Radiator"), ("category", "thermal"), ("research", "aero_reactor"),
        ("cost", {"thermal_ceramic": 3, "copper_conductor": 2}), ("build_ms", 14000),
        ("mass", 30), ("power_w", -4), ("integrity", 80), ("requires_room", "power_room"),
        ("desc", "Deployable radiator fins shedding excess reactor and thruster heat.")])),
    ("sensor_array", OrderedDict([
        ("name", "Deep-Space Sensor Array"), ("category", "navigation"), ("research", "aero_navigation"),
        ("cost", {"precision_circuit": 2, "reinforced_glass": 2}), ("build_ms", 15000),
        ("mass", 20), ("power_w", -8), ("integrity", 70), ("requires_room", "navigation_room"),
        ("desc", "Long-range spectroscopic dish charting planetary atmospheres and hazards.")])),
    ("comm_antenna", OrderedDict([
        ("name", "Communication Antenna"), ("category", "navigation"), ("research", "aero_navigation"),
        ("cost", {"copper_conductor": 3, "precision_circuit": 1}), ("build_ms", 12000),
        ("mass", 15), ("power_w", -4), ("integrity", 65), ("requires_room", "navigation_room"),
        ("desc", "High-gain subspace beacon relaying telemetry and faction trade channels.")])),
    ("landing_gear", OrderedDict([
        ("name", "Heavy Landing Gear"), ("category", "hull"), ("research", "aero_hull"),
        ("cost", {"aerospace_alloy": 2, "mechanical_gear": 3}), ("build_ms", 14000),
        ("mass", 45), ("power_w", 0), ("integrity", 110), ("requires_room", "workshop"),
        ("desc", "Hydraulic shock struts supporting expanded modular ship mass on rough worlds.")])),
    ("docking_port", OrderedDict([
        ("name", "Orbital Docking Port"), ("category", "hull"), ("research", "aero_interplanetary"),
        ("cost", {"reinforced_hull_plate": 1, "gravity_stabilizer": 1}), ("build_ms", 18000),
        ("mass", 35), ("power_w", -6), ("integrity", 100), ("requires_room", "airlock"),
        ("desc", "Universal docking collar with gravity dampener for orbital stations and freighters.")])),
])


def main():
    c = json.load(open(CONTENT), object_pairs_hook=OrderedDict)
    have = {i["id"] for i in c["items"]}
    for iid, name, stack, _r, _d in ITEMS:
        if iid not in have:
            c["items"].append(OrderedDict([("id", iid), ("name", name), ("kind", "resource"), ("max_stack", stack)]))
    with open(CONTENT, "w", encoding="utf-8") as f:
        json.dump(c, f, indent=2, ensure_ascii=False)
        f.write("\n")
    all_items = {i["id"] for i in c["items"]}

    r = json.load(open(RES), object_pairs_hook=OrderedDict)
    rid = {e["item_id"] for e in r["resources"]}
    for iid, name, stack, rarity, desc in ITEMS:
        if iid in rid:
            continue
        r["resources"].append(OrderedDict([
            ("item_id", iid), ("display_name", name), ("description", desc), ("category", "aerospace"),
            ("rarity", rarity), ("max_stack", stack), ("icon_path", ICON % iid),
            ("source", "Advanced Engineering & Aerospace Manufacturing (Phase 4P)"),
            ("biome", ["base_outpost"]), ("required_tool", "none"), ("required_tool_tier", 0),
            ("harvest_time", 0), ("harvest_quantity", 1),
            ("regeneration_rule", OrderedDict([("enabled", False), ("respawn_ms", 0)])),
            ("crafting_tags", ["industrial", "aerospace", "phase4p"]),
        ]))
    with open(RES, "w", encoding="utf-8") as f:
        json.dump(r, f, indent=2, ensure_ascii=False)
        f.write("\n")

    ind4m = json.load(open(IND), object_pairs_hook=OrderedDict)
    known_research = {n["id"] for n in ind4m["research"]} | {x[0] for x in RESEARCH}
    known_machines = {bid for bid, b in ind4m["buildings"].items() if b.get("kind") == "machine"}

    # Validate construction modules
    const_dict = OrderedDict()
    for cid, name, fp, h, cost, res, role, extra, desc in CONSTRUCTION:
        for k in cost:
            assert k in all_items, (cid, k)
        if res:
            assert res in known_research, (cid, res)
        entry = OrderedDict([
            ("id", cid), ("name", name), ("short", name.split()[0]),
            ("category", "construction"), ("construction", True), ("role", role),
            ("footprint", fp), ("height_m", h), ("cost", cost), ("research", res),
            ("grid", True), ("underground_allowed", True), ("description", desc),
        ])
        entry.update(extra)
        const_dict[cid] = entry

    # Validate new buildings
    for bid, b in BUILDINGS.items():
        for k in b["cost"]:
            assert k in all_items, (bid, k)
        if b["research"]:
            assert b["research"] in known_research, (bid, b["research"])
        for fk in b.get("fuel", {}):
            assert fk in all_items, (bid, fk)

    # Validate recipes
    recipes = []
    for rec_id, machines, ins, outs, ms, res in RECIPES:
        for k in list(ins) + list(outs):
            assert k in all_items, (rec_id, k)
        for m in machines:
            assert m in known_machines, (rec_id, m)
        if res:
            assert res in known_research, (rec_id, res)
        recipes.append(OrderedDict([
            ("id", rec_id), ("machines", machines), ("inputs", ins),
            ("outputs", outs), ("ms", ms), ("research", res),
        ]))

    # Validate research DAG (zero cycles across 4M + 4P!)
    research = []
    deps_map = {n["id"]: list(n["deps"]) for n in ind4m["research"]}
    for nid, name, cat, deps, cost, secs, ms, desc in RESEARCH:
        for k in cost:
            assert k in all_items, (nid, k)
        for dep in deps:
            assert dep in known_research, (nid, dep)
        deps_map[nid] = list(deps)
        unlocks_b = [bid for bid, b in BUILDINGS.items() if b["research"] == nid]
        unlocks_c = [cid for cid, cd in const_dict.items() if cd["research"] == nid]
        unlocks_r = [x[0] for x in RECIPES if x[5] == nid]
        research.append(OrderedDict([
            ("id", nid), ("name", name), ("category", cat), ("deps", deps), ("cost", cost),
            ("ms", secs * 1000), ("milestone", ms),
            ("unlocks_buildings", unlocks_b + unlocks_c),
            ("unlocks_recipes", unlocks_r), ("description", desc),
        ]))

    # Cycle check across full 4M + 4P DAG
    vis = {}
    def dfs(u):
        if vis.get(u) == 1:
            raise AssertionError(f"Cycle detected at {u}")
        if vis.get(u) == 2:
            return
        vis[u] = 1
        for v in deps_map.get(u, []):
            dfs(v)
        vis[u] = 2
    for u in deps_map:
        dfs(u)

    # Validate vehicle & ship costs/research
    for tbl in (ROVER_UPGRADES, DRONE_UPGRADES, SHIP_ROOMS, SHIP_COMPONENTS):
        for uid, u in tbl.items():
            for k in u["cost"]:
                assert k in all_items, (uid, k)
            if u.get("research"):
                assert u["research"] in known_research, (uid, u["research"])

    out = OrderedDict([
        ("version", 1),
        ("_note", "Generated by tools/data/make_engineering_4p.py. Do not edit by hand."),
        ("elevation_step_m", 2.5),
        ("max_elevation", 3),
        ("construction", const_dict),
        ("buildings", BUILDINGS),
        ("recipes", recipes),
        ("research", research),
        ("rover_upgrades", ROVER_UPGRADES),
        ("drone_upgrades", DRONE_UPGRADES),
        ("ship_rooms", SHIP_ROOMS),
        ("ship_components", SHIP_COMPONENTS),
    ])
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(
        f"engineering_4p: {len(ITEMS)} items, {len(const_dict)} construction, "
        f"{len(BUILDINGS)} buildings, {len(recipes)} recipes, {len(research)} research, "
        f"{len(ROVER_UPGRADES)} rover + {len(DRONE_UPGRADES)} drone upgrades, "
        f"{len(SHIP_ROOMS)} ship rooms + {len(SHIP_COMPONENTS)} ship components"
    )


if __name__ == "__main__":
    main()
