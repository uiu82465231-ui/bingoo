class_name ExplorationState4T
extends RefCounted
## Phase 4T exploration state (no scene nodes; SaveV3 optional block "exploration_4t", strict).
##  - discoveries: claimed / partially claimed discovery points (Frontier feature discoveries
##    "dsc_*", handcrafted world discoveries "wd_*", and the 4Q caches through ExperienceState),
##    seen (map / codex) registration, partial pickup when the bag is full (nothing duplicates);
##  - shortcuts opened (cut root, mined wall, ancient door, repaired bridge);
##  - player waypoints (name, icon, colour, position, layer, one active);
##  - feature suppression: features overlapping a player structure when the save first met 4T
##    (legacy migration) stay off for good, so nothing is ever built on top of an old base;
##  - feature_version (1). The owning GameState1B is held weakly (no RefCounted cycle).

const VERSION := 1
const SAVE_KEYS := ["version", "feature_version", "claimed", "pending", "seen", "shortcuts", "waypoints",
	"active_waypoint", "suppressed", "next_waypoint", "migrated"]
const MAX_WAYPOINTS := 24
const WAYPOINT_ICONS := ["pin", "flag", "star", "camp", "cave", "ore", "danger", "home"]
const WAYPOINT_COLORS := ["cyan", "mint", "amber", "magenta", "violet", "white"]
const WAYPOINT_LAYERS := ["surface", "underwater", "underground_l1", "underground_l2", "underground_l3",
	"underground_l4", "underground_l5"]
const MAX_NAME := 24
## Handcrafted Phase 4T world discoveries (core world, water and caves), stable ids "wd_*".
const WORLD_DISCOVERIES := {
	"wd_root_trace": {"type": "guardian_trace", "name": "Brood Silk Trail", "layer": "surface", "position": [33.0, 0.0, -24.0],
		"guardian": "vespara", "reward": {}, "biome": "giant_root_forest"},
	"wd_wetland_habitat": {"type": "creature_habitat", "name": "Moth Lily Habitat", "layer": "surface", "position": [50.5, 0.0, -21.0],
		"reward": {"creature_feed_pellet": 2}, "biome": "biolum_wetlands"},
	"wd_highland_trace": {"type": "guardian_trace", "name": "Shattered Crystal Plates", "layer": "surface", "position": [55.0, 0.0, -9.0],
		"guardian": "kryolith", "reward": {}, "biome": "crystal_highlands"},
	"wd_reef_vent": {"type": "research_specimen", "name": "Glow Reef Oxygen Vent", "layer": "underwater", "position": [52.0, 0.0, -46.0],
		"reward": {"bio_filament": 2, "luminous_tissue": 1}, "biome": "shallow_glow_reef", "cond": "dive"},
	"wd_sunken_ruin": {"type": "ancient_tech", "name": "Sunken Ruin Plinth", "layer": "underwater", "position": [53.5, 0.0, -64.5],
		"reward": {"proto_tech_fragment": 1, "ancient_circuit": 1}, "biome": "abyssal_root_caverns", "cond": "dive"},
	"wd_abyss_trace": {"type": "guardian_trace", "name": "Leviathan Scale Marks", "layer": "underwater", "position": [50.5, 0.0, -76.0],
		"guardian": "neravoss", "reward": {}, "biome": "crystal_abyss", "cond": "dive"},
}

