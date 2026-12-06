class_name ConstructionState
extends RefCounted
## Phase 4P Advanced Multi-Level Construction rules (no scene nodes, unit-testable).
## Owns structural support verification across construction elevation levels 0..3
## (2.5 m per level, completely separate from Underground layers L-1..L-5),
## dismantle dependency blocking, Platform Hatch open/closed states, and optional
## structural durability. SaveV3 optional block "construction_4p" (strict).
##
## Holds OutpostState weakly (`_outpost_ref`) so no RefCounted cycle is ever formed.

const DEF_PATH := "res://data/definitions/engineering_4p.json"
const ELEVATION_STEP_M := 2.5
const MAX_ELEVATION := 3
const SAVE_KEYS := ["version", "hatches", "hp"]

const CONSTRUCTION_ORDER := [
	"const_foundation", "const_metal_floor", "const_reinforced_floor",
	"const_pillar", "const_beam", "const_platform",
	"const_stair", "const_ramp", "const_walkway",
	"const_bridge", "const_railing", "const_hatch",
]

var _outpost_ref: WeakRef
var outpost: OutpostState:
	get:
		return _outpost_ref.get_ref() if _outpost_ref != null else null
	set(v):
		_outpost_ref = weakref(v) if v != null else null

var defs: Dictionary = {}            # cid -> Dictionary from engineering_4p.json
var hatches: Dictionary = {}         # sid -> bool (true = open)
var hp: Dictionary = {}              # sid -> int durability


func _init(p_outpost: OutpostState = null) -> void:
	outpost = p_outpost
	_load_defs()
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if parsed is Dictionary and parsed.has("construction") and parsed.construction is Dictionary:
			defs = parsed.construction


func reset() -> void:
	hatches.clear()
	hp.clear()


static func is_construction(mid: String) -> bool:
	return CONSTRUCTION_ORDER.has(mid)


func cdef(mid: String) -> Dictionary:
	return defs.get(mid, {})


func role_of(mid: String) -> String:
	return String(cdef(mid).get("role", ""))


func max_hp(sid: String) -> int:
	var op := outpost
	if op == null or not op.structures.has(sid):
		return 100
	var mid := String(op.structures[sid].module_id)
	return int(cdef(mid).get("hp", 100))


static func elevation_y(layer_id: String, elevation: int) -> float:
	return CaveGenerator.layer_y(layer_id) + float(clampi(elevation, 0, MAX_ELEVATION)) * ELEVATION_STEP_M


static func elevation_from_y(layer_id: String, y: float) -> int:
	var rel := y - CaveGenerator.layer_y(layer_id)
	return clampi(int(round(rel / ELEVATION_STEP_M)), 0, MAX_ELEVATION)


func construction_sids() -> Array:
	var out: Array = []
	var op := outpost
	if op == null:
		return out
	for sid in op.structures:
		if is_construction(String(op.structures[sid].module_id)):
			out.append(String(sid))
	out.sort()
	return out


func sync_structures() -> void:
	var live := {}
	var op := outpost
	if op == null:
		return
	for sid in construction_sids():
		live[sid] = true
		var mid := String(op.structures[sid].module_id)
		if not hp.has(sid):
			hp[sid] = int(cdef(mid).get("hp", 100))
		if mid == "const_hatch" and not hatches.has(sid):
			hatches[sid] = false
	for sid in hp.keys():
		if not live.has(sid):
			hp.erase(sid)
	for sid in hatches.keys():
		if not live.has(sid):
			hatches.erase(sid)


func hatch_open(sid: String) -> bool:
	return bool(hatches.get(sid, false))


func toggle_hatch(sid: String) -> bool:
	var op := outpost
	if op == null or not op.structures.has(sid) or String(op.structures[sid].module_id) != "const_hatch":
		return false
	hatches[sid] = not hatch_open(sid)
	return true


