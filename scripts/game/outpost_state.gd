class_name OutpostState
extends RefCounted
## Pure-rules Phase 4H Outpost Building, Resource Production & Ship Cargo Upgrade state.
## Decoupled from scene nodes so placement math, power sharing, off-chunk integer-ms
## simulation, partial stack transfers, and SaveV3 serialization are 100% unit-testable.

const DEF_PATH := "res://data/definitions/outpost_4h.json"
const MODULE_ORDER := [
	"field_storage", "power_unit", "water_condenser", "grow_bed",
	"material_processor", "alloy_furnace", "bio_reactor",
]
const UG_MODULE_ORDER := [
	"portable_light_beacon", "underground_shelter", "air_purifier",
	"reinforced_support", "mining_elevator", "emergency_supply_locker",
	"underground_power_relay",
]
## Phase 4L-II creature habitat modules: buildable on the surface and below.
const HABITAT_ORDER := [
	"feeding_station", "companion_rest_pad", "creature_habitat", "breeding_habitat",
	"advanced_incubator", "creature_medical_station",
]
const PROCESSOR_MODULES := ["material_processor", "alloy_furnace", "bio_reactor"]
const STORAGE_MODULES := ["field_storage", "underground_shelter", "emergency_supply_locker"]
const POWER_MODULES := ["power_unit", "underground_power_relay"]

var _db: ContentDB
var frontier: FrontierState = null
var ug: UndergroundState = null
var defs: Dictionary = {}
var next_id := 1
var cargo_level := 0                       # 0 = 3 bag slots, 1 = 5 bag slots
var structures: Dictionary = {}            # id -> Dictionary
var _ms_accum := 0.0                       # fractional ms carryover for tick(delta)
## Phase 4N: Grow Bed speed per mille (wet season > 1000). Set by PlanetState each tick; not saved.
var grow_rate_pm := 1000
## Phase 4M protected placement: provider(layer_id) -> Array of {x, z, r, reason}
## (creature nests and their E access circle). Set by GameState1B; empty when unset.
var protect_provider: Callable = Callable()
## Phase 4M industrial hooks (set by GameState1B; unset in plain unit tests):
## placement_hook(module_id, pos, rot_deg, layer_id) -> "" or a refusal reason,
## dismantle_hook(sid) -> {item_id: count} held inside (refunded to the player),
## dismantle_block_hook(sid) -> "" or why it cannot be dismantled now.
var placement_hook: Callable = Callable()
var dismantle_hook: Callable = Callable()
var dismantle_block_hook: Callable = Callable()
## Phase 4P weak ref to ConstructionState (structural support & dismantle guard; zero cycles).
var _construction_ref: WeakRef
## Bumped on every place / dismantle / relocate / load so caches (industrial grid, power) rebuild.
var rev := 0
const INDUSTRY_DEF_PATH := "res://data/definitions/industry_4m.json"
const CIV_DEF_PATH := "res://data/definitions/civilization_4o.json"
const ENG_DEF_PATH := "res://data/definitions/engineering_4p.json"
## Phase 4O defense buildings in Build Mode order (surface only).
const DEFENSE_ORDER := ["defense_wall", "defense_gate", "defense_turret", "defense_heavy_turret", "defense_spike_trap",
	"defense_shield_pylon", "defense_sensor", "defense_repair_station", "defense_ammo_depot", "defense_beacon"]
## Phase 4P multi-level construction modules in Build Mode order.
const CONSTRUCTION_ORDER := ConstructionState.CONSTRUCTION_ORDER


func _init(p_db: ContentDB = null) -> void:
	_db = p_db
	_load_defs()
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			defs = parsed
	# Phase 4M: industrial buildings are outpost modules too (same placement, cost, dismantle, save).
	if FileAccess.file_exists(INDUSTRY_DEF_PATH) and defs.has("modules"):
		var ind: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDUSTRY_DEF_PATH))
		if ind is Dictionary:
			var mods: Dictionary = defs.modules
			for bid in (ind.get("buildings", {}) as Dictionary):
				var b: Dictionary = (ind.buildings[bid] as Dictionary).duplicate(true)
				b["id"] = String(bid)
				b["short"] = String(b.get("name", bid)).get_slice(" ", 0)
				mods[String(bid)] = b
	# Phase 4O: defense buildings are outpost modules too (surface only; HP/ammo in DefenseState).
	if FileAccess.file_exists(CIV_DEF_PATH) and defs.has("modules"):
		var civ: Variant = JSON.parse_string(FileAccess.get_file_as_string(CIV_DEF_PATH))
		if civ is Dictionary:
			var mods2: Dictionary = defs.modules
			for did in (civ.get("defenses", {}) as Dictionary):
				var src: Dictionary = civ.defenses[did]
				var cost := {}
				for row in src.get("cost", []):
					cost[String(row.item_id)] = int(row.count)
				var sz: Array = src.get("size", [1.0, 1.0])
				mods2[String(did)] = {"id": String(did), "name": String(src.name), "short": String(src.name).get_slice(" ", 0),
					"description": "%s · %d HP%s" % [String(src.role).capitalize(), int(src.hp), (" · %d W" % int(src.power_w)) if int(src.power_w) > 0 else ""],
					"footprint": [float(sz[0]), float(sz[1])] if String(src.role) in ["block", "gate"] else [1.0, 1.0],
					"cost": cost, "defense": true, "role": String(src.role)}
	# Phase 4P: multi-level structural construction + engineering buildings (surface & underground).
	if FileAccess.file_exists(ENG_DEF_PATH) and defs.has("modules"):
		var eng: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENG_DEF_PATH))
		if eng is Dictionary:
			var mods3: Dictionary = defs.modules
			if eng.has("construction"):
				for cid in (eng.construction as Dictionary):
					mods3[String(cid)] = (eng.construction[cid] as Dictionary).duplicate(true)
			if eng.has("buildings"):
				for bid in (eng.buildings as Dictionary):
					var eb: Dictionary = (eng.buildings[bid] as Dictionary).duplicate(true)
					eb["id"] = String(bid)
					eb["industrial"] = true
					if not eb.has("short"):
						eb["short"] = String(eb.get("name", bid)).get_slice(" ", 0)
					mods3[String(bid)] = eb


func bind_construction(c: Object) -> void:
	_construction_ref = weakref(c) if c != null else null


static func is_construction_module(module_id: String) -> bool:
	return CONSTRUCTION_ORDER.has(module_id)


func reset() -> void:
	rev += 1
	next_id = 1
	cargo_level = 0
	structures.clear()
	_ms_accum = 0.0


func module_def(module_id: String) -> Dictionary:
	return defs.get("modules", {}).get(module_id, {})


func has_module(module_id: String) -> bool:
	return defs.get("modules", {}).has(module_id)


func module_cost(module_id: String) -> Dictionary:
	var c: Dictionary = module_def(module_id).get("cost", {})
	var out := {}
	for k in c:
		out[String(k)] = int(c[k])
	return out