## Phase 4T cave discoveries, one per underground layer, placed in an existing room of the seeded
## layer (CaveGenerator v1 is not changed): ids "cdsc_l1".."cdsc_l5".
const CAVE_DISCOVERIES := {
	"cdsc_l1": {"layer": "underground_l1", "type": "rare_mineral", "name": "Luminous Hall Prism Seam", "kinds": ["main"],
		"reward": {"crystal_fragment": 3, "ore_violet": 2}, "cond": ""},
	"cdsc_l2": {"layer": "underground_l2", "type": "creature_habitat", "name": "Spore-Weaver Roost", "kinds": ["resource", "safe"],
		"reward": {"creature_feed_pellet": 3, "mycelium_cluster": 2}, "cond": ""},
	"cdsc_l3": {"layer": "underground_l3", "type": "research_specimen", "name": "Pearl Grotto Specimen", "kinds": ["secret", "main"],
		"reward": {"bio_filament": 2, "luminous_tissue": 1}, "cond": ""},
	"cdsc_l4": {"layer": "underground_l4", "type": "lost_equipment", "name": "Abandoned Mining Station", "kinds": ["safe", "secret"],
		"reward": {"repair_kit": 1, "steel_plate": 2, "battery": 2}, "cond": ""},
	"cdsc_wf": {"layer": "underground_l1", "type": "scenic_landmark", "name": "Mistfall Grotto Spring", "kinds": ["waterfall"],
		"reward": {"cavern_prism": 2, "crystal_fragment": 2}, "cond": ""},
	"cdsc_l5": {"layer": "underground_l5", "type": "ancient_inscription", "name": "Archive Wall Glyphs", "kinds": ["entry", "research"],
		"reward": {"ancient_circuit": 1, "crystal_fragment": 2}, "cond": "flashlight"},
}

var _gs_ref: WeakRef = null
var feature_version := FrontierFeatures.FEATURE_VERSION
var claimed: Dictionary = {}        # id -> true (fully claimed)
var pending: Dictionary = {}        # id -> {item: count} still waiting (bag was full)
var seen: Dictionary = {}           # id -> true (registered on map / codex)
var shortcuts: Dictionary = {}      # shortcut id -> true (opened)
var waypoints: Array = []           # [{id, name, icon, color, x, y, z, layer}]
var active_waypoint := ""
var suppressed: Dictionary = {}     # feature id -> true
var next_waypoint := 1
var migrated := true
var _circle_cache: Array = []
var _circle_key := ""


func _init(p_gs = null) -> void:
	bind(p_gs)


func bind(p_gs) -> void:
	_gs_ref = weakref(p_gs) if p_gs != null else null


func _gs():
	return _gs_ref.get_ref() if _gs_ref != null else null


func reset() -> void:
	feature_version = FrontierFeatures.FEATURE_VERSION
	claimed.clear()
	pending.clear()
	seen.clear()
	shortcuts.clear()
	waypoints.clear()
	active_waypoint = ""
	suppressed.clear()
	next_waypoint = 1
	migrated = true
	_circle_key = ""


# --- Features ---------------------------------------------------------------------------------

## Feature of a Frontier chunk (deterministic), or {} when none / suppressed.
func feature_at(cx: int, cz: int) -> Dictionary:
	var gs = _gs()
	if gs == null or gs.frontier == null:
		return {}
	if not FrontierState.has_frontier_floor(cx, cz):
		return {}
	var spec: Dictionary = gs.frontier.generate_chunk_spec(cx, cz)
	var f := FrontierFeatures.feature_for(spec, gs.frontier.world_seed)
	if f.is_empty() or suppressed.has(String(f.id)):
		return {}
	return f


## Does a feature's solid footprint touch any placed outpost structure (surface)?
static func feature_hits_structures(f: Dictionary, outpost) -> bool:
	if outpost == null:
		return false
	var rects := FrontierFeatures.solid_rects(f)
	var area: Rect2 = (f.rect as Rect2).grow(0.5)
	for sid in outpost.structures:
		var st: Dictionary = outpost.structures[sid]
		if String(st.get("layer_id", "surface")) != "surface":
			continue
		var p: Vector3 = st.position
		var md: Dictionary = outpost.module_def(String(st.module_id))
		var sz: Array = md.get("footprint", [1.2, 1.0])
		var half := Vector2(float(sz[0]), float(sz[1] if sz.size() > 1 else sz[0])) * 0.5 + Vector2(0.4, 0.4)
		var srect := Rect2(p.x - half.x, p.z - half.y, half.x * 2.0, half.y * 2.0)
		if area.intersects(srect):
			return true
		for r in rects:
			if (r as Rect2).intersects(srect):
				return true
	return false