func damage_structure(sid: String, amount: int) -> int:
	if amount <= 0 or not hp.has(sid):
		return 0
	var cur := int(hp[sid])
	var dealt := mini(cur, amount)
	hp[sid] = maxi(1, cur - dealt)   # Structural frames stay standing at 1 HP ("damaged") so upper floors never void-collapse unexpectedly
	return dealt


func repair_structure(sid: String, amount: int = 50) -> bool:
	if not hp.has(sid):
		return false
	var mh := max_hp(sid)
	if int(hp[sid]) >= mh:
		return false
	hp[sid] = mini(mh, int(hp[sid]) + amount)
	return true


# --- Structural Support Graph (BFS from Ground Foundations) ---------------------------------

func _is_deck_provider(mid: String) -> bool:
	var r := role_of(mid)
	return r in ["foundation", "floor", "platform", "walkway", "bridge", "hatch"]


func _is_vertical_carrier(mid: String) -> bool:
	var r := role_of(mid)
	return r in ["pillar", "stair", "ramp"]


func _is_lateral_carrier(mid: String) -> bool:
	var r := role_of(mid)
	return r in ["beam", "bridge", "platform", "floor", "walkway", "hatch"]


## Compute set of supported structure IDs on `layer_id` (optionally excluding `exclude_sid`
## and optionally adding a hypothetical `candidate` dict `{id, module_id, position, elevation}`).
func compute_supported(layer_id: String, exclude_sid: String = "", candidate: Dictionary = {}) -> Dictionary:
	var op := outpost
	var items: Array = []
	if op != null:
		for sid in op.structures:
			if String(sid) == exclude_sid:
				continue
			var s: Dictionary = op.structures[sid]
			if String(s.get("layer_id", "surface")) != layer_id:
				continue
			items.append({
				"id": String(sid),
				"mid": String(s.module_id),
				"pos": s.position as Vector3,
				"elev": int(s.get("elevation", 0)),
			})
	if not candidate.is_empty():
		items.append(candidate)

	var supported := {}      # sid -> hop_distance from a vertical anchor (0 = vertical/grounded, 1..3 = lateral hops)
	var queue: Array = []

	# Seed level-0 structures: everything at elevation 0 sits on solid terrain.
	for it in items:
		if int(it.elev) == 0:
			supported[it.id] = 0
			queue.append(it)

	var by_id := {}
	for it in items:
		by_id[it.id] = it

	var head := 0
	while head < queue.size():
		var cur: Dictionary = queue[head]
		head += 1
		var cur_hops: int = int(supported[cur.id])
		var cur_elev: int = int(cur.elev)
		var cur_pos: Vector3 = cur.pos
		var cur_mid: String = String(cur.mid)
		var cur_xz := Vector2(cur_pos.x, cur_pos.z)

		# 1. Vertical transfer up one level (pillar/stair/ramp at level e -> level e+1)
		if _is_vertical_carrier(cur_mid) and cur_elev < MAX_ELEVATION:
			var v_rad := 2.4 if role_of(cur_mid) == "pillar" else 3.2
			for nxt in items:
				if int(nxt.elev) != cur_elev + 1:
					continue
				if supported.has(nxt.id) and int(supported[nxt.id]) == 0:
					continue
				var d := cur_xz.distance_to(Vector2((nxt.pos as Vector3).x, (nxt.pos as Vector3).z))
				if d <= v_rad:
					supported[nxt.id] = 0
					queue.append(nxt)

		# 2. Foundation at level 0 also directly anchors a pillar or stair/ramp placed on it at level 0
		#    (already handled because level 0 is seeded; elevated pillars sit on level e decks below).
		if _is_deck_provider(cur_mid) and cur_elev >= 1:
			# A supported deck at level e supports non-structural buildings, railings, and next-level pillars/stairs sitting ON it at level e.
			var fp: Array = op.module_def(cur_mid).get("footprint", [2.0, 2.0]) if op != null else [2.0, 2.0]
			var deck_r := maxf(float(fp[0]), float(fp[1])) * 0.5 + 0.85
			for nxt in items:
				if int(nxt.elev) != cur_elev or supported.has(nxt.id):
					continue
				var nmid := String(nxt.mid)
				if not is_construction(nmid) or role_of(nmid) in ["pillar", "railing", "stair", "ramp"]:
					var d := cur_xz.distance_to(Vector2((nxt.pos as Vector3).x, (nxt.pos as Vector3).z))
					if d <= deck_r:
						supported[nxt.id] = cur_hops
						queue.append(nxt)

		# 3. Lateral span transfer at the SAME elevated level (beams/bridges/platforms/floors/walkways, max 3 hops from vertical support).
		if cur_elev >= 1 and cur_hops < 3 and _is_lateral_carrier(cur_mid):
			var span := float(cdef(cur_mid).get("span_m", 2.8))
			for nxt in items:
				if int(nxt.elev) != cur_elev:
					continue
				var nmid := String(nxt.mid)
				if not _is_lateral_carrier(nmid):
					continue
				var next_hops := cur_hops + 1
				if supported.has(nxt.id) and int(supported[nxt.id]) <= next_hops:
					continue
				var nspan := maxf(span, float(cdef(nmid).get("span_m", 2.8)))
				var d := cur_xz.distance_to(Vector2((nxt.pos as Vector3).x, (nxt.pos as Vector3).z))
				if d <= nspan:
					supported[nxt.id] = next_hops
					queue.append(nxt)

	return supported