func bag_slots_for_level(level: int = -1) -> int:
	var lv := cargo_level if level < 0 else level
	var ce: Dictionary = defs.get("cargo_expansion", {})
	if lv >= 1:
		return int(ce.get("expanded_bag_slots", 8))
	return int(ce.get("base_bag_slots", 5))


func apply_cargo_expansion(bag: Inventory) -> bool:
	if cargo_level >= 1:
		return false
	cargo_level = 1
	if bag != null:
		bag.slots = bag_slots_for_level(1)
	return true


# --- Rotated OBB Footprint & Placement Validation --------------------------

static func _footprint_corners(pos: Vector3, size_xz: Vector2, rot_deg: float) -> Array[Vector2]:
	var rad := deg_to_rad(rot_deg)
	var ca := cos(rad)
	var sa := sin(rad)
	var hw := size_xz.x * 0.5
	var hd := size_xz.y * 0.5
	var local := [
		Vector2(-hw, -hd),
		Vector2(hw, -hd),
		Vector2(hw, hd),
		Vector2(-hw, hd),
	]
	var out: Array[Vector2] = []
	for p: Vector2 in local:
		var rx := p.x * ca - p.y * sa
		var rz := p.x * sa + p.y * ca
		out.append(Vector2(pos.x + rx, pos.z + rz))
	return out


static func _rect_from_arr(arr: Array) -> Rect2:
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


static func _rect_corners(r: Rect2) -> Array[Vector2]:
	return [
		Vector2(r.position.x, r.position.y),
		Vector2(r.end.x, r.position.y),
		Vector2(r.end.x, r.end.y),
		Vector2(r.position.x, r.end.y),
	]


## 2D Separating Axis Theorem (SAT) overlap test for two convex quads (OBBs).
static func _polys_overlap(a: Array[Vector2], b: Array[Vector2]) -> bool:
	for poly in [a, b]:
		for i in range(poly.size()):
			var p1: Vector2 = poly[i]
			var p2: Vector2 = poly[(i + 1) % poly.size()]
			var edge := p2 - p1
			var axis := Vector2(-edge.y, edge.x)
			if axis.length_squared() < 1e-8:
				continue
			var min_a := INF
			var max_a := -INF
			for v: Vector2 in a:
				var pr := v.dot(axis)
				min_a = minf(min_a, pr)
				max_a = maxf(max_a, pr)
			var min_b := INF
			var max_b := -INF
			for v: Vector2 in b:
				var pr := v.dot(axis)
				min_b = minf(min_b, pr)
				max_b = maxf(max_b, pr)
			if max_a <= min_b + 0.001 or max_b <= min_a + 0.001:
				return false
	return true


func validate_placement(module_id: String, pos: Vector3, rot_deg: float, ignore_id: String = "", layer_id: String = "surface", elevation: int = -1) -> Dictionary:
	if not has_module(module_id):
		return {"ok": false, "reason": "Unknown module"}
	var ly_base := CaveGenerator.layer_y(layer_id)
	var elev := elevation if elevation >= 0 else ConstructionState.elevation_from_y(layer_id, pos.y)
	if elev < 0 or elev > ConstructionState.MAX_ELEVATION:
		return {"ok": false, "reason": "Elevation level out of range (0-%d)" % ConstructionState.MAX_ELEVATION}
	var expected_y := ly_base + float(elev) * ConstructionState.ELEVATION_STEP_M
	var fp_arr: Array = module_def(module_id).get("footprint", [1.2, 1.0])
	var fp := Vector2(float(fp_arr[0]), float(fp_arr[1]))
	var corners := _footprint_corners(pos, fp, rot_deg)
	var zone_name := ""
	if placement_hook.is_valid():
		var why := String(placement_hook.call(module_id, pos, rot_deg, layer_id))
		if why != "":
			return {"ok": false, "reason": why}
	if layer_id == "surface":
		# Sprint 2: saved buildings stay in canonical overworld coordinates (never straddle a wrap seam).
		for c in corners:
			if not WorldWrap.is_canonical(Vector3(c.x, 0.0, c.y)):
				return {"ok": false, "reason": "Across the planet seam: step over it to build there"}
	if layer_id != "surface":
		if not is_underground_module(module_id) and not is_habitat_module(module_id) and not is_industrial_module(module_id) and not is_construction_module(module_id):
			return {"ok": false, "reason": "Use Underground modules [1-7] below surface"}
		var spec: Dictionary = ug.spec_for(layer_id) if ug != null else CaveGenerator.generate_layer(FrontierState.DEFAULT_SEED, layer_id)
		if spec.is_empty():
			return {"ok": false, "reason": "Unknown underground layer"}
		var ly: float = float(spec.layer_y)
		if absf(pos.y - (ly + float(elev) * ConstructionState.ELEVATION_STEP_M)) > 0.55:
			return {"ok": false, "reason": "Ground too steep or uneven"}
		for c in corners:
			var wp := Vector3(c.x, ly, c.y)
			if not CaveGenerator.point_in_walkable(spec, c):
				return {"ok": false, "reason": "Outside cavern floor"}
			if elev == 0 and CaveGenerator.water_at(spec, wp):
				return {"ok": false, "reason": "Cannot build on subterranean water"}
		for key_pt in ["entry_pos", "exit_pos", "next_layer_pos", "shortcut_up_pos"]:
			var pt = spec.get(key_pt, null)
			if pt is Vector3 and Vector2(pos.x - (pt as Vector3).x, pos.z - (pt as Vector3).z).length() < 2.2:
				return {"ok": false, "reason": "Keep clear of cavern shaft"}
		var bar = spec.get("boss_arena_rect", null)
		if bar is Rect2 and _polys_overlap(corners, _rect_corners(bar as Rect2)):
			return {"ok": false, "reason": "Cannot build inside Aethron arena"}
		zone_name = String(ug.layer_def(layer_id).get("name", layer_id)) if ug != null else layer_id
	else:
		if is_underground_module(module_id):
			return {"ok": false, "reason": "Underground infrastructure module (build inside caverns)"}
		if absf(pos.y - expected_y) > 0.45:
			return {"ok": false, "reason": "Ground too steep or uneven"}
		var zones: Array = defs.get("build_zones", [])
		# Every rotated corner must lie inside at least one valid build zone OR valid Seeded Frontier ground
		var frontier_chunks := {}
		for c in corners:
			var inside := false
			for z in zones:
				var zr := _rect_from_arr(z.rect)
				if zr.has_point(c):
					inside = true
					if zone_name == "":
						zone_name = String(z.get("name", ""))
					break
			if not inside and FrontierState.is_in_frontier(Vector3(c.x, 0.0, c.y)):
				inside = true
				var fc := FrontierState.world_to_chunk(Vector3(c.x, 0.0, c.y))
				frontier_chunks[FrontierState.chunk_key(fc.x, fc.y)] = fc
				if zone_name == "":
					zone_name = "Seeded Frontier (%d,%d)" % [fc.x, fc.y]
			if not inside:
				return {"ok": false, "reason": "Outside buildable outpost ground"}
		# Check rotated footprint against curved Frontier pond shorelines across seams (elevated bridges/platforms may span water!)
		if elev == 0 and frontier != null and not frontier_chunks.is_empty():
			for k in frontier_chunks:
				var fc: Vector2i = frontier_chunks[k]
				if frontier.water_blocks_footprint(corners, Vector2(pos.x, pos.z), fc.x, fc.y):
					return {"ok": false, "reason": "Cannot build on Frontier wetland water"}
				if frontier.crater_blocks_footprint(corners, Vector2(pos.x, pos.z), fc.x, fc.y):
					return {"ok": false, "reason": "Cannot build on an impact crater"}
		# Check rotated footprint against all protected keep-out zones (SAT)
		for kz in defs.get("keepout_zones", []):
			var kr := _rect_from_arr(kz.rect)
			if _polys_overlap(corners, _rect_corners(kr)):
				return {"ok": false, "reason": String(kz.get("reason", "Blocked area"))}
	var blocked := protected_hit(corners, layer_id)
	if blocked != "":
		return {"ok": false, "reason": blocked}
	# Phase 4P structural support validation (for elevation > 0 or construction role constraints).
	if _construction_ref != null:
		var cobj = _construction_ref.get_ref()
		if cobj != null:
			var sup_v: Dictionary = cobj.validate_support(module_id, Vector3(pos.x, expected_y, pos.z), elev, layer_id, ignore_id)
			if not bool(sup_v.ok):
				return sup_v
	elif elev > 0:
		return {"ok": false, "reason": "Missing foundation"}
	# Check rotated footprint against existing structures on the SAME (layer_id, elevation) (SAT with margin).
	var new_is_const := is_construction_module(module_id)
	var new_role := String(module_def(module_id).get("role", ""))
	var margin_fp := fp + Vector2(-0.08, -0.08) if new_is_const else fp + Vector2(0.15, 0.15)
	var my_poly := _footprint_corners(pos, margin_fp, rot_deg)
	for sid in structures:
		if sid == ignore_id:
			continue
		var s: Dictionary = structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		if int(s.get("elevation", 0)) != elev:
			continue
		var smid := String(s.module_id)
		var other_is_const := is_construction_module(smid)
		var other_role := String(module_def(smid).get("role", ""))
		# Non-deck items (machines, turrets, pillars, railings, stairs, ramps) may stand ON TOP of a floor/foundation/platform/bridge/walkway at the same elevation!
		if (not new_is_const or new_role in ["pillar", "railing", "stair", "ramp"]) and other_is_const and other_role in ["foundation", "floor", "platform", "walkway", "bridge", "beam"]:
			continue
		if new_is_const and new_role in ["foundation", "floor", "platform", "walkway", "bridge", "beam"] and (not other_is_const or other_role in ["pillar", "railing", "stair", "ramp"]):
			continue
		var sfp_arr: Array = module_def(smid).get("footprint", [1.2, 1.0])
		var sfp := Vector2(float(sfp_arr[0]), float(sfp_arr[1]))
		var other_poly := _footprint_corners(s.position, sfp, float(s.rotation_deg))
		if _polys_overlap(my_poly, other_poly):
			return {"ok": false, "reason": "Overlaps existing %s" % String(module_def(smid).get("name", smid))}
	return {"ok": true, "reason": "", "zone": zone_name, "elevation": elev}