## Legacy migration (a save without this block): suppress every feature that would land on a
## structure the player already built. Runs once; recorded in the save.
func migrate_legacy(gs) -> void:
	if migrated or gs == null:
		migrated = true
		return
	migrated = true
	if gs.outpost == null or gs.frontier == null:
		return
	var chunks := {}
	for sid in gs.outpost.structures:
		var st: Dictionary = gs.outpost.structures[sid]
		var p: Vector3 = st.position
		if not FrontierState.is_in_frontier(p):
			continue
		var c := FrontierState.world_to_chunk(p)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				chunks[Vector2i(c.x + dx, c.y + dz)] = true
	for c in chunks:
		var cc: Vector2i = c
		if not FrontierState.has_frontier_floor(cc.x, cc.y):
			continue
		var spec: Dictionary = gs.frontier.generate_chunk_spec(cc.x, cc.y)
		var f := FrontierFeatures.feature_for(spec, gs.frontier.world_seed)
		if not f.is_empty() and feature_hits_structures(f, gs.outpost):
			suppressed[String(f.id)] = true


## Keep-out circles for Build Mode (surface): every feature in discovered chunks and their
## neighbours, so a new building never lands on terrain features.
func protected_circles() -> Array:
	var out: Array = []
	var gs = _gs()
	if gs == null or gs.frontier == null or gs.frontier.world_seed <= 0:
		return out
	var cache_key := "%d|%d|%d" % [gs.frontier.world_seed, gs.frontier.discovered.size(), suppressed.size()]
	if cache_key == _circle_key:
		return _circle_cache
	var done := {}
	for k in gs.frontier.discovered:
		var parts := String(k).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cz := int(parts[1])
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := Vector2i(cx + dx, cz + dz)
				if done.has(key):
					continue
				done[key] = true
				var f := feature_at(key.x, key.y)
				if f.is_empty():
					continue
				var r: Rect2 = f.rect
				out.append({"x": r.get_center().x, "z": r.get_center().y, "r": r.size.length() * 0.5 + 0.3,
					"id": String(f.id), "reason": "Keep clear of the %s" % String(f.variant).replace("_", " ")})
	_circle_key = cache_key
	_circle_cache = out
	return out


# --- Discoveries ------------------------------------------------------------------------------

## Discovery definition by id: feature discoveries are rebuilt from the seed; world ones are constants.
func discovery_def(id: String) -> Dictionary:
	if WORLD_DISCOVERIES.has(id):
		var w: Dictionary = (WORLD_DISCOVERIES[id] as Dictionary).duplicate(true)
		w["id"] = id
		var p: Array = w.position
		w.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if not w.has("cond"):
			w["cond"] = String(FrontierFeatures.DISCOVERY_TYPES[String(w.type)].cond)
		if not w.has("info"):
			var g := String(w.get("guardian", ""))
			w["info"] = String(FrontierFeatures.TRACE_TEXT[g]) if g != "" else String(FrontierFeatures.DISCOVERY_TYPES[String(w.type)].codex)
		w["tier"] = 2
		return w
	if CAVE_DISCOVERIES.has(id):
		var gs0 = _gs()
		if gs0 == null or gs0.ug == null:
			return {}
		var cd: Dictionary = CAVE_DISCOVERIES[id]
		var lid := String(cd.layer)
		var spec := CaveGenerator.generate_layer(gs0.ug.world_seed if gs0.ug.world_seed > 0 else FrontierState.DEFAULT_SEED, lid)
		var pos := Vector3.INF
		for kind in cd.kinds:
			for r in spec.get("rooms", []):
				if String(r.kind) == String(kind) and pos == Vector3.INF:
					var rc := (r.rect as Rect2).get_center()
					pos = Vector3(rc.x + 1.2, CaveGenerator.layer_y(lid), rc.y + 1.2)
		if pos == Vector3.INF:
			return {}
		return {"id": id, "type": String(cd.type), "name": String(cd.name), "layer": lid, "position": pos,
			"reward": (cd.reward as Dictionary).duplicate(), "cond": String(cd.cond), "tier": 2, "biome": "underground",
			"info": String(FrontierFeatures.DISCOVERY_TYPES[String(cd.type)].codex)}
	if id.begins_with("dsc_"):
		var parts := id.split("_")
		if parts.size() != 4:
			return {}
		var f := feature_at(int(parts[1]), int(parts[2]))
		for d in f.get("discoveries", []):
			if String(d.id) == id:
				return d
	return {}