## Validate structural support and vertical clearance for placing `module_id` at `(pos, elevation, layer_id)`.
func validate_support(module_id: String, pos: Vector3, elevation: int, layer_id: String, ignore_sid: String = "") -> Dictionary:
	if elevation < 0 or elevation > MAX_ELEVATION:
		return {"ok": false, "reason": "Elevation out of range (0-%d)" % MAX_ELEVATION}
	var cd := cdef(module_id)
	if bool(cd.get("ground_only", false)) and elevation != 0:
		return {"ok": false, "reason": "Foundations must be placed on ground level"}
	var min_e := int(cd.get("min_elevation", 0))
	if elevation < min_e:
		return {"ok": false, "reason": "%s requires elevation level %d or higher" % [String(cd.get("name", module_id)), min_e]}
	if bool(cd.get("connects_up", false)) and elevation >= MAX_ELEVATION:
		return {"ok": false, "reason": "Cannot extend above elevation level %d" % MAX_ELEVATION}
	if elevation == 0:
		return {"ok": true, "reason": ""}

	# Check if any foundation/pillar/support exists at all on this layer before deeper graph check.
	var op := outpost
	if op == null:
		return {"ok": false, "reason": "Missing foundation"}
	var any_base := false
	for sid in op.structures:
		if String(sid) == ignore_sid:
			continue
		var s: Dictionary = op.structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		var r := role_of(String(s.module_id))
		if r in ["foundation", "pillar", "stair", "ramp"]:
			any_base = true
			break
	if not any_base:
		return {"ok": false, "reason": "Missing foundation"}

	# Clearance check: ensure no tall non-construction machine/pillar head blocks directly below non-pillar decks?
	# Pillars/stairs/ramps are allowed directly below; tall tier-3 buildings (3x3) at elevation - 1 block low decks.
	var xz := Vector2(pos.x, pos.z)
	for sid in op.structures:
		if String(sid) == ignore_sid:
			continue
		var s: Dictionary = op.structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		if int(s.get("elevation", 0)) == elevation - 1:
			var smid := String(s.module_id)
			if not is_construction(smid):
				var fp_b: Array = op.module_def(smid).get("footprint", [1.0, 1.0])
				if float(fp_b[0]) >= 2.5 and xz.distance_to(Vector2((s.position as Vector3).x, (s.position as Vector3).z)) < 1.2:
					return {"ok": false, "reason": "Insufficient clearance"}

	var cand := {"id": "__cand__", "mid": module_id, "pos": pos, "elev": elevation}
	var sup := compute_supported(layer_id, ignore_sid, cand)
	if not sup.has("__cand__"):
		return {"ok": false, "reason": "Unsupported structure"}
	return {"ok": true, "reason": ""}