## 4W-05C: "" when a 4S base utility (storage, terminal, beacon: ~1 x 0.9 m) may stand at `pos` on `layer_id`,
## otherwise why not. Reuses the same keep-out, protected-area and cavern rules as Build Mode modules; it adds
## no new restriction (no build-zone requirement, as before). Changes nothing.
func utility_site_block(pos: Vector3, layer_id: String) -> String:
	var corners := _footprint_corners(pos, Vector2(1.0, 0.9), 0.0)
	if layer_id == "surface":
		for kz in defs.get("keepout_zones", []):
			if _polys_overlap(corners, _rect_corners(_rect_from_arr(kz.rect))):
				return String(kz.get("reason", "Blocked area"))
	else:
		var spec: Dictionary = ug.spec_for(layer_id) if ug != null else CaveGenerator.generate_layer(FrontierState.DEFAULT_SEED, layer_id)
		if spec.is_empty():
			return "Unknown underground layer"
		var ly: float = float(spec.layer_y)
		for c in corners:
			if not CaveGenerator.point_in_walkable(spec, c):
				return "Outside cavern floor"
			if CaveGenerator.water_at(spec, Vector3(c.x, ly, c.y)):
				return "Cannot build on subterranean water"
		for key_pt in ["entry_pos", "exit_pos", "next_layer_pos", "shortcut_up_pos"]:
			var pt = spec.get(key_pt, null)
			if pt is Vector3 and Vector2(pos.x - (pt as Vector3).x, pos.z - (pt as Vector3).z).length() < 2.2:
				return "Keep clear of cavern shaft"
		var bar = spec.get("boss_arena_rect", null)
		if bar is Rect2 and _polys_overlap(corners, _rect_corners(bar as Rect2)):
			return "Cannot build inside Aethron arena"
	return protected_hit(corners, layer_id)


# --- Phase 4M: protected areas (nests, egg access) ---------------------------

func protected_circles(layer_id: String) -> Array:
	if not protect_provider.is_valid():
		return []
	var out = protect_provider.call(layer_id)
	return out if out is Array else []


## True when the convex polygon touches the circle (centre inside, or any edge closer than r).
static func poly_touches_circle(poly: Array[Vector2], c: Vector2, r: float) -> bool:
	var inside := true
	var sign_ref := 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var cr := (b - a).cross(c - a)
		if absf(cr) > 1e-6:
			if sign_ref == 0.0:
				sign_ref = signf(cr)
			elif signf(cr) != sign_ref:
				inside = false
		var ab := b - a
		var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
		if (a + ab * t).distance_to(c) < r:
			return true
	return inside


## Reason text when the rotated footprint touches a protected circle on this layer, else "".
func protected_hit(corners: Array[Vector2], layer_id: String) -> String:
	for p in protected_circles(layer_id):
		if poly_touches_circle(corners, Vector2(float(p.x), float(p.z)), float(p.r)):
			return String(p.get("reason", "Protected area"))
	return ""


## Structures (any layer) whose footprint touches a protected circle: older saves can have these.
func blocking_structures() -> Array[String]:
	var out: Array[String] = []
	var ids := structures.keys()
	ids.sort()
	for sid in ids:
		var s: Dictionary = structures[sid]
		var fp_arr: Array = module_def(String(s.module_id)).get("footprint", [1.2, 1.0])
		var corners := _footprint_corners(s.position, Vector2(float(fp_arr[0]), float(fp_arr[1])), float(s.rotation_deg))
		if protected_hit(corners, String(s.get("layer_id", "surface"))) != "":
			out.append(String(sid))
	return out