## Why a discovery cannot be claimed right now ("" = it can).
func claim_block(def: Dictionary) -> String:
	var gs = _gs()
	if gs == null:
		return "No game state"
	match String(def.get("cond", "")):
		"flashlight":
			if not bool(gs.flashlight_on):
				return "Too dark to read: switch on the flashlight [F]"
		"rain":
			if gs.planet == null or not (gs.planet.is_raining() or gs.planet.spore_wind_blowing()):
				return "Closed bloom: it opens in rain or spore wind"
		"mining":
			if gs.res4j == null or gs.res4j.tool_tier("mining") < 1:
				return "Requires a Mining Tool"
		"mining2":
			if gs.res4j == null or gs.res4j.tool_tier("mining") < 2:
				return "Requires a Reinforced Mining Tool (Tier 2)"
		"cutting":
			if gs.res4j == null or gs.res4j.tool_tier("cutting") < 1:
				return "Requires a Cutting Tool"
		"dive":
			if gs.uw == null or not bool(gs.uw.diving):
				return "Dive [V] to reach it"
	return ""


func is_claimed(id: String) -> bool:
	return claimed.has(id)


## Register a discovery on the map / codex (seen) without claiming it. True when new.
func mark_seen(id: String) -> bool:
	if seen.has(id) or discovery_def(id).is_empty():
		return false
	seen[id] = true
	return true


## Claim a discovery: grants what fits in the bag; what does not stays pending (claim again later).
## Returns {ok, id, name, granted, left, info, reason}.
func claim(id: String) -> Dictionary:
	if claimed.has(id):
		return {"ok": false, "reason": "Already claimed", "id": id}
	var def := discovery_def(id)
	if def.is_empty():
		return {"ok": false, "reason": "Unknown discovery", "id": id}
	var block := claim_block(def)
	if block != "":
		return {"ok": false, "reason": block, "id": id}
	var gs = _gs()
	var want: Dictionary = (pending[id] as Dictionary).duplicate() if pending.has(id) else (def.get("reward", {}) as Dictionary).duplicate()
	var granted := {}
	var left := {}
	for iid in want:
		var n := int(want[iid])
		if n <= 0:
			continue
		var rest: int = gs.bag.add(String(iid), n)
		if n - rest > 0:
			granted[String(iid)] = n - rest
		if rest > 0:
			left[String(iid)] = rest
	seen[id] = true
	if left.is_empty():
		pending.erase(id)
		claimed[id] = true
	else:
		pending[id] = left
	return {"ok": true, "id": id, "name": String(def.get("name", id)), "granted": granted, "left": left,
		"info": String(def.get("info", "")), "type": String(def.get("type", "")), "complete": left.is_empty()}


# --- Shortcuts --------------------------------------------------------------------------------

func is_open(sc_id: String) -> bool:
	return shortcuts.has(sc_id)


## Opens a shortcut when the requirement is met. need: "" (by hand), "cutting", "mining",
## "repair" (2 Alien wood from the bag).
func open_shortcut(sc_id: String, need: String) -> Dictionary:
	if shortcuts.has(sc_id):
		return {"ok": false, "reason": "Already open"}
	var gs = _gs()
	if gs == null:
		return {"ok": false, "reason": "No game state"}
	match need:
		"cutting":
			if gs.res4j == null or gs.res4j.tool_tier("cutting") < 1:
				return {"ok": false, "reason": "Requires a Cutting Tool"}
		"mining":
			if gs.res4j == null or gs.res4j.tool_tier("mining") < 1:
				return {"ok": false, "reason": "Requires a Mining Tool"}
		"repair":
			if gs.bag.count("alien_wood") < 2:
				return {"ok": false, "reason": "Needs 2 Alien wood"}
			gs.bag.remove({"alien_wood": 2})
	shortcuts[sc_id] = true
	return {"ok": true}


# --- Waypoints --------------------------------------------------------------------------------

static func valid_coord(v: float) -> bool:
	return is_finite(v) and absf(v) <= 1200.0