## True when `point` sits on a walkable construction deck/stair/ramp in `layer_id`
## (used by ForestLanding.load_game() before 3D scene nodes are rebuilt).
func has_walkable_deck_at(point: Vector3, layer_id: String = "surface") -> bool:
	var op := outpost
	if op == null:
		return false
	var px := Vector2(point.x, point.z)
	for sid in construction_sids():
		var s: Dictionary = op.structures[sid]
		if String(s.get("layer_id", "surface")) != layer_id:
			continue
		var mid := String(s.module_id)
		var cd := cdef(mid)
		if not bool(cd.get("walkable", false)):
			continue
		if mid == "const_hatch" and hatch_open(String(sid)):
			continue
		var p: Vector3 = s.position
		var fp: Array = cd.get("footprint", [2.0, 2.0])
		var rad := maxf(float(fp[0]), float(fp[1])) * 0.55 + 0.35
		if px.distance_to(Vector2(p.x, p.z)) > rad:
			continue
		if bool(cd.get("connects_up", false)):
			if point.y >= p.y - 0.45 and point.y <= p.y + ELEVATION_STEP_M + 0.45:
				return true
		elif absf(point.y - p.y) <= 0.55:
			return true
	return false


## Return refusal reason if dismantling `sid` would leave any elevated structure unsupported, else "".
func dismantle_block(sid: String) -> String:
	var op := outpost
	if op == null or not op.structures.has(sid):
		return ""
	var s: Dictionary = op.structures[sid]
	if not is_construction(String(s.module_id)):
		return ""
	var lid := String(s.get("layer_id", "surface"))
	var sup := compute_supported(lid, sid)
	var broken := 0
	for other_sid in op.structures:
		if String(other_sid) == sid:
			continue
		var os: Dictionary = op.structures[other_sid]
		if String(os.get("layer_id", "surface")) != lid:
			continue
		if int(os.get("elevation", 0)) >= 1 and not sup.has(String(other_sid)):
			broken += 1
	if broken > 0:
		return "Cannot dismantle: supports %d structure(s) above" % broken
	return ""


# --- SaveV3 Serialization (construction_4p, strict) -----------------------------------------

func to_dict() -> Dictionary:
	sync_structures()
	var ht := {}
	for sid in hatches:
		ht[String(sid)] = bool(hatches[sid])
	var h := {}
	for sid in hp:
		h[String(sid)] = int(hp[sid])
	return {"version": 1, "hatches": ht, "hp": h}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


func restore(data: Variant) -> bool:
	if not data is Dictionary or (data as Dictionary).size() != SAVE_KEYS.size():
		return false
	for k in SAVE_KEYS:
		if not (data as Dictionary).has(k):
			return false
	var d: Dictionary = data
	if not _whole(d.version) or int(d.version) != 1:
		return false
	if not d.hatches is Dictionary or not d.hp is Dictionary:
		return false
	var live := {}
	for sid in construction_sids():
		live[sid] = true
	var new_ht := {}
	for sid in d.hatches:
		if not live.has(String(sid)) or not d.hatches[sid] is bool:
			return false
		if outpost != null and String(outpost.structures[sid].module_id) != "const_hatch":
			return false
		new_ht[String(sid)] = bool(d.hatches[sid])
	var new_hp := {}
	for sid in d.hp:
		if not live.has(String(sid)) or not _whole(d.hp[sid]):
			return false
		var v := int(d.hp[sid])
		if v < 1 or v > max_hp(String(sid)):
			return false
		new_hp[String(sid)] = v
	hatches = new_ht
	hp = new_hp
	sync_structures()
	return true