## Move a structure (contents, timers, links untouched) when the new spot is valid.
func relocate(sid: String, pos: Vector3, rot_deg: float) -> Dictionary:
	if not structures.has(sid):
		return {"ok": false, "reason": "Structure not found"}
	var s: Dictionary = structures[sid]
	var layer := String(s.get("layer_id", "surface"))
	var v := validate_placement(String(s.module_id), pos, rot_deg, sid, layer)
	if not bool(v.ok):
		return v
	s.position = pos
	s.rotation_deg = rot_deg
	rev += 1
	return {"ok": true}


## Move every blocking structure to the nearest valid spot (rings of 0.5 m up to 9 m, same layer
## and rotation). Returns [{id, module_id, from, to}] for those moved; the rest stay where they are.
func relocate_blocking() -> Array:
	var moved: Array = []
	for sid in blocking_structures():
		var s: Dictionary = structures[sid]
		var from: Vector3 = s.position
		var done := false
		for ring in range(1, 19):
			var rad := ring * 0.5
			var steps := 8 + ring * 2
			for k in steps:
				var a := TAU * float(k) / float(steps)
				var p := from + Vector3(cos(a) * rad, 0.0, sin(a) * rad)
				if bool(relocate(sid, p, float(s.rotation_deg)).ok):
					moved.append({"id": sid, "module_id": String(s.module_id), "from": from, "to": p})
					done = true
					break
			if done:
				break
	return moved


# --- Multi-Source Material Accounting & Placement --------------------------

func material_breakdown(module_id: String, bag: Inventory, locker: Inventory) -> Dictionary:
	var cost := module_cost(module_id)
	var ok := true
	var entries: Array[Dictionary] = []
	var missing_parts := PackedStringArray()
	for iid: String in cost:
		var need := int(cost[iid])
		var hb := bag.count(iid) if bag != null else 0
		var hl := locker.count(iid) if locker != null else 0
		var have := hb + hl
		if have < need:
			ok = false
			var iname := String(_db.item(iid).get("name", iid)) if _db != null else iid
			missing_parts.append("%d %s" % [need - have, iname])
		entries.append({
			"item_id": iid,
			"need": need,
			"bag": hb,
			"locker": hl,
			"total": have,
		})
	return {
		"ok": ok,
		"entries": entries,
		"missing_text": ", ".join(missing_parts),
	}


func _deduct_combined(cost: Dictionary, bag: Inventory, locker: Inventory) -> Dictionary:
	var from_bag := {}
	var from_locker := {}
	for iid: String in cost:
		var need := int(cost[iid])
		var hb := bag.count(iid) if bag != null else 0
		var take_b := mini(hb, need)
		var rem := need - take_b
		var hl := locker.count(iid) if locker != null else 0
		if hl < rem:
			return {"ok": false}
		if take_b > 0:
			from_bag[iid] = take_b
		if rem > 0:
			from_locker[iid] = rem
	if not from_bag.is_empty():
		bag.remove(from_bag)
	if not from_locker.is_empty():
		locker.remove(from_locker)
	return {"ok": true, "from_bag": from_bag, "from_locker": from_locker}


func place_module(module_id: String, pos: Vector3, rot_deg: float, bag: Inventory, locker: Inventory, layer_id: String = "surface", elevation: int = -1) -> Dictionary:
	var v := validate_placement(module_id, pos, rot_deg, "", layer_id, elevation)
	if not v.ok:
		return {"ok": false, "reason": v.reason}
	var mb := material_breakdown(module_id, bag, locker)
	if not mb.ok:
		return {"ok": false, "reason": "Need: %s" % mb.missing_text}
	var ded := _deduct_combined(module_cost(module_id), bag, locker)
	if not ded.ok:
		return {"ok": false, "reason": "Not enough materials"}
	var sid := "outpost_%d" % next_id
	next_id += 1
	var snapped_rot := float(int(round(rot_deg)) % 360)
	if snapped_rot < 0.0:
		snapped_rot += 360.0
	var elev := int(v.get("elevation", 0))
	var ly := ConstructionState.elevation_y(layer_id, elev)
	var s := _make_structure(sid, module_id, Vector3(snappedf(pos.x, 0.01), ly, snappedf(pos.z, 0.01)), snapped_rot, layer_id, elev)
	structures[sid] = s
	rev += 1
	if module_id == "mining_elevator" and ug != null:
		ug.unlock_elevator(layer_id)
	return {"ok": true, "id": sid, "structure": s, "from_bag": ded.from_bag, "from_locker": ded.from_locker}


func _make_structure(sid: String, module_id: String, pos: Vector3, rot_deg: float, layer_id: String = "surface", elevation: int = 0) -> Dictionary:
	var s := {
		"id": sid,
		"module_id": module_id,
		"position": pos,
		"rotation_deg": rot_deg,
		"layer_id": layer_id,
		"elevation": clampi(elevation, 0, ConstructionState.MAX_ELEVATION),
	}
	match module_id:
		"field_storage", "underground_shelter", "emergency_supply_locker":
			var cap := int(module_def(module_id).get("slots", 6))
			s["storage"] = Inventory.new(_db, cap)
		"power_unit", "underground_power_relay":
			s["power_ms"] = 0
		"air_purifier":
			s["powered"] = false
		"water_condenser":
			s["progress_ms"] = 0
			s["water_units"] = 0
			s["powered"] = false
		"grow_bed":
			s["grow_stage"] = 0         # 0 empty, 1 seeded/dry, 2 sprout, 3 growing, 4 ready
			s["watered"] = false
			s["grow_ms"] = 0
			s["produce_pending"] = 0
		"material_processor", "alloy_furnace", "bio_reactor":
			var recs := machine_recipes(module_id)
			var out_item := String(recs[0].get("output", "")) if not recs.is_empty() else ""
			s["recipe_idx"] = 0
			s["input_batches"] = 0
			s["output_units"] = 0
			s["output_item"] = out_item
			s["progress_ms"] = 0
			s["powered"] = false
			s["status"] = "idle"
	return s


func is_industrial_module(module_id: String) -> bool:
	return bool(module_def(module_id).get("industrial", false))


static func is_processor(module_id: String) -> bool:
	return PROCESSOR_MODULES.has(module_id)


static func is_underground_module(module_id: String) -> bool:
	return UG_MODULE_ORDER.has(module_id)


static func is_habitat_module(module_id: String) -> bool:
	return HABITAT_ORDER.has(module_id)


## Build Mode list for a layer (habitats come last on both lists).
static func build_order(underground: bool) -> Array:
	return (UG_MODULE_ORDER if underground else MODULE_ORDER) + HABITAT_ORDER


func is_defense_module(module_id: String) -> bool:
	return bool(module_def(module_id).get("defense", false))


static func is_storage_module(module_id: String) -> bool:
	return STORAGE_MODULES.has(module_id)


static func is_power_module(module_id: String) -> bool:
	return POWER_MODULES.has(module_id)