func add_waypoint(name: String, pos: Vector3, layer := "surface", icon := "pin", color := "cyan") -> Dictionary:
	if waypoints.size() >= MAX_WAYPOINTS:
		return {"ok": false, "reason": "Waypoint limit reached (%d)" % MAX_WAYPOINTS}
	if not valid_coord(pos.x) or not valid_coord(pos.y) or not valid_coord(pos.z):
		return {"ok": false, "reason": "Invalid position"}
	if not WAYPOINT_LAYERS.has(layer) or not WAYPOINT_ICONS.has(icon) or not WAYPOINT_COLORS.has(color):
		return {"ok": false, "reason": "Invalid waypoint style"}
	var nm := name.strip_edges().left(MAX_NAME)
	if nm == "":
		nm = "Waypoint %d" % next_waypoint
	var id := "wp_%d" % next_waypoint
	next_waypoint += 1
	waypoints.append({"id": id, "name": nm, "icon": icon, "color": color,
		"x": snappedf(pos.x, 0.01), "y": snappedf(pos.y, 0.01), "z": snappedf(pos.z, 0.01), "layer": layer})
	if active_waypoint == "":
		active_waypoint = id
	return {"ok": true, "id": id}


func _wp_index(id: String) -> int:
	for i in waypoints.size():
		if String(waypoints[i].id) == id:
			return i
	return -1


func waypoint(id: String) -> Dictionary:
	var i := _wp_index(id)
	return waypoints[i] if i >= 0 else {}


func remove_waypoint(id: String) -> bool:
	var i := _wp_index(id)
	if i < 0:
		return false
	waypoints.remove_at(i)
	if active_waypoint == id:
		active_waypoint = String(waypoints[0].id) if not waypoints.is_empty() else ""
	return true


func set_active(id: String) -> bool:
	if id != "" and _wp_index(id) < 0:
		return false
	active_waypoint = id
	return true


func edit_waypoint(id: String, name: String, icon: String, color: String) -> bool:
	var i := _wp_index(id)
	if i < 0 or not WAYPOINT_ICONS.has(icon) or not WAYPOINT_COLORS.has(color):
		return false
	var nm := name.strip_edges().left(MAX_NAME)
	if nm != "":
		waypoints[i].name = nm
	waypoints[i].icon = icon
	waypoints[i].color = color
	return true


## Distance (m, XZ) and compass bearing (deg, 0 = north / -Z, clockwise) from `from` to the
## active waypoint; {} when none.
func active_guidance(from: Vector3) -> Dictionary:
	var wp := waypoint(active_waypoint)
	if wp.is_empty():
		return {}
	var dx := float(wp.x) - from.x
	var dz := float(wp.z) - from.z
	if String(wp.layer) == "surface":
		# Sprint 2: the overworld wraps, so guide along the shortest way round the planet.
		var wd := WorldWrap.wrapped_delta_xz(Vector2(from.x, from.z), Vector2(float(wp.x), float(wp.z)))
		dx = wd.x
		dz = wd.y
	var bearing := fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)
	return {"id": String(wp.id), "name": String(wp.name), "distance": Vector2(dx, dz).length(), "bearing": bearing,
		"layer": String(wp.layer)}


# --- Save -------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var c: Array = claimed.keys()
	c.sort()
	var sn: Array = seen.keys()
	sn.sort()
	var sc: Array = shortcuts.keys()
	sc.sort()
	var sp: Array = suppressed.keys()
	sp.sort()
	var pd := {}
	for k in pending:
		pd[k] = (pending[k] as Dictionary).duplicate()
	return {"version": VERSION, "feature_version": feature_version, "claimed": c, "pending": pd, "seen": sn,
		"shortcuts": sc, "waypoints": waypoints.duplicate(true), "active_waypoint": active_waypoint,
		"suppressed": sp, "next_waypoint": next_waypoint, "migrated": migrated}


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(int(v)) == float(v)


static func _id_list(a: Variant, prefixes: Array) -> bool:
	if not a is Array:
		return false
	var seen_ids := {}
	for v in a:
		if not v is String or seen_ids.has(v):
			return false
		var ok := false
		for p in prefixes:
			if String(v).begins_with(String(p)):
				ok = true
		if not ok:
			return false
		seen_ids[v] = true
	return true


