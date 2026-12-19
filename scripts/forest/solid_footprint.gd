class_name SolidFootprint
extends RefCounted
## Canopy B collision fix: one place that says which painted props are SOLID (the explorer cannot walk through them), which tall ones may
## hide the explorer (existing ForestProp `occlude_fade`), and which are ground CLUTTER (walk-through).
## 2.5D rule: a solid prop gets a Layer-1 StaticBody3D sized to its ground footprint only. The canopy / roof / upper body is never wrapped
## in a collider (the camera is oblique, the explorer walks behind the tall top), and the fade is visual only: it never touches a body.
## Trees keep the original ForestProp `SolidTrunk` rule (r 0.32); this table covers what had no body at all.
## Pure data + small static helpers (unit-testable, no scene needed). Keys are texture file prefixes (a `_glow` twin shares its entry).

const LAYER_WORLD := 1
## A solid cylinder spans the explorer's capsule (feet to head) so Jolt cannot let the player slip over it.
const MIN_HEIGHT := 1.0
## A footprint closer than radius + this to an Interactable would crowd its E approach and is dropped (ForestProp._prune_footprint).
const E_POINT_CLEARANCE_M := 0.55
## Props at least this tall (metres on screen) that are in OCCLUDERS fade when the explorer stands behind them.
const TALL_VISUAL_M := 1.2

## prefix -> {r: footprint radius m, h: collider height m}
const SOLID := {
	"rock_basalt_tall": {"r": 0.42, "h": 1.2},
	"rock_basalt_low": {"r": 0.30, "h": 1.0},
	"camp_dome_tent": {"r": 0.80, "h": 1.4},
	"camp_campfire": {"r": 0.32, "h": 1.0},
	"giant_root": {"r": 0.32, "h": 1.0},
	"ore_cyan_crystal": {"r": 0.44, "h": 1.3},
	"ore_violet_spikes": {"r": 0.44, "h": 1.3},
	"spore_crystal": {"r": 0.44, "h": 1.3},
	"drop_crate": {"r": 0.45, "h": 1.1},
}

## Tall visuals that may hide the explorer: they fade through ForestProp's existing occlude_fade (trees + spires already carry the flag).
const OCCLUDERS := [
	"tree_crescent", "tree_giant", "crystal_spire_giant", "camp_dome_tent", "giant_root", "drop_crate", "nest_vines", "spore_veil", "spore_vent",
	"ship_battery_station", "ship_cargo_locker", "ship_clone_bay",
]

## Walk-through ground clutter (documented so a new asset is a deliberate choice, and so tests can prove they have no body).
## `ship_workbench` is clutter on purpose: the deck workbench (-1.25, 0.45, 13.78) sits on the straight line from the saved on-ship checkpoint
## (-2.0, 15.6) to the ramp, so a body there breaks "walking out at home" (test_phase2b_scene) and the ship -> ramp corridor guard.
const CLUTTER := [
	"plant_", "pond_lily", "wetland_reed", "food_stalk", "prop_glow_mushrooms", "spring_stones", "spore_veil", "spore_vent",
	"marker_lamp", "nest_", "ship_pet_pad", "ship_workbench", "fern", "grass", "pebble", "mushroom", "lily", "decal",
]


## {kind: "solid"|"clutter"|"none", r, h} for a texture file name (e.g. "camp_dome_tent.png" or "camp_dome_tent_glow.png").
static func classify(tex_file: String, asset_key := "") -> Dictionary:
	var f := tex_file.get_file().to_lower()
	if f == "" and asset_key != "":
		f = asset_key.get_file().to_lower()
	for pre in SOLID:
		if f.begins_with(pre):
			var row: Dictionary = SOLID[pre]
			return {"kind": "solid", "r": float(row.r), "h": float(row.h)}
	for pre in CLUTTER:
		if f.begins_with(pre) or f.contains(pre):
			return {"kind": "clutter", "r": 0.0, "h": 0.0}
	return {"kind": "none", "r": 0.0, "h": 0.0}


static func is_occluder(tex_file: String) -> bool:
	var f := tex_file.get_file().to_lower()
	for pre in OCCLUDERS:
		if f.begins_with(pre):
			return true
	return false


## True when `parent` already owns a Layer-1 body whose footprint covers `pos` (builder-made colliders: stations, ore, ledges).
static func covered_by_sibling(parent: Node, pos: Vector3, r: float, ignore: Node = null) -> bool:
	if parent == null:
		return false
	for c in parent.get_children():
		if c == ignore or not (c is StaticBody3D):
			continue
		var b := c as StaticBody3D
		if (b.collision_layer & LAYER_WORLD) == 0:
			continue
		var d := Vector2(b.global_position.x - pos.x, b.global_position.z - pos.z).length()
		if d <= r + 0.45:
			return true
	return false


## The ground-footprint body: Layer 1 only, mask 0, a cylinder from the floor up to `h` (never the canopy).
static func make_body(body_name: String, r: float, h: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = maxf(h, MIN_HEIGHT)
	cs.shape = cyl
	cs.position.y = cyl.height * 0.5
	body.add_child(cs)
	return body