func underground_safe_at(layer_id: String, pos: Vector3) -> bool:
	for sid in structures:
		var s: Dictionary = structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		var mid := String(s.module_id)
		var rad := 0.0
		if mid == "underground_shelter":
			rad = 10.5
		elif mid == "air_purifier":
			rad = 15.0 if s.get("powered", false) == true else 10.5
		if rad > 0.0 and Vector2(pos.x - s.position.x, pos.z - s.position.z).length() <= rad:
			return true
	return false


func structures_on_layer(layer_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in structures:
		var s: Dictionary = structures[sid]
		if String(s.get("layer_id", "surface")) == layer_id:
			out.append(s)
	return out


func machine_recipes(module_id: String) -> Array:
	var r = module_def(module_id).get("recipes", [])
	return r if typeof(r) == TYPE_ARRAY else []


func machine_recipe(s: Dictionary) -> Dictionary:
	var recs := machine_recipes(String(s.module_id))
	if recs.is_empty():
		return {}
	var idx := clampi(int(s.get("recipe_idx", 0)), 0, recs.size() - 1)
	return recs[idx]


# --- Module Interactions ---------------------------------------------------

func deposit_to_storage(sid: String, bag: Inventory) -> Dictionary:
	if not structures.has(sid) or not is_storage_module(String(structures[sid].module_id)):
		return {"ok": false, "moved": 0, "reason": "Not a Storage structure"}
	var box: Inventory = structures[sid].storage
	var moved_total := 0
	var moved_items := {}
	var snap := bag.stacks.duplicate(true)
	for st in snap:
		var iid := String(st.item_id)
		var amt := int(st.count)
		var room := box.space_for(iid)
		var put := mini(amt, room)
		if put > 0:
			bag.remove({iid: put})
			box.add(iid, put)
			moved_total += put
			moved_items[iid] = int(moved_items.get(iid, 0)) + put
	return {
		"ok": moved_total > 0,
		"moved": moved_total,
		"moved_items": moved_items,
		"remaining_in_bag": bag.total(),
		"slots_used": box.stacks.size(),
		"slots_max": box.slots,
	}


func withdraw_from_storage(sid: String, bag: Inventory) -> Dictionary:
	if not structures.has(sid) or not is_storage_module(String(structures[sid].module_id)):
		return {"ok": false, "moved": 0, "reason": "Not a Storage structure"}
	var box: Inventory = structures[sid].storage
	var moved_total := 0
	var moved_items := {}
	var snap := box.stacks.duplicate(true)
	for st in snap:
		var iid := String(st.item_id)
		var amt := int(st.count)
		var room := bag.space_for(iid)
		var take := mini(amt, room)
		if take > 0:
			box.remove({iid: take})
			bag.add(iid, take)
			moved_total += take
			moved_items[iid] = int(moved_items.get(iid, 0)) + take
	return {
		"ok": moved_total > 0,
		"moved": moved_total,
		"moved_items": moved_items,
		"remaining_in_storage": box.total(),
		"slots_used": box.stacks.size(),
		"slots_max": box.slots,
	}


func insert_battery(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not structures.has(sid) or not is_power_module(String(structures[sid].module_id)):
		return {"ok": false, "reason": "Not a Power Unit"}
	var s: Dictionary = structures[sid]
	var mdef := module_def(String(s.module_id))
	var max_ms := int(mdef.get("max_power_ms", 180000))
	var add_ms := int(mdef.get("cell_power_ms", 60000))
	var bio_ms := int(mdef.get("bio_fuel_power_ms", 90000))
	if int(s.power_ms) >= max_ms:
		return {"ok": false, "reason": "Power Unit is already full (%ds)" % int(max_ms / 1000)}
	var ded := _deduct_combined({"battery": 1}, bag, locker)
	if ded.ok:
		s.power_ms = mini(max_ms, int(s.power_ms) + add_ms)
		return {"ok": true, "power_ms": int(s.power_ms), "fuel": "battery"}
	var ded_bio := _deduct_combined({"bio_fuel_cell": 1}, bag, locker)
	if ded_bio.ok:
		s.power_ms = mini(max_ms, int(s.power_ms) + bio_ms)
		return {"ok": true, "power_ms": int(s.power_ms), "fuel": "bio_fuel_cell"}
	return {"ok": false, "reason": "Need 1 Battery cell or Bio-Fuel Cell (Bag or Ship Locker)"}


func connected_machines(power_sid: String) -> Array[String]:
	var out: Array[String] = []
	if not structures.has(power_sid):
		return out
	var pu: Dictionary = structures[power_sid]
	var pu_layer := String(pu.get("layer_id", "surface"))
	var rad := float(module_def(String(pu.module_id)).get("radius_m", 7.5))
	for sid in structures:
		var m: Dictionary = structures[sid]
		if String(m.get("layer_id", "surface")) != pu_layer:
			continue
		var mmid := String(m.module_id)
		if mmid != "water_condenser" and mmid != "air_purifier" and not is_processor(mmid):
			continue
		if Vector2(pu.position.x, pu.position.z).distance_to(Vector2(m.position.x, m.position.z)) <= rad + 0.01:
			out.append(sid)
	out.sort()
	return out


func cycle_machine_recipe(sid: String) -> Dictionary:
	if not structures.has(sid) or not is_processor(String(structures[sid].module_id)):
		return {"ok": false, "reason": "Not a processing machine"}
	var s: Dictionary = structures[sid]
	if int(s.input_batches) > 0 or int(s.output_units) > 0 or int(s.progress_ms) > 0:
		return {"ok": false, "reason": "Finish & collect current batch before switching recipe"}
	var recs := machine_recipes(String(s.module_id))
	if recs.size() <= 1:
		return {"ok": false, "reason": "Only one recipe on this machine"}
	s.recipe_idx = (int(s.recipe_idx) + 1) % recs.size()
	var rec: Dictionary = recs[int(s.recipe_idx)]
	s.output_item = String(rec.get("output", ""))
	return {"ok": true, "recipe": rec}


func load_machine_input(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not structures.has(sid) or not is_processor(String(structures[sid].module_id)):
		return {"ok": false, "reason": "Not a processing machine"}
	var s: Dictionary = structures[sid]
	if int(s.input_batches) >= 4:
		return {"ok": false, "reason": "Input hopper full (4/4 batches queued)"}
	var rec := machine_recipe(s)
	if rec.is_empty():
		return {"ok": false, "reason": "No recipe selected"}
	var req := {}
	for k in rec.get("inputs", {}):
		req[String(k)] = int(rec.inputs[k])
	var ded := _deduct_combined(req, bag, locker)
	if not ded.ok:
		var miss := PackedStringArray()
		for iid: String in req:
			var need := int(req[iid])
			var have := (bag.count(iid) if bag != null else 0) + (locker.count(iid) if locker != null else 0)
			if have < need:
				var iname := String(_db.item(iid).get("name", iid)) if _db != null else iid
				miss.append("%d %s" % [need - have, iname])
		return {"ok": false, "reason": "Need: %s" % ", ".join(miss)}
	s.input_batches = int(s.input_batches) + 1
	s.output_item = String(rec.get("output", s.output_item))
	return {"ok": true, "input_batches": int(s.input_batches), "recipe": rec}


func collect_machine_output(sid: String, bag: Inventory, res4j = null) -> Dictionary:
	if not structures.has(sid) or not is_processor(String(structures[sid].module_id)):
		return {"ok": false, "moved": 0, "reason": "Not a processing machine"}
	var s: Dictionary = structures[sid]
	var units := int(s.output_units)
	if units <= 0:
		return {"ok": false, "moved": 0, "reason": "No finished output yet"}
	var out_id := String(s.output_item)
	var room := bag.space_for(out_id) if bag != null else 0
	if room <= 0:
		return {"ok": false, "moved": 0, "remaining": units, "reason": "Bag full: make space to collect %s" % out_id}
	var take := mini(units, room)
	bag.add(out_id, take)
	s.output_units = units - take
	if res4j != null and res4j.has_method("discover_resource"):
		res4j.discover_resource(out_id)
	return {"ok": true, "moved": take, "remaining": int(s.output_units), "item_id": out_id}


func drink_water(sid: String, route) -> Dictionary:
	if not structures.has(sid) or structures[sid].module_id != "water_condenser":
		return {"ok": false, "reason": "Not a Water Condenser"}
	var s: Dictionary = structures[sid]
	if int(s.water_units) <= 0:
		return {"ok": false, "reason": "Condenser tank is empty"}
	s.water_units = int(s.water_units) - 1
	var restore := float(module_def("water_condenser").get("drink_thirst_restore", 35.0))
	if route != null:
		route.thirst = minf(100.0, float(route.thirst) + restore)
	return {"ok": true, "water_left": int(s.water_units)}


func bottle_water(sid: String, bag: Inventory) -> Dictionary:
	if not structures.has(sid) or structures[sid].module_id != "water_condenser":
		return {"ok": false, "reason": "Not a Water Condenser"}
	var s: Dictionary = structures[sid]
	if int(s.water_units) <= 0:
		return {"ok": false, "reason": "Condenser tank is empty"}
	if bag.space_for("water_clean") < 1:
		return {"ok": false, "reason": "Bag full: make room for Clean water"}
	s.water_units = int(s.water_units) - 1
	bag.add("water_clean", 1)
	return {"ok": true, "water_left": int(s.water_units)}


func plant_grow_bed(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not structures.has(sid) or structures[sid].module_id != "grow_bed":
		return {"ok": false, "reason": "Not a Grow Bed"}
	var s: Dictionary = structures[sid]
	if int(s.grow_stage) != 0:
		return {"ok": false, "reason": "Grow Bed already planted"}
	var seed_id := String(module_def("grow_bed").get("seed_item", "wetland_pollen"))
	var ded := _deduct_combined({seed_id: 1}, bag, locker)
	if not ded.ok:
		return {"ok": false, "reason": "Need 1 Wetland pollen to plant"}
	s.grow_stage = 1
	s.watered = false
	s.grow_ms = 0
	s.produce_pending = 0
	return {"ok": true}


func water_grow_bed(sid: String, bag: Inventory) -> Dictionary:
	if not structures.has(sid) or structures[sid].module_id != "grow_bed":
		return {"ok": false, "reason": "Not a Grow Bed"}
	var s: Dictionary = structures[sid]
	if int(s.grow_stage) == 0:
		return {"ok": false, "reason": "Plant Wetland pollen first"}
	if int(s.grow_stage) == 4:
		return {"ok": false, "reason": "Crop is ready to harvest"}
	if s.watered == true:
		return {"ok": false, "reason": "Already watered"}
	# Source 1: Clean water in bag
	if bag != null and bag.count("water_clean") > 0:
		bag.remove({"water_clean": 1})
		s.watered = true
		s.grow_stage = 2
		return {"ok": true, "source": "bag"}
	# Source 2: Draw 1 unit directly from a nearby Water Condenser (within 7.5m)
	var rad := float(module_def("power_unit").get("radius_m", 7.5))
	var sids := structures.keys()
	sids.sort()
	for cid in sids:
		var c: Dictionary = structures[cid]
		if String(c.module_id) != "water_condenser" or int(c.water_units) <= 0:
			continue
		if Vector2(s.position.x, s.position.z).distance_to(Vector2(c.position.x, c.position.z)) <= rad + 0.01:
			c.water_units = int(c.water_units) - 1
			s.watered = true
			s.grow_stage = 2
			return {"ok": true, "source": cid}
	return {"ok": false, "reason": "Need Clean water in bag or a nearby Water Condenser"}


func harvest_grow_bed(sid: String, bag: Inventory) -> Dictionary:
	if not structures.has(sid) or structures[sid].module_id != "grow_bed":
		return {"ok": false, "reason": "Not a Grow Bed"}
	var s: Dictionary = structures[sid]
	if int(s.grow_stage) != 4 or int(s.produce_pending) <= 0:
		return {"ok": false, "reason": "Crop is not ready yet"}
	var prod := String(module_def("grow_bed").get("produce_item", "fruit_forest"))
	var pend := int(s.produce_pending)
	var room := bag.space_for(prod)
	if room <= 0:
		return {"ok": false, "moved": 0, "remaining": pend, "reason": "Bag full: make room for Forest fruit"}
	var take := mini(pend, room)
	bag.add(prod, take)
	s.produce_pending = pend - take
	if int(s.produce_pending) == 0:
		s.grow_stage = 0
		s.watered = false
		s.grow_ms = 0
	return {"ok": true, "moved": take, "remaining": int(s.produce_pending), "item_id": prod}


func dismantle(sid: String, bag: Inventory, locker: Inventory) -> Dictionary:
	if not structures.has(sid):
		return {"ok": false, "reason": "Structure not found"}
	var s: Dictionary = structures[sid]
	var mid := String(s.module_id)
	if is_storage_module(mid) and not (s.storage as Inventory).is_empty():
		return {"ok": false, "reason": "Empty storage ([C] withdraw) before dismantling"}
	if mid == "water_condenser" and int(s.water_units) > 0:
		return {"ok": false, "reason": "Collect %d water ([E]/[C]) before dismantling" % int(s.water_units)}
	if mid == "grow_bed" and (int(s.produce_pending) > 0 or int(s.grow_stage) == 4):
		return {"ok": false, "reason": "Harvest Grow Bed ([E]) before dismantling"}
	if is_processor(mid) and (int(s.output_units) > 0 or int(s.input_batches) > 0):
		return {"ok": false, "reason": "Collect output & finish active batches before dismantling"}
	if dismantle_block_hook.is_valid():
		var why := String(dismantle_block_hook.call(sid))
		if why != "":
			return {"ok": false, "reason": why}
	if _construction_ref != null:
		var cobj = _construction_ref.get_ref()
		if cobj != null:
			var cwhy := String(cobj.dismantle_block(sid))
			if cwhy != "":
				return {"ok": false, "reason": cwhy}
	var cost := module_cost(mid)
	var inside: Dictionary = dismantle_hook.call(sid) if dismantle_hook.is_valid() else {}
	for iid: String in inside:
		var amt2 := int(inside[iid])
		var left2 := bag.add(iid, amt2) if bag != null else amt2
		if left2 > 0 and locker != null:
			locker.add(iid, left2)
	for iid: String in cost:
		var amt := int(cost[iid])
		var left := bag.add(iid, amt) if bag != null else amt
		if left > 0 and locker != null:
			locker.add(iid, left)
	structures.erase(sid)
	rev += 1
	return {"ok": true, "module_id": mid, "refunded": cost, "contents": inside}


# --- Deterministic Integer-ms Simulation (Off-Chunk Safe) ------------------

func tick(delta: float, on_home_planet: bool) -> void:
	if not on_home_planet or delta <= 0.0:
		return
	_ms_accum += delta * 1000.0
	var whole := int(floor(_ms_accum))
	if whole <= 0:
		return
	_ms_accum -= float(whole)
	tick_ms(whole, true)


func tick_ms(dt_ms: int, on_home_planet: bool) -> void:
	if not on_home_planet or dt_ms <= 0:
		return
	var cycle_ms := int(module_def("water_condenser").get("cycle_ms", 20000))
	var wcap := int(module_def("water_condenser").get("water_capacity", 4))
	var grow_total := int(module_def("grow_bed").get("grow_ms", 30000))
	var pyield := int(module_def("grow_bed").get("produce_yield", 2))

	# Reset powered flags; determine how many ms each powered machine gets from Power Units
	var run_ms_by_machine := {}
	var boosted_reactors := {}
	var sids := structures.keys()
	sids.sort()
	for sid in sids:
		var mmid := String(structures[sid].module_id)
		if mmid == "water_condenser" or mmid == "air_purifier" or is_processor(mmid):
			structures[sid].powered = false
			run_ms_by_machine[sid] = 0

	# Fair power distribution per Power Unit / Underground Power Relay
	for sid in sids:
		var pu: Dictionary = structures[sid]
		if not is_power_module(String(pu.module_id)) or int(pu.power_ms) <= 0:
			continue
		var linked := connected_machines(sid)
		var needing: Array[String] = []
		for cid in linked:
			var c: Dictionary = structures[cid]
			var cmid := String(c.module_id)
			if cmid == "water_condenser":
				if int(c.water_units) < wcap and int(run_ms_by_machine.get(cid, 0)) < dt_ms:
					needing.append(cid)
			elif cmid == "air_purifier":
				c.powered = true
			elif is_processor(cmid):
				var req_pwr: bool = bool(module_def(cmid).get("requires_power", true))
				var ocap := int(module_def(cmid).get("output_capacity", 4))
				if not req_pwr:
					boosted_reactors[cid] = true
					c.powered = true
				elif int(c.input_batches) > 0 and int(c.output_units) < ocap and int(run_ms_by_machine.get(cid, 0)) < dt_ms:
					needing.append(cid)
		if needing.is_empty():
			continue
		var n := needing.size()
		var total_demand := dt_ms * n
		var avail := mini(int(pu.power_ms), total_demand)
		var per_machine := int(avail / n)
		if per_machine > 0:
			pu.power_ms = maxi(0, int(pu.power_ms) - per_machine * n)
			for cid in needing:
				run_ms_by_machine[cid] = mini(dt_ms, int(run_ms_by_machine[cid]) + per_machine)
				structures[cid].powered = true
		else:
			# Less than n ms left: deplete cleanly
			pu.power_ms = 0

	# Advance Water Condensers & Processing Machines
	for cid in run_ms_by_machine:
		var c: Dictionary = structures[cid]
		var cmid := String(c.module_id)
		if cmid == "water_condenser":
			var r_ms := int(run_ms_by_machine[cid])
			if r_ms <= 0 or int(c.water_units) >= wcap:
				if int(c.water_units) >= wcap:
					c.progress_ms = 0
					c.powered = false
				continue
			c.progress_ms = int(c.progress_ms) + r_ms
			while int(c.progress_ms) >= cycle_ms and int(c.water_units) < wcap:
				c.progress_ms = int(c.progress_ms) - cycle_ms
				c.water_units = int(c.water_units) + 1
			if int(c.water_units) >= wcap:
				c.progress_ms = 0
		elif is_processor(cmid):
			var mdef := module_def(cmid)
			var ocap := int(mdef.get("output_capacity", 4))
			var req_pwr := bool(mdef.get("requires_power", true))
			var rec := machine_recipe(c)
			var pcycle := maxi(1000, int(rec.get("cycle_ms", 12000)))
			var oqty := maxi(1, int(rec.get("output_qty", 1)))
			if int(c.output_units) >= ocap:
				c.status = "output_full"
				continue
			if int(c.input_batches) <= 0:
				c.status = "idle"
				c.progress_ms = 0
				continue
			var step_ms := int(run_ms_by_machine[cid])
			if not req_pwr:
				step_ms = int(dt_ms * 3 / 2) if boosted_reactors.has(cid) else dt_ms
			if step_ms <= 0:
				c.status = "no_power"
				continue
			c.status = "working"
			c.progress_ms = int(c.progress_ms) + step_ms
			while int(c.progress_ms) >= pcycle and int(c.input_batches) > 0 and int(c.output_units) < ocap:
				c.progress_ms = int(c.progress_ms) - pcycle
				c.input_batches = int(c.input_batches) - 1
				c.output_units = mini(ocap, int(c.output_units) + oqty)
			if int(c.output_units) >= ocap:
				c.status = "output_full"
				c.progress_ms = 0
			elif int(c.input_batches) <= 0:
				c.status = "idle"
				c.progress_ms = 0

	# Advance Grow Beds
	for sid in sids:
		var g: Dictionary = structures[sid]
		if String(g.module_id) != "grow_bed":
			continue
		if g.watered == true and int(g.grow_stage) >= 1 and int(g.grow_stage) < 4:
			g.grow_ms = mini(grow_total, int(g.grow_ms) + dt_ms * grow_rate_pm / 1000)
			if int(g.grow_ms) >= grow_total:
				g.grow_stage = 4
				g.produce_pending = pyield
			elif int(g.grow_ms) >= int(grow_total / 2):
				g.grow_stage = 3
			else:
				g.grow_stage = 2


# --- SaveV3 Serialization & Strict Validation ------------------------------

func to_dict() -> Dictionary:
	var list := []
	var sids := structures.keys()
	sids.sort()
	for sid in sids:
		var s: Dictionary = structures[sid]
		var entry := {
			"id": String(s.id),
			"module_id": String(s.module_id),
			"position": [snappedf(s.position.x, 0.01), snappedf(s.position.y, 0.01), snappedf(s.position.z, 0.01)],
			"rotation_deg": int(round(float(s.rotation_deg))),
		}
		var lid := String(s.get("layer_id", "surface"))
		if lid != "surface":
			entry["layer_id"] = lid
		var elev := int(s.get("elevation", 0))
		if elev > 0:
			entry["elevation"] = elev
		match String(s.module_id):
			"field_storage", "underground_shelter", "emergency_supply_locker":
				entry["storage"] = (s.storage as Inventory).to_array()
			"power_unit", "underground_power_relay":
				entry["power_ms"] = int(s.power_ms)
			"water_condenser":
				entry["progress_ms"] = int(s.progress_ms)
				entry["water_units"] = int(s.water_units)
			"grow_bed":
				entry["grow_stage"] = int(s.grow_stage)
				entry["watered"] = s.watered == true
				entry["grow_ms"] = int(s.grow_ms)
				entry["produce_pending"] = int(s.produce_pending)
			"material_processor", "alloy_furnace", "bio_reactor":
				entry["recipe_idx"] = int(s.recipe_idx)
				entry["input_batches"] = int(s.input_batches)
				entry["output_units"] = int(s.output_units)
				entry["output_item"] = String(s.output_item)
				entry["progress_ms"] = int(s.progress_ms)
		list.append(entry)
	return {
		"next_id": int(next_id),
		"cargo_level": int(cargo_level),
		"structures": list,
	}


static func _is_whole_int(v) -> bool:
	return (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and float(v) == float(int(v))


func load_dict(d) -> PackedStringArray:
	var errs := PackedStringArray()
	if typeof(d) != TYPE_DICTIONARY:
		errs.append("outpost must be a Dictionary")
		return errs
	var allowed := ["next_id", "cargo_level", "structures"]
	for k in d:
		if not (String(k) in allowed):
			errs.append("outpost: unknown field '%s'" % String(k))
	if not d.has("next_id") or not _is_whole_int(d.next_id) or int(d.next_id) < 1:
		errs.append("outpost: bad next_id")
	if not d.has("cargo_level") or not _is_whole_int(d.cargo_level) or int(d.cargo_level) < 0 or int(d.cargo_level) > 1:
		errs.append("outpost: bad cargo_level")
	if not d.has("structures") or typeof(d.structures) != TYPE_ARRAY:
		errs.append("outpost: structures must be an Array")
		return errs

	var rebuilt := {}
	for entry in d.structures:
		if typeof(entry) != TYPE_DICTIONARY:
			errs.append("outpost: bad structure entry")
			continue
		var sid := String(entry.get("id", ""))
		var mid := String(entry.get("module_id", ""))
		if sid == "" or rebuilt.has(sid):
			errs.append("outpost: missing or duplicate id '%s'" % sid)
			continue
		if not has_module(mid):
			errs.append("outpost: unknown module_id '%s'" % mid)
			continue
		var p = entry.get("position", null)
		if typeof(p) != TYPE_ARRAY or p.size() != 3:
			errs.append("outpost: bad position for %s" % sid)
			continue
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		var rdeg = entry.get("rotation_deg", 0)
		if not _is_whole_int(rdeg):
			errs.append("outpost: fractional rotation_deg for %s" % sid)
			continue
		var lid := String(entry.get("layer_id", "surface"))
		if lid != "surface" and not CaveGenerator.LAYER_IDS.has(lid):
			errs.append("outpost: unknown layer_id '%s' for %s" % [lid, sid])
			continue
		var elev_raw = entry.get("elevation", 0)
		if not _is_whole_int(elev_raw) or int(elev_raw) < 0 or int(elev_raw) > ConstructionState.MAX_ELEVATION:
			errs.append("outpost: bad elevation for %s" % sid)
			continue
		var s := _make_structure(sid, mid, pos, float(int(rdeg)), lid, int(elev_raw))
		match mid:
			"field_storage", "underground_shelter", "emergency_supply_locker":
				var st_arr = entry.get("storage", [])
				if typeof(st_arr) != TYPE_ARRAY:
					errs.append("outpost: bad storage array for %s" % sid)
				else:
					var se := (s.storage as Inventory).load_array(st_arr)
					for e in se:
						errs.append("outpost.%s: %s" % [sid, e])
			"power_unit", "underground_power_relay":
				var pm = entry.get("power_ms", 0)
				if not _is_whole_int(pm) or int(pm) < 0:
					errs.append("outpost: bad power_ms for %s" % sid)
				else:
					s.power_ms = int(pm)
			"water_condenser":
				var pr = entry.get("progress_ms", 0)
				var wu = entry.get("water_units", 0)
				if not _is_whole_int(pr) or int(pr) < 0:
					errs.append("outpost: bad progress_ms for %s" % sid)
				if not _is_whole_int(wu) or int(wu) < 0:
					errs.append("outpost: bad water_units for %s" % sid)
				s.progress_ms = int(pr)
				s.water_units = int(wu)
			"grow_bed":
				var gs = entry.get("grow_stage", 0)
				var gm = entry.get("grow_ms", 0)
				var pp = entry.get("produce_pending", 0)
				if not _is_whole_int(gs) or int(gs) < 0 or int(gs) > 4:
					errs.append("outpost: bad grow_stage for %s" % sid)
				if not _is_whole_int(gm) or int(gm) < 0:
					errs.append("outpost: bad grow_ms for %s" % sid)
				if not _is_whole_int(pp) or int(pp) < 0:
					errs.append("outpost: bad produce_pending for %s" % sid)
				s.grow_stage = int(gs)
				s.watered = entry.get("watered", false) == true
				s.grow_ms = int(gm)
				s.produce_pending = int(pp)
			"material_processor", "alloy_furnace", "bio_reactor":
				var ri = entry.get("recipe_idx", 0)
				var ib = entry.get("input_batches", 0)
				var ou = entry.get("output_units", 0)
				var pm2 = entry.get("progress_ms", 0)
				if not _is_whole_int(ri) or int(ri) < 0:
					errs.append("outpost: bad recipe_idx for %s" % sid)
				if not _is_whole_int(ib) or int(ib) < 0:
					errs.append("outpost: bad input_batches for %s" % sid)
				if not _is_whole_int(ou) or int(ou) < 0:
					errs.append("outpost: bad output_units for %s" % sid)
				if not _is_whole_int(pm2) or int(pm2) < 0:
					errs.append("outpost: bad progress_ms for %s" % sid)
				var recs2 := machine_recipes(mid)
				s.recipe_idx = clampi(int(ri), 0, maxi(0, recs2.size() - 1))
				s.input_batches = int(ib)
				s.output_units = int(ou)
				s.output_item = String(entry.get("output_item", String(machine_recipe(s).get("output", ""))))
				s.progress_ms = int(pm2)
		rebuilt[sid] = s

	if errs.is_empty():
		next_id = int(d.next_id)
		cargo_level = int(d.cargo_level)
		structures = rebuilt
		_ms_accum = 0.0
		rev += 1
	return errs