## "" when the block is valid; otherwise the reason. Never changes this state.
func validate_dict(d: Variant) -> String:
	if not d is Dictionary:
		return "exploration_4t is not an object"
	for k in SAVE_KEYS:
		if not (d as Dictionary).has(k):
			return "exploration_4t missing %s" % k
	for k in d:
		if not SAVE_KEYS.has(k):
			return "exploration_4t unknown key %s" % k
	if not _whole(d.version) or int(d.version) != VERSION:
		return "exploration_4t version"
	if not _whole(d.feature_version) or int(d.feature_version) < 1 or int(d.feature_version) > FrontierFeatures.FEATURE_VERSION:
		return "exploration_4t feature_version %s" % str(d.feature_version)
	if not _id_list(d.claimed, ["dsc_", "wd_", "cdsc_"]) or not _id_list(d.seen, ["dsc_", "wd_", "cdsc_"]):
		return "exploration_4t discovery ids"
	if not _id_list(d.shortcuts, ["sc_"]) or not _id_list(d.suppressed, ["fx_"]):
		return "exploration_4t shortcut / feature ids"
	if not d.pending is Dictionary:
		return "exploration_4t pending"
	for k in d.pending:
		if not String(k).begins_with("dsc_") and not String(k).begins_with("wd_") and not String(k).begins_with("cdsc_"):
			return "exploration_4t pending id"
		if (d.claimed as Array).has(k):
			return "exploration_4t pending and claimed %s" % k
		var row: Variant = d.pending[k]
		if not row is Dictionary or (row as Dictionary).is_empty():
			return "exploration_4t pending row"
		for iid in row:
			if not _whole(row[iid]) or int(row[iid]) <= 0:
				return "exploration_4t pending count"
	if not d.waypoints is Array or (d.waypoints as Array).size() > MAX_WAYPOINTS:
		return "exploration_4t waypoints"
	var wp_ids := {}
	for w in d.waypoints:
		if not w is Dictionary or (w as Dictionary).size() != 8:
			return "exploration_4t waypoint keys"
		for k in ["id", "name", "icon", "color", "x", "y", "z", "layer"]:
			if not (w as Dictionary).has(k):
				return "exploration_4t waypoint keys"
		if not w.id is String or not String(w.id).begins_with("wp_") or wp_ids.has(w.id):
			return "exploration_4t waypoint id"
		wp_ids[w.id] = true
		if not w.name is String or String(w.name).length() > MAX_NAME or String(w.name).strip_edges() == "":
			return "exploration_4t waypoint name"
		if not WAYPOINT_ICONS.has(w.icon) or not WAYPOINT_COLORS.has(w.color) or not WAYPOINT_LAYERS.has(w.layer):
			return "exploration_4t waypoint style / layer"
		for k in ["x", "y", "z"]:
			if not (w[k] is int or w[k] is float) or not valid_coord(float(w[k])):
				return "exploration_4t waypoint coordinate"
	if not d.active_waypoint is String or (d.active_waypoint != "" and not wp_ids.has(d.active_waypoint)):
		return "exploration_4t active waypoint"
	if not _whole(d.next_waypoint) or int(d.next_waypoint) < 1:
		return "exploration_4t next_waypoint"
	for wid in wp_ids:
		if int(String(wid).trim_prefix("wp_")) >= int(d.next_waypoint):
			return "exploration_4t waypoint id ahead of next_waypoint"
	if not d.migrated is bool:
		return "exploration_4t migrated"
	return ""


func load_dict(d: Dictionary) -> void:
	feature_version = int(d.feature_version)
	claimed.clear()
	for k in d.claimed:
		claimed[String(k)] = true
	pending.clear()
	for k in d.pending:
		var row := {}
		for iid in d.pending[k]:
			row[String(iid)] = int(d.pending[k][iid])
		pending[String(k)] = row
	seen.clear()
	for k in d.seen:
		seen[String(k)] = true
	shortcuts.clear()
	for k in d.shortcuts:
		shortcuts[String(k)] = true
	waypoints.clear()
	for w in d.waypoints:
		waypoints.append({"id": String(w.id), "name": String(w.name), "icon": String(w.icon), "color": String(w.color),
			"x": float(w.x), "y": float(w.y), "z": float(w.z), "layer": String(w.layer)})
	active_waypoint = String(d.active_waypoint)
	suppressed.clear()
	for k in d.suppressed:
		suppressed[String(k)] = true
	next_waypoint = int(d.next_waypoint)
	migrated = bool(d.migrated)
	_circle_key = ""


func debug() -> Dictionary:
	return to_dict()
