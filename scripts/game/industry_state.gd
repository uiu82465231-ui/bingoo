class_name IndustryState
extends RefCounted
## Phase 4M industrial automation rules (no nodes, unit-testable).
##
## Buildings are OutpostState structures (placement, footprint, cost, layer);
## this object keeps their runtime state keyed by structure id (`ent`) and runs
## the logical factory in fixed 100 ms steps of whole milliseconds, in a fixed
## order (power -> machines -> belts -> flow parts -> inserters -> machine
## output -> storage/lifts -> drones -> research -> creature labor), so the
## same save and the same ticks always give the same result. Nothing here
## depends on chunks or visuals: the factory keeps running wherever the player is.
##
## Grid: logistics use 1 m cells (cell = floor(x), floor(z)). A building's
## forward is +X at rotation 0, +Z at 90 (OutpostState footprint convention).
## Energy is in J (1 W for 1000 ms = 1 J), power in W, all integers.
## SaveV3 block `industry_4m` (optional; strict restore).

const DEF_PATH := "res://data/definitions/industry_4m.json"
const ENG_DEF_PATH := "res://data/definitions/engineering_4p.json"
## rotation index (rot_deg / 90) -> forward cell offset.
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const MACHINE_STATUSES := ["Working", "Idle", "No Recipe", "Waiting for Input", "Output Full", "No Power",
	"Low Power", "Disabled", "Research Locked"]
const LEGACY_PROCESSORS := ["material_processor", "alloy_furnace", "bio_reactor"]
const LEGACY_STORAGE := ["field_storage", "underground_shelter", "emergency_supply_locker"]
const LAYER_ORDER := ["surface", "underground_l1", "underground_l2", "underground_l3", "underground_l4", "underground_l5"]
const SAVE_VERSION := 1
## 4W-02B: the "smelters & fabricators" the Cryo-Abyssal Machine Cooler names; other machines keep their speed.
const COOLED_MACHINES := ["industrial_smelter", "circuit_fabricator", "composite_fabricator", "ancient_tech_fabricator"]

var outpost: OutpostState
var db: ContentDB
var ug: UndergroundState = null
var reg: ResourceRegistry
var defs: Dictionary = {}
var defs_4p: Dictionary = {}
var _all_recipes_cache: Array = []
var _all_research_cache: Array = []
var ent: Dictionary = {}                 # structure id -> runtime Dictionary
var research_done: Dictionary = {}       # node id -> true
var research_active := ""
var research_ms := 0
var step := 0                            # fixed steps run so far (saved)
var stats := {"gen_j": 0, "used_j": 0, "charged_j": 0, "discharged_j": 0, "crafted": 0, "moved": 0}
var air: IndustryDrones                  # drones + cargo lifts (M5)
var labor: IndustryLabor                 # creature industrial labor (M4)
var analytics: FactoryAnalytics          # bounded 1m/5m/30m production & bottleneck metrics (4P P6)
## (layer_id) -> 0..1000 light level for solar collectors. Default: tuning values or live PlanetState.
var light_provider: Callable = Callable()
var _planet_ref: WeakRef = null
## 4W-02B: crafted Guardian industry upgrades are read live from here; nothing about them is saved in this block.
var _g4r_ref: WeakRef = null
var _acc_ms := 0
var _topo_rev := -1
var _cells: Dictionary = {}              # "layer|x|z" -> sid
var _cells_of: Dictionary = {}           # sid -> Array[Vector2i]
var _links: Dictionary = {}              # conveyor_link entry sid -> exit sid
var _nets: Array = []                    # [{id, sids: [..], gens, batts, cons, controller}]
var _net_of: Dictionary = {}             # sid -> net index
var _sat: Dictionary = {}                # consumer sid -> per-mille satisfaction of the last step
var _net_stats: Array = []               # per network: last step numbers (UI)


func _init(p_outpost: OutpostState, p_db: ContentDB = null) -> void:
	outpost = p_outpost
	db = p_db
	_load_defs()
	reg = ResourceRegistry.load_default()
	air = IndustryDrones.new(self)
	labor = IndustryLabor.new(self)
	analytics = FactoryAnalytics.new(self)
	reset()


func _load_defs() -> void:
	if FileAccess.file_exists(DEF_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
		if parsed is Dictionary:
			defs = parsed
	if FileAccess.file_exists(ENG_DEF_PATH):
		var p4: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENG_DEF_PATH))
		if p4 is Dictionary:
			defs_4p = p4
	_all_recipes_cache = []
	_all_recipes_cache.append_array(defs.get("recipes", []))
	_all_recipes_cache.append_array(defs_4p.get("recipes", []))
	_all_research_cache = []
	_all_research_cache.append_array(defs.get("research", []))
	_all_research_cache.append_array(defs_4p.get("research", []))


func reset() -> void:
	ent = {}
	research_done = {}
	research_active = ""
	research_ms = 0
	step = 0
	stats = {"gen_j": 0, "used_j": 0, "charged_j": 0, "discharged_j": 0, "crafted": 0, "moved": 0}
	_acc_ms = 0
	_topo_rev = -1
	_sat = {}
	air.reset()
	labor.reset()
	if analytics != null:
		analytics.reset()


func tune(key: String, fallback: Variant) -> Variant:
	return (defs.get("tuning", {}) as Dictionary).get(key, fallback)


# --- Definitions ---------------------------------------------------------------------------

func bdef(mid: String) -> Dictionary:
	var b4m: Dictionary = defs.get("buildings", {})
	if b4m.has(mid):
		return b4m[mid]
	return (defs_4p.get("buildings", {}) as Dictionary).get(mid, {})


func is_industrial(mid: String) -> bool:
	return (defs.get("buildings", {}) as Dictionary).has(mid) or (defs_4p.get("buildings", {}) as Dictionary).has(mid)


func kind_of(sid: String) -> String:
	_check_cache()
	var k = _kind_cache.get(sid)
	if k != null:
		return k
	k = _kind_uncached(sid)
	if k != "":
		_kind_cache[sid] = k
	return k


func _kind_uncached(sid: String) -> String:
	if not outpost.structures.has(sid):
		return ""
	var mid := String(outpost.structures[sid].module_id)
	if is_industrial(mid):
		return String(bdef(mid).get("kind", ""))
	if LEGACY_PROCESSORS.has(mid):
		return "legacy_processor"
	if LEGACY_STORAGE.has(mid):
		return "legacy_storage"
	if OutpostState.is_power_module(mid):
		return "legacy_power"
	return "legacy"


func recipe(rid: String) -> Dictionary:
	for r in _all_recipes_cache:
		if String(r.id) == rid:
			return r
	return {}


func recipes_for(mid: String) -> Array:
	var out: Array = []
	for r in _all_recipes_cache:
		if (r.machines as Array).has(mid):
			out.append(r)
	return out


func research_node(nid: String) -> Dictionary:
	for n in _all_research_cache:
		if String(n.id) == nid:
			return n
	return {}


func research_nodes() -> Array:
	return _all_research_cache


func item_name(iid: String) -> String:
	if db != null and db.has_item(iid):
		return String(db.item(iid).get("name", iid))
	return iid


func item_category(iid: String) -> String:
	if reg != null and reg.has_resource(iid):
		return String(reg.resource(iid).get("category", "misc"))
	return "misc"


## Buildings shown in Build Mode for a category ("" = all), in data order.
func buildings_in(category: String, underground: bool) -> Array:
	var out: Array = []
	for src in [defs.get("buildings", {}), defs_4p.get("buildings", {})]:
		for bid in (src as Dictionary):
			var b: Dictionary = bdef(String(bid))
			if category != "" and String(b.category) != category:
				continue
			if underground and not bool(b.get("underground_allowed", true)):
				continue
			out.append(String(bid))
	return out


func categories() -> Array:
	return defs.get("categories", [])


# --- Research gating --------------------------------------------------------------------------

func is_unlocked(mid: String) -> bool:
	if not is_industrial(mid):
		return true
	var r := String(bdef(mid).get("research", ""))
	return r == "" or research_done.has(r)


func recipe_unlocked(rid: String) -> bool:
	var r := String(recipe(rid).get("research", ""))
	return r == "" or research_done.has(r)


func milestone_met(ms: String) -> bool:
	match ms:
		"":
			return true
		"reached_l4":
			return ug != null and (ug.discovered_layers.has("underground_l4") or ug.current_layer == "underground_l4")
		"aethron_defeated":
			# The Ancient Technology Core recovered from Aethron: a milestone, never spent.
			return ug != null and (ug.aethron_core_claimed or ug.aethron_defeated)
	return false


## Why a research node cannot start ("" = it can).
func research_block(nid: String) -> String:
	var n := research_node(nid)
	if n.is_empty():
		return "Unknown research"
	if research_done.has(nid):
		return "Already researched"
	if research_active != "":
		return "Researching %s" % String(research_node(research_active).get("name", research_active))
	for d in n.deps:
		if not research_done.has(String(d)):
			return "Needs %s first" % String(research_node(String(d)).get("name", d))
	if not milestone_met(String(n.milestone)):
		return "Needs the Ancient Technology Core (defeat Aethron)" if String(n.milestone) == "aethron_defeated" else "Reach the Abyssal Mineral Depths (L-4) first"
	if research_stations().is_empty():
		return "Build a Research Station"
	var miss := _research_missing(n)
	if miss != "":
		return "Station needs: %s" % miss
	return ""


func research_stations() -> Array[String]:
	var out: Array[String] = []
	for sid in _sorted_sids():
		if kind_of(sid) == "research":
			out.append(sid)
	return out


func _research_missing(n: Dictionary) -> String:
	var parts := PackedStringArray()
	for iid: String in n.cost:
		var have := 0
		for sid in research_stations():
			have += (ent[sid].inv as Inventory).count(iid)
		if have < int(n.cost[iid]):
			parts.append("%d %s" % [int(n.cost[iid]) - have, item_name(iid)])
	return ", ".join(parts)


## Start a research node: the cost is taken from the Research Stations' input slots.
func start_research(nid: String) -> String:
	_ensure_topology()
	var why := research_block(nid)
	if why != "":
		return why
	var n := research_node(nid)
	for iid: String in n.cost:
		var left := int(n.cost[iid])
		for sid in research_stations():
			var inv: Inventory = ent[sid].inv
			var take := mini(left, inv.count(iid))
			if take > 0:
				inv.remove({iid: take})
				left -= take
	research_active = nid
	research_ms = 0
	return ""


func cancel_research() -> void:
	# The materials were spent when it started; cancelling keeps progress at zero (stated in the UI).
	research_active = ""
	research_ms = 0


# --- Grid & topology --------------------------------------------------------------------------

static func rot_index(rot_deg: float) -> int:
	return posmod(int(round(rot_deg / 90.0)), 4)


static func fwd(rot_deg: float) -> Vector2i:
	return DIRS[rot_index(rot_deg)]


## Snap a building centre to the 1 m grid (odd cell counts sit on cell centres,
## even counts on cell corners).
func snap(mid: String, pos: Vector3) -> Vector3:
	if not is_industrial(mid):
		return pos
	var n := int(bdef(mid).get("cells", 1))
	var off := 0.5 if n % 2 == 1 else 0.0
	return Vector3(floor(pos.x - off + 0.5) + off, pos.y, floor(pos.z - off + 0.5) + off)


static func snap_rot(rot_deg: float) -> float:
	return float(rot_index(rot_deg) * 90)


func cells_of_structure(s: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var mid := String(s.module_id)
	var p: Vector3 = s.position
	if is_industrial(mid):
		var n := int(bdef(mid).get("cells", 1))
		var x0 := int(floor(p.x - float(n) * 0.5 + 0.5))
		var z0 := int(floor(p.z - float(n) * 0.5 + 0.5))
		for i in n:
			for j in n:
				out.append(Vector2i(x0 + i, z0 + j))
		return out
	# Legacy outpost module: every cell whose centre lies in its rotated footprint.
	var fp_arr: Array = outpost.module_def(mid).get("footprint", [1.2, 1.0])
	var corners := OutpostState._footprint_corners(p, Vector2(float(fp_arr[0]), float(fp_arr[1])), float(s.rotation_deg))
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for c in corners:
		mn = mn.min(c)
		mx = mx.max(c)
	for x in range(int(floor(mn.x)), int(floor(mx.x)) + 1):
		for z in range(int(floor(mn.y)), int(floor(mx.y)) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, z + 0.5), PackedVector2Array(corners)):
				out.append(Vector2i(x, z))
	if out.is_empty():
		out.append(Vector2i(int(floor(p.x)), int(floor(p.z))))
	return out


static func _ck(layer: String, c: Vector2i, elev := 0) -> String:
	return "%s|%d|%d|%d" % [layer, c.x, c.y, elev]


func at_cell(layer: String, c: Vector2i, elev := 0) -> String:
	return String(_cells.get(_ck(layer, c, elev), ""))


func layer_of(sid: String) -> String:
	return String(outpost.structures[sid].get("layer_id", "surface")) if outpost.structures.has(sid) else ""


func elev_of(sid: String) -> int:
	return int(outpost.structures[sid].get("elevation", 0)) if outpost.structures.has(sid) else 0


## Structure ids in creation order. Cached per outpost revision (and size, for
## loads that replace the dictionary): sorting every call cost ~3 us per building.
## Callers must not modify the returned array.
func _sorted_sids() -> Array:
	_check_cache()
	if _sids_cache_ok:
		return _sids_cache
	var ids := outpost.structures.keys()
	ids.sort_custom(func(a, b): return _sid_num(String(a)) < _sid_num(String(b)))
	_sids_cache = ids
	_sids_cache_ok = true
	return ids


var _cache_key := ""
var _sids_cache: Array = []
var _sids_cache_ok := false
var _kind_cache: Dictionary = {}


func _check_cache() -> void:
	var key := "%d:%d" % [outpost.rev, outpost.structures.size()]
	if key != _cache_key or _topo_rev == -1:
		_cache_key = key
		_sids_cache_ok = false
		_kind_cache = {}


static func _sid_num(sid: String) -> int:
	var i := sid.rfind("_")
	return int(sid.substr(i + 1)) if i >= 0 else 0


func _ensure_topology() -> void:
	if _topo_rev == outpost.rev:
		return
	_topo_rev = outpost.rev
	_cells = {}
	_cells_of = {}
	_links = {}
	# Runtime records follow the structures (new ones get defaults, removed ones go).
	for sid in ent.keys():
		if not outpost.structures.has(sid):
			ent.erase(sid)
	for sid in _sorted_sids():
		var s: Dictionary = outpost.structures[sid]
		if OutpostState.is_construction_module(String(s.module_id)):
			continue
		var cl := cells_of_structure(s)
		_cells_of[sid] = cl
		var el := int(s.get("elevation", 0))
		for c in cl:
			_cells[_ck(String(s.get("layer_id", "surface")), c, el)] = sid
		if not ent.has(sid):
			var e := make_entity(sid)
			if not e.is_empty():
				ent[sid] = e
	# Underground conveyor links: an entry pairs with the next link ahead (same facing & elevation).
	var exits := {}
	for sid in _sorted_sids():
		if kind_of(sid) != "conveyor_link" or exits.has(sid):
			continue
		var s: Dictionary = outpost.structures[sid]
		var f := fwd(float(s.rotation_deg))
		var c0: Vector2i = (_cells_of[sid] as Array)[0]
		var el := elev_of(sid)
		for k in range(2, int(bdef(String(s.module_id)).get("max_span", 5)) + 2):
			var o := at_cell(layer_of(sid), c0 + f * k, el)
			if o != "" and kind_of(o) == "conveyor_link" and rot_index(float(outpost.structures[o].rotation_deg)) == rot_index(float(s.rotation_deg)):
				_links[sid] = o
				exits[o] = true
				break
	_build_power_networks()
	air.on_topology()


## Rebuild the grid / networks / runtime records now if the outpost changed.
func refresh() -> void:
	_ensure_topology()


func make_entity(sid: String) -> Dictionary:
	var s: Dictionary = outpost.structures[sid]
	var mid := String(s.module_id)
	match kind_of(sid):
		"machine":
			var recs := recipes_for(mid)
			var first := ""
			for r in recs:
				if recipe_unlocked(String(r.id)):
					first = String(r.id)
					break
			return {"recipe": first, "inb": {}, "outb": {}, "progress_ms": 0, "status": "Idle", "enabled": true, "crafted": 0, "auto_out": true}
		"conveyor", "conveyor_link":
			return {"items": []}
		"inserter":
			return {"held": "", "t_ms": 0, "filter": "", "status": "Idle"}
		"flow":
			return {"buf": [], "rr": 0, "filter": "", "filter_cat": "", "open": true, "threshold": 0}
		"storage":
			var b := bdef(mid)
			return {"inv": Inventory.new(db, int(b.get("slots", 8))), "filter": [], "reserve": {}, "max": {}, "priority": 5}
		"generator":
			var gb := bdef(mid)
			return {"fuel": Inventory.new(db, int(gb.get("fuel_slots", gb.get("slots", 0)))), "burn_j": 0, "on": true, "out_w": 0}
		"battery":
			return {"charge_j": 0}
		"power_controller":
			var cb := bdef(mid)
			var def_pct := int(cb.get("reserve_pct", int(round(float(tune("battery_reserve_fraction", 0.2)) * 100.0))))
			return {"reserve_pct": def_pct}
		"power_switch":
			return {"closed": true}
		"power_node", "drone_pad", "vehicle_workshop":
			return {}
		"research":
			return {"inv": Inventory.new(db, int(bdef(mid).get("slots", 8)))}
		"drone_station":
			return {"inv": Inventory.new(db, int(bdef(mid).get("slots", 12))), "docks": []}
		"lift":
			return {"inv": Inventory.new(db, int(bdef(mid).get("slots", 12))), "target_layer": "", "transit": [], "transit_ms": 0, "transit_to": "", "status": "Idle"}
		"item_lift":
			return {"in_buf": [], "transit": [], "out_buf": [], "t_ms": 0, "dir": String(bdef(mid).get("direction", "up")), "status": "Idle"}
		"legacy_processor":
			return {"partial": {}}
	return {}


# --- Power networks ----------------------------------------------------------------------------

func bind_planet(p: Object) -> void:
	_planet_ref = weakref(p) if p != null else null


func bind_guardian4r(g4r: GuardianProgression4R) -> void:
	_g4r_ref = weakref(g4r) if g4r != null else null


func _g4r() -> GuardianProgression4R:
	return _g4r_ref.get_ref() as GuardianProgression4R if _g4r_ref != null else null


## +% output of one generator module from crafted Guardian upgrades (0 for every other module).
func _gen_bonus_pct(mid: String) -> int:
	var g := _g4r()
	if g == null:
		return 0
	match mid:
		"biofuel_generator":
			return g.bio_power_bonus_pct()
		"crystal_resonance_gen":
			return g.crystal_power_bonus_pct()
	return 0


## Processing rate of one machine in percent (100 = rated speed).
func machine_speed_pct(sid: String) -> int:
	var g := _g4r()
	if g == null or not String(outpost.structures[sid].module_id) in COOLED_MACHINES:
		return 100
	return 100 + g.machine_speed_bonus_pct()


func toggle_power_switch(sid: String) -> bool:
	_ensure_topology()
	if not ent.has(sid) or kind_of(sid) != "power_switch":
		return false
	ent[sid].closed = not bool(ent[sid].closed)
	_topo_rev = -1
	_ensure_topology()
	return bool(ent[sid].closed)


func _link_m(sid: String) -> float:
	match kind_of(sid):
		"generator", "battery", "power_node", "power_controller":
			return float(bdef(String(outpost.structures[sid].module_id)).get("link_m", 3.0))
		"power_switch":
			if ent.has(sid) and not bool(ent[sid].get("closed", true)):
				return 0.0
			return float(bdef(String(outpost.structures[sid].module_id)).get("link_m", 6.0))
		"legacy_power":
			return 3.0
	return 0.0


func is_consumer(sid: String) -> bool:
	if not outpost.structures.has(sid):
		return false
	var mid := String(outpost.structures[sid].module_id)
	return is_industrial(mid) and float(bdef(mid).get("power_kw", 0.0)) > 0.0


func power_w(sid: String) -> int:
	return int(round(float(bdef(String(outpost.structures[sid].module_id)).get("power_kw", 0.0)) * 1000.0))


func _pos2(sid: String) -> Vector2:
	var p: Vector3 = outpost.structures[sid].position
	return Vector2(p.x, p.z)


## Distance from a node to a building's footprint edge (cells), so big machines link from their side.
func _reach(node_sid: String, other: String) -> float:
	var n := 1
	var mid := String(outpost.structures[other].module_id)
	if is_industrial(mid):
		n = int(bdef(mid).get("cells", 1))
	var d := _pos2(node_sid) - _pos2(other)
	var h := float(n) * 0.5
	var q := Vector2(maxf(absf(d.x) - h, 0.0), maxf(absf(d.y) - h, 0.0))
	return q.length()


func _build_power_networks() -> void:
	_nets = []
	_net_of = {}
	var nodes: Array = []
	for sid in _sorted_sids():
		if _link_m(sid) > 0.0:
			nodes.append(sid)
	# Union-find over node-to-node links (same layer, within the longer of the two ranges).
	var parent := {}
	for a in nodes:
		parent[a] = a
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			var a: String = nodes[i]
			var b: String = nodes[j]
			if layer_of(a) != layer_of(b):
				continue
			if _pos2(a).distance_to(_pos2(b)) <= maxf(_link_m(a), _link_m(b)) + 0.01:
				var ra := _find(parent, a)
				var rb := _find(parent, b)
				if ra != rb:
					if _sid_num(ra) < _sid_num(rb):
						parent[rb] = ra
					else:
						parent[ra] = rb
	var root_idx := {}
	for a in nodes:
		var r := _find(parent, a)
		if not root_idx.has(r):
			root_idx[r] = _nets.size()
			_nets.append({"id": _nets.size(), "nodes": [], "gens": [], "batts": [], "cons": [], "controller": ""})
		var net: Dictionary = _nets[int(root_idx[r])]
		(net.nodes as Array).append(a)
		_net_of[a] = int(root_idx[r])
		match kind_of(a):
			"generator", "legacy_power":
				(net.gens as Array).append(a)
			"battery":
				(net.batts as Array).append(a)
			"power_controller":
				if String(net.controller) == "":
					net.controller = a
	# Consumers join the first network (lowest node id) whose node reaches them. They do not bridge networks.
	for sid in _sorted_sids():
		if not is_consumer(sid):
			continue
		for a in nodes:
			if layer_of(a) == layer_of(sid) and _reach(a, sid) <= _link_m(a) + 0.01:
				var ni := int(_net_of[a])
				_net_of[sid] = ni
				(_nets[ni].cons as Array).append(sid)
				break


static func _find(parent: Dictionary, a: String) -> String:
	var r := a
	while String(parent[r]) != r:
		r = String(parent[r])
	return r


func network_of(sid: String) -> int:
	_ensure_topology()
	return int(_net_of.get(sid, -1))


func networks() -> Array:
	_ensure_topology()
	return _nets


func net_stats() -> Array:
	return _net_stats


func satisfaction(sid: String) -> int:
	return int(_sat.get(sid, 0))


func light_level(layer: String) -> int:
	if light_provider.is_valid():
		return clampi(int(light_provider.call(layer)), 0, 1000)
	if _planet_ref != null:
		var pl = _planet_ref.get_ref()
		if pl != null and pl.has_method("solar_light_pm"):
			return clampi(int(pl.solar_light_pm(layer)), 0, 1000)
	if layer != "surface":
		return int(round(float(tune("light_underground", 0.0)) * 1000.0))
	return int(round(float(tune("light_surface", 0.25)) * 1000.0))


## Joules a consumer asks for this step (0 when it has nothing to do).
func _demand_j(sid: String, dt: int) -> int:
	var e: Dictionary = ent.get(sid, {})
	var want := false
	match kind_of(sid):
		"machine":
			want = bool(e.enabled) and _machine_can_run(sid)
		"conveyor", "conveyor_link":
			want = not (e.items as Array).is_empty()
		"inserter":
			want = String(e.held) != "" or _inserter_source_has(sid)
		"flow":
			want = not (e.buf as Array).is_empty()
		"research":
			want = research_active != ""
		"drone_station", "drone_pad":
			want = air.wants_charge(sid)
		"lift":
			want = not (e.transit as Array).is_empty()
		"item_lift":
			want = not (e.in_buf as Array).is_empty() or not (e.transit as Array).is_empty()
		_:
			want = false
	if not want:
		return 0
	return power_w(sid) * dt / 1000


func _gen_cap_j(sid: String, dt: int) -> int:
	var s: Dictionary = outpost.structures[sid]
	if kind_of(sid) == "legacy_power":
		var per := int(tune("legacy_power_unit_j_per_ms", 8))
		return mini(int(tune("legacy_power_unit_kw", 8)) * dt, int(s.power_ms) * per)
	var b := bdef(String(s.module_id))
	var e: Dictionary = ent[sid]
	if not bool(e.on):
		return 0
	var w := int(round(float(b.get("gen_kw", b.get("output_kw", 0.0))) * 1000.0))
	# Output only: fuel still holds the same joules, so a boosted generator burns it faster.
	var full := (w * dt / 1000) * (100 + _gen_bonus_pct(String(s.module_id))) / 100
	var pl_active := false
	if _planet_ref != null:
		var pl = _planet_ref.get_ref()
		if pl != null and int(pl.world_ms) > 0:
			pl_active = true
	match String(b.get("ambient", "")):
		"light":
			var lv := light_level(layer_of(sid))
			var eff_full := full * 1250 / 1000 if (pl_active and research_done.has("energy_solar")) else full
			return eff_full * lv / 1000
		"geothermal":
			if layer_of(sid) != String(b.get("only_layer", "underground_l4")):
				return 0
			return full * 1250 / 1000 if (pl_active and research_done.has("energy_geothermal")) else full
	if int(e.burn_j) >= full:
		return full
	var fuel_j := int(e.burn_j)
	var fuels: Dictionary = b.get("fuel", {})
	for st in (e.fuel as Inventory).stacks:
		fuel_j += int(fuels.get(String(st.item_id), 0)) * int(st.count)
		if fuel_j >= full:
			return full
	return fuel_j


## Take `j` joules from a generator (fuel is burned only for energy actually used).
func _gen_draw(sid: String, j: int) -> void:
	if j <= 0:
		return
	var s: Dictionary = outpost.structures[sid]
	if kind_of(sid) == "legacy_power":
		var per := int(tune("legacy_power_unit_j_per_ms", 8))
		s.power_ms = maxi(0, int(s.power_ms) - int(ceil(float(j) / float(per))))
		return
	var b := bdef(String(s.module_id))
	if String(b.get("ambient", "")) != "":
		return
	var e: Dictionary = ent[sid]
	var fuels: Dictionary = b.get("fuel", {})
	var inv: Inventory = e.fuel
	while int(e.burn_j) < j:
		var burned := false
		for st in inv.stacks:
			var iid := String(st.item_id)
			if int(fuels.get(iid, 0)) > 0:
				inv.remove({iid: 1})
				e.burn_j = int(e.burn_j) + int(fuels[iid])
				burned = true
				break
		if not burned:
			break
	e.burn_j = maxi(0, int(e.burn_j) - j)


## Capacity in joules, including crafted Guardian upgrades (UI, save validation and the power step).
func battery_cap(sid: String) -> int:
	var base := int(bdef(String(outpost.structures[sid].module_id)).get("capacity_j", 2000000))
	var g := _g4r()
	return base * (100 + (g.battery_cap_bonus_pct() if g != null else 0)) / 100


## One power step for every network: allocate by priority, burn fuel for what
## is used, charge/discharge batteries. Energy is conserved exactly:
## generated + discharged == used + charged.
func _power_step(dt: int) -> void:
	_sat = {}
	_net_stats = []
	for net in _nets:
		var cons: Array = []
		for sid in net.cons:
			var d := _demand_j(String(sid), dt)
			if d > 0:
				cons.append({"sid": String(sid), "d": d, "p": int(bdef(String(outpost.structures[sid].module_id)).get("priority", 5))})
			else:
				_sat[String(sid)] = 1000 if _net_of.has(String(sid)) else 0
		cons.sort_custom(func(a, b): return int(a.p) < int(b.p) or (int(a.p) == int(b.p) and _sid_num(String(a.sid)) < _sid_num(String(b.sid))))
		var gen_caps := {}
		var gen_total := 0
		for g in net.gens:
			var c := _gen_cap_j(String(g), dt)
			gen_caps[String(g)] = c
			gen_total += c
		var bat_out := {}
		var bat_total := 0
		var reserve_j := 0
		var ctrl := String(net.controller)
		for bt in net.batts:
			var bb := bdef(String(outpost.structures[bt].module_id))
			var cap_out := mini(int(ent[bt].charge_j), int(round(float(bb.get("discharge_kw", 30)) * 1000.0)) * dt / 1000)
			bat_out[String(bt)] = cap_out
			bat_total += cap_out
			if ctrl != "":
				reserve_j += battery_cap(String(bt)) * int(ent[ctrl].reserve_pct) / 100
		var charge_sum := 0
		for bt in net.batts:
			charge_sum += int(ent[bt].charge_j)
		# Allocate per priority group.
		var gen_left := gen_total
		var bat_left := bat_total
		var used_gen := 0
		var used_bat := 0
		var demand_total := 0
		var i := 0
		while i < cons.size():
			var p := int(cons[i].p)
			var grp: Array = []
			while i < cons.size() and int(cons[i].p) == p:
				grp.append(cons[i])
				i += 1
			var gd := 0
			for c in grp:
				gd += int(c.d)
			demand_total += gd
			# A Power Controller keeps the battery reserve for the essential tier (priority <= 4).
			var bat_ok := bat_left
			if ctrl != "" and p > 4:
				bat_ok = clampi(charge_sum - used_bat - reserve_j, 0, bat_left)
			var avail := gen_left + bat_ok
			var give := mini(avail, gd)
			var from_gen := mini(gen_left, give)
			var from_bat := give - from_gen
			gen_left -= from_gen
			bat_left -= from_bat
			used_gen += from_gen
			used_bat += from_bat
			var handed := 0
			for k in grp.size():
				var c: Dictionary = grp[k]
				var g := int(c.d) if give >= gd else (int(c.d) * give / gd)
				handed += g
				_sat[String(c.sid)] = 1000 if g >= int(c.d) else (g * 1000 / int(c.d))
			# Integer remainder of a fair split is simply not drawn (no phantom energy).
			var unspent := give - handed
			if unspent > 0:
				var back_bat := mini(unspent, from_bat)
				used_bat -= back_bat
				bat_left += back_bat
				used_gen -= unspent - back_bat
				gen_left += unspent - back_bat
		# Surplus generation charges batteries.
		var charged := 0
		for bt in net.batts:
			var bb := bdef(String(outpost.structures[bt].module_id))
			var room := battery_cap(String(bt)) - int(ent[bt].charge_j)
			var rate := int(round(float(bb.get("charge_kw", 20)) * 1000.0)) * dt / 1000
			var put := mini(mini(room, rate), gen_left)
			if put > 0:
				ent[bt].charge_j = int(ent[bt].charge_j) + put
				gen_left -= put
				charged += put
		used_gen += charged
		# Draw generators: free sources first, then the legacy Power Unit charge, then fuel.
		var need := used_gen
		for g in _gen_draw_order(net.gens):
			var take := mini(need, int(gen_caps[g]))
			_gen_draw(g, take)
			if kind_of(g) == "generator":
				ent[g].out_w = take * 1000 / maxi(1, dt)
			need -= take
		# Batteries discharge in id order: standard batteries first, emergency backup units only on shortage.
		var need_b := used_bat
		var std_batts: Array = []
		var emg_batts: Array = []
		for bt in net.batts:
			if bool(bdef(String(outpost.structures[bt].module_id)).get("emergency_only", false)):
				emg_batts.append(bt)
			else:
				std_batts.append(bt)
		for bt in std_batts + emg_batts:
			var take := mini(need_b, int(bat_out[String(bt)]))
			ent[bt].charge_j = int(ent[bt].charge_j) - take
			need_b -= take
		stats.gen_j = int(stats.gen_j) + used_gen
		stats.used_j = int(stats.used_j) + used_gen - charged + used_bat
		stats.charged_j = int(stats.charged_j) + charged
		stats.discharged_j = int(stats.discharged_j) + used_bat
		var stored := 0
		var cap := 0
		for bt in net.batts:
			stored += int(ent[bt].charge_j)
			cap += battery_cap(String(bt))
		_net_stats.append({"id": int(net.id), "supply_w": gen_total * 1000 / maxi(1, dt), "demand_w": demand_total * 1000 / maxi(1, dt),
			"used_w": (used_gen - charged + used_bat) * 1000 / maxi(1, dt), "battery_j": stored, "battery_cap_j": cap,
			"nodes": (net.nodes as Array).size(), "consumers": (net.cons as Array).size(), "generators": (net.gens as Array).size()})
	# Consumers on no network get nothing.
	for sid in ent:
		if is_consumer(String(sid)) and not _net_of.has(String(sid)):
			_sat[String(sid)] = 0


## Free sources first (sun, geothermal), then the legacy Power Unit charge, then fuel.
func _gen_draw_order(gens: Array) -> Array:
	var free: Array = []
	var legacy: Array = []
	var fuel: Array = []
	for g in gens:
		var gs := String(g)
		if kind_of(gs) == "legacy_power":
			legacy.append(gs)
		elif String(bdef(String(outpost.structures[gs].module_id)).get("ambient", "")) != "":
			free.append(gs)
		else:
			fuel.append(gs)
	return free + legacy + fuel


# --- Machines ----------------------------------------------------------------------------------

func _machine_can_run(sid: String) -> bool:
	var e: Dictionary = ent[sid]
	var r := recipe(String(e.recipe))
	if r.is_empty() or not recipe_unlocked(String(e.recipe)):
		return false
	if not _out_has_room(sid, r):
		return false
	return int(e.progress_ms) > 0 or _inputs_ready(e, r)


func _inputs_ready(e: Dictionary, r: Dictionary) -> bool:
	for iid: String in r.inputs:
		if int((e.inb as Dictionary).get(iid, 0)) < int(r.inputs[iid]):
			return false
	return true


func _out_has_room(sid: String, r: Dictionary) -> bool:
	var e: Dictionary = ent[sid]
	var cap := int(bdef(String(outpost.structures[sid].module_id)).get("output_capacity", 12))
	for iid: String in r.outputs:
		if int((e.outb as Dictionary).get(iid, 0)) + int(r.outputs[iid]) > cap:
			return false
	return true


func set_recipe(sid: String, rid: String) -> String:
	_ensure_topology()
	if kind_of(sid) != "machine":
		return "Not a production machine"
	var r := recipe(rid)
	if r.is_empty() or not (r.machines as Array).has(String(outpost.structures[sid].module_id)):
		return "This machine cannot make that"
	if not recipe_unlocked(rid):
		return "Research %s first" % String(research_node(String(r.research)).get("name", r.research))
	var e: Dictionary = ent[sid]
	if String(e.recipe) == rid:
		return ""
	# Inputs that the new recipe does not use stay in the hopper until an inserter/hauler or the player takes them.
	e.recipe = rid
	e.progress_ms = 0
	return ""


func cycle_recipe(sid: String) -> String:
	_ensure_topology()
	if kind_of(sid) != "machine":
		return "Not a production machine"
	var opts: Array = []
	for r in recipes_for(String(outpost.structures[sid].module_id)):
		if recipe_unlocked(String(r.id)):
			opts.append(String(r.id))
	if opts.is_empty():
		return "No recipe unlocked"
	var i := opts.find(String(ent[sid].recipe))
	return set_recipe(sid, String(opts[(i + 1) % opts.size()]))


func machine_status(sid: String) -> String:
	_ensure_topology()
	return String(ent.get(sid, {}).get("status", ""))


func _machine_step(sid: String, dt: int) -> void:
	var e: Dictionary = ent[sid]
	var r := recipe(String(e.recipe))
	if not bool(e.enabled):
		e.status = "Disabled"
		return
	if r.is_empty():
		e.status = "No Recipe"
		return
	if not recipe_unlocked(String(e.recipe)):
		e.status = "Research Locked"
		return
	if not _out_has_room(sid, r):
		e.status = "Output Full"
		return
	if int(e.progress_ms) == 0 and not _inputs_ready(e, r):
		e.status = "Waiting for Input"
		return
	var sat := satisfaction(sid)
	var boost := labor.operator_boost_pm(sid)        # creature operator: +speed, hand-crank when unpowered
	var rate := machine_speed_pct(sid)               # same power per second, more progress per second
	var eff := dt * sat * rate / 100000
	if boost > 0:
		eff += dt * boost * rate / 100000
	if eff <= 0:
		e.status = "No Power"
		return
	if int(e.progress_ms) == 0:
		# Inputs are taken when the cycle starts (never twice).
		for iid: String in r.inputs:
			_dict_add(e.inb, iid, -int(r.inputs[iid]))
		if analytics != null:
			analytics.record_consumed(r.inputs)
		e.progress_ms = 1
		eff -= 1
	e.status = "Working" if sat >= 1000 or boost > 0 else "Low Power"
	e.progress_ms = int(e.progress_ms) + eff
	if int(e.progress_ms) >= int(r.ms):
		for iid: String in r.outputs:
			_dict_add(e.outb, iid, int(r.outputs[iid]))
		if analytics != null:
			analytics.record_produced(r.outputs)
		e.progress_ms = 0
		e.crafted = int(e.crafted) + 1
		stats.crafted = int(stats.crafted) + 1


static func _dict_add(d: Dictionary, k: String, n: int) -> void:
	var v := int(d.get(k, 0)) + n
	if v <= 0:
		d.erase(k)
	else:
		d[k] = v


# --- Item hand-off (the one place items enter a building) ---------------------------------------

## Can `sid` take one `item` arriving from cell `from_c` right now?
func can_accept(sid: String, item: String, from_c: Vector2i = Vector2i(999999, 999999)) -> bool:
	_ensure_topology()
	if not outpost.structures.has(sid) or item == "":
		return false
	var s: Dictionary = outpost.structures[sid]
	match kind_of(sid):
		"machine":
			var e: Dictionary = ent[sid]
			var r := recipe(String(e.recipe))
			if r.is_empty() or not (r.inputs as Dictionary).has(item):
				return false
			var lim := int(bdef(String(s.module_id)).get("input_limit_batches", 3))
			return int((e.inb as Dictionary).get(item, 0)) < int(r.inputs[item]) * lim
		"conveyor", "conveyor_link":
			var items: Array = ent[sid].items
			var b := bdef(String(s.module_id))
			if items.size() >= int(b.get("capacity", 4)):
				return false
			# Never feed a belt from the cell it points at (no head-on hand-off).
			var c0: Vector2i = (_cells_of[sid] as Array)[0]
			if from_c == c0 + fwd(float(s.rotation_deg)):
				return false
			if items.is_empty():
				return true
			var spacing := int(b.get("travel_ms", 1000)) / int(b.get("capacity", 4))
			return int(items[-1][1]) >= spacing
		"flow":
			return (ent[sid].buf as Array).size() < 2
		"item_lift":
			return (ent[sid].in_buf as Array).size() < int(bdef(String(s.module_id)).get("buffer_slots", 4))
		"storage", "drone_station", "lift":
			if kind_of(sid) == "lift" and not (ent[sid].transit as Array).is_empty():
				return false
			return _storage_accepts(sid, item)
		"research":
			if not _research_wants(item):
				return false
			return (ent[sid].inv as Inventory).space_for(item) > 0
		"generator":
			var fuels: Dictionary = bdef(String(s.module_id)).get("fuel", {})
			return fuels.has(item) and (ent[sid].fuel as Inventory).space_for(item) > 0
		"legacy_storage":
			return (s.storage as Inventory).space_for(item) > 0
		"legacy_processor":
			var lr := outpost.machine_recipe(s)
			var ins: Dictionary = lr.get("inputs", {})
			if not ins.has(item) or int(s.input_batches) >= 4:
				return false
			return int((ent[sid].partial as Dictionary).get(item, 0)) < int(ins[item])
	return false


## Put one `item` into `sid` (call can_accept first). Returns true when taken.
func accept(sid: String, item: String, from_c: Vector2i = Vector2i(999999, 999999)) -> bool:
	if not can_accept(sid, item, from_c):
		return false
	var s: Dictionary = outpost.structures[sid]
	match kind_of(sid):
		"machine":
			_dict_add(ent[sid].inb, item, 1)
		"conveyor", "conveyor_link":
			(ent[sid].items as Array).append([item, 0])
		"flow":
			(ent[sid].buf as Array).append(item)
		"item_lift":
			(ent[sid].in_buf as Array).append(item)
		"storage", "drone_station", "lift", "research":
			(ent[sid].inv as Inventory).add(item, 1)
		"generator":
			(ent[sid].fuel as Inventory).add(item, 1)
		"legacy_storage":
			(s.storage as Inventory).add(item, 1)
		"legacy_processor":
			var part: Dictionary = ent[sid].partial
			_dict_add(part, item, 1)
			var lr := outpost.machine_recipe(s)
			var ins: Dictionary = lr.get("inputs", {})
			var full := true
			for k: String in ins:
				full = full and int(part.get(k, 0)) >= int(ins[k])
			if full:
				for k: String in ins:
					_dict_add(part, k, -int(ins[k]))
				s.input_batches = int(s.input_batches) + 1
				s.output_item = String(lr.get("output", s.output_item))
	return true


func _storage_accepts(sid: String, item: String) -> bool:
	var e: Dictionary = ent[sid]
	var mid := String(outpost.structures[sid].module_id)
	var f: Array = e.get("filter", [])
	if not f.is_empty() and not f.has(item):
		return false
	var cats: Array = bdef(mid).get("allow_categories", [])
	if not cats.is_empty() and not cats.has(item_category(item)):
		return false
	var mx: Dictionary = e.get("max", {})
	if mx.has(item) and (e.inv as Inventory).count(item) >= int(mx[item]):
		return false
	return (e.inv as Inventory).space_for(item) > 0


func _research_wants(item: String) -> bool:
	# Any item a not-yet-done research node costs (the station is a hopper for research).
	for n in research_nodes():
		if not research_done.has(String(n.id)) and (n.cost as Dictionary).has(item):
			return true
	return false


## What an inserter (or hauler) may take out of `sid` (filter "" = anything). Respects storage reserves.
func peek_take(sid: String, filter: String = "") -> String:
	_ensure_topology()
	if not outpost.structures.has(sid):
		return ""
	var s: Dictionary = outpost.structures[sid]
	match kind_of(sid):
		"machine":
			var ob: Dictionary = ent[sid].outb
			var keys := ob.keys()
			keys.sort()
			for k in keys:
				if (filter == "" or String(k) == filter) and int(ob[k]) > labor.reserved_at(sid, String(k)):
					return String(k)
		"conveyor", "conveyor_link":
			var items: Array = ent[sid].items
			if not items.is_empty() and (filter == "" or String(items[0][0]) == filter):
				return String(items[0][0])
		"flow":
			var buf: Array = ent[sid].buf
			if not buf.is_empty() and (filter == "" or String(buf[0]) == filter):
				return String(buf[0])
		"item_lift":
			var obuf: Array = ent[sid].out_buf
			if not obuf.is_empty() and (filter == "" or String(obuf[0]) == filter):
				return String(obuf[0])
		"storage", "drone_station", "lift":
			var e: Dictionary = ent[sid]
			if kind_of(sid) == "lift" and not (e.transit as Array).is_empty():
				return ""
			var res: Dictionary = e.get("reserve", {})
			for st in (e.inv as Inventory).stacks:
				var iid := String(st.item_id)
				if (filter == "" or iid == filter) and (e.inv as Inventory).count(iid) > int(res.get(iid, 0)) + labor.reserved_at(sid, iid):
					return iid
		"legacy_storage":
			for st in (s.storage as Inventory).stacks:
				if (filter == "" or String(st.item_id) == filter) and (s.storage as Inventory).count(String(st.item_id)) > labor.reserved_at(sid, String(st.item_id)):
					return String(st.item_id)
		"legacy_processor":
			if int(s.output_units) > 0 and (filter == "" or String(s.output_item) == filter):
				return String(s.output_item)
	return ""


## Remove one `item` from `sid` (after peek_take said it is there).
func take(sid: String, item: String) -> bool:
	if peek_take(sid, item) != item:
		return false
	var s: Dictionary = outpost.structures[sid]
	match kind_of(sid):
		"machine":
			_dict_add(ent[sid].outb, item, -1)
		"conveyor", "conveyor_link":
			(ent[sid].items as Array).remove_at(0)
		"flow":
			(ent[sid].buf as Array).remove_at(0)
		"item_lift":
			(ent[sid].out_buf as Array).remove_at(0)
		"storage", "drone_station", "lift":
			(ent[sid].inv as Inventory).remove({item: 1})
		"legacy_storage":
			(s.storage as Inventory).remove({item: 1})
		"legacy_processor":
			s.output_units = int(s.output_units) - 1
	return true


# --- Conveyors -----------------------------------------------------------------------------------

func _belt_target(sid: String) -> String:
	if _links.has(sid):
		return String(_links[sid])
	var s: Dictionary = outpost.structures[sid]
	var mid := String(s.module_id)
	var b := bdef(mid)
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	var nxt := c0 + fwd(float(s.rotation_deg))
	var el := elev_of(sid)
	var lay := layer_of(sid)
	var dz := int(b.get("port_dz", 1 if mid == "conveyor_ramp" else 0))
	if dz != 0:
		var target_el := clampi(el + dz, 0, ConstructionState.MAX_ELEVATION)
		var v_tgt := at_cell(lay, nxt, target_el)
		if v_tgt != "":
			return v_tgt
		# Keep Phase 4M flat conveyor_ramp layouts compatible when no upper belt exists.
		if mid == "conveyor_ramp":
			return at_cell(lay, nxt, el)
		return ""
	return at_cell(lay, nxt, el)


func _belt_travel(sid: String) -> int:
	var b := bdef(String(outpost.structures[sid].module_id))
	var t := int(b.get("travel_ms", 1000))
	if _links.has(sid):
		var span := Vector2i((_cells_of[sid] as Array)[0] - (_cells_of[String(_links[sid])] as Array)[0])
		t *= maxi(1, absi(span.x) + absi(span.y))
	return t


## Phase A: move items along every belt (front item first; items keep their spacing).
func _belts_advance(dt: int, belts: Array) -> void:
	for sid in belts:
		var items: Array = ent[sid].items
		if items.is_empty():
			continue
		var b := bdef(String(outpost.structures[sid].module_id))
		var travel := _belt_travel(String(sid))
		var spacing := int(b.get("travel_ms", 1000)) / int(b.get("capacity", 4))
		var eff := dt * satisfaction(String(sid)) / 1000
		var lead := travel
		for k in items.size():
			var p := mini(int(items[k][1]) + eff, lead)
			items[k][1] = maxi(int(items[k][1]), p)
			lead = int(items[k][1]) - spacing


## Phase B: front items that reached the end hand off to whatever is ahead.
func _belts_handoff(belts: Array) -> void:
	for sid in belts:
		var items: Array = ent[sid].items
		if items.is_empty() or int(items[0][1]) < _belt_travel(String(sid)):
			continue
		var tgt := _belt_target(String(sid))
		if tgt == "":
			continue
		var c0: Vector2i = (_cells_of[sid] as Array)[0]
		var from_c := c0
		if _links.has(sid):
			# Out of a link exit's back: treat it as coming from behind the exit.
			from_c = (_cells_of[tgt] as Array)[0] - fwd(float(outpost.structures[tgt].rotation_deg))
		if accept(tgt, String(items[0][0]), from_c):
			items.remove_at(0)
			stats.moved = int(stats.moved) + 1


# --- Flow parts (splitter, merger, sorter, priority, overflow, gate) --------------------------------

func _flow_outputs(sid: String, item: String) -> Array:
	var s: Dictionary = outpost.structures[sid]
	var e: Dictionary = ent[sid]
	var f := fwd(float(s.rotation_deg))
	var left := Vector2i(f.y, -f.x)
	var right := Vector2i(-f.y, f.x)
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	var el := elev_of(sid)
	var lay := layer_of(sid)
	var L := at_cell(lay, c0 + left, el)
	var F := at_cell(lay, c0 + f, el)
	var R := at_cell(lay, c0 + right, el)
	match String(bdef(String(s.module_id)).get("flow", "")):
		"splitter":
			return [L, R] if int(e.rr) % 2 == 0 else [R, L]
		"merger":
			return [F]
		"sorter":
			var match_it := (String(e.filter) != "" and item == String(e.filter)) or (String(e.filter_cat) != "" and item_category(item) == String(e.filter_cat))
			return [L] if match_it else [F]
		"priority":
			return [F, L, R]
		"overflow":
			return [F, R]
		"gate":
			return [F] if gate_open(sid) else []
	return [F]


func gate_open(sid: String) -> bool:
	var e: Dictionary = ent[sid]
	if not bool(e.open):
		return false
	if int(e.threshold) <= 0:
		return true
	# Threshold mode: open while the storage ahead holds fewer than `threshold` items.
	var s: Dictionary = outpost.structures[sid]
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	var ahead := at_cell(layer_of(sid), c0 + fwd(float(s.rotation_deg)) * 2, elev_of(sid))
	if ahead == "" or not ent.has(ahead) or not (ent[ahead] as Dictionary).has("inv"):
		return true
	return (ent[ahead].inv as Inventory).total() < int(e.threshold)


func _flow_step(sid: String) -> void:
	var e: Dictionary = ent[sid]
	var buf: Array = e.buf
	if buf.is_empty() or satisfaction(sid) <= 0:
		return
	var item := String(buf[0])
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	for o in _flow_outputs(sid, item):
		if String(o) != "" and accept(String(o), item, c0):
			buf.remove_at(0)
			e.rr = int(e.rr) + 1
			stats.moved = int(stats.moved) + 1
			return


# --- Inserters ------------------------------------------------------------------------------------

func _ins_cells(sid: String) -> Array:
	var s: Dictionary = outpost.structures[sid]
	var f := fwd(float(s.rotation_deg))
	var reach := int(bdef(String(s.module_id)).get("reach", 1))
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	return [c0 - f * reach, c0 + f * reach, c0]


func _ins_ends(sid: String) -> Array:
	var cl := _ins_cells(sid)
	var lay := layer_of(sid)
	var el := elev_of(sid)
	return [at_cell(lay, cl[0], el), at_cell(lay, cl[1], el)]


func _inserter_source_has(sid: String) -> bool:
	var ends := _ins_ends(sid)
	if String(ends[0]) == "" or String(ends[1]) == "":
		return false
	var it := _pick_for(sid, String(ends[0]), String(ends[1]))
	return it != ""


## The item this inserter would move from src to dst ("" = none). Only items the target takes now.
func _pick_for(sid: String, src: String, dst: String) -> String:
	var flt := String(ent[sid].filter)
	if flt != "":
		return flt if peek_take(src, flt) == flt and can_accept(dst, flt, (_cells_of[sid] as Array)[0]) else ""
	# Machine output, storage stacks, belt front: first item that the target accepts.
	var cand: Array = []
	match kind_of(src):
		"machine":
			var keys := (ent[src].outb as Dictionary).keys()
			keys.sort()
			cand = keys
		"storage", "drone_station", "lift", "research":
			if (ent[src] as Dictionary).has("inv"):
				for st in (ent[src].inv as Inventory).stacks:
					cand.append(String(st.item_id))
		"legacy_storage":
			for st in (outpost.structures[src].storage as Inventory).stacks:
				cand.append(String(st.item_id))
		_:
			var one := peek_take(src)
			if one != "":
				cand = [one]
	for iid in cand:
		if peek_take(src, String(iid)) == String(iid) and can_accept(dst, String(iid), (_cells_of[sid] as Array)[0]):
			return String(iid)
	return ""


func _inserter_step(sid: String, dt: int) -> void:
	var e: Dictionary = ent[sid]
	var ends := _ins_ends(sid)
	var src := String(ends[0])
	var dst := String(ends[1])
	var swing := int(bdef(String(outpost.structures[sid].module_id)).get("swing_ms", 1200))
	var sat := satisfaction(sid)
	if String(e.held) == "":
		e.t_ms = 0
		if src == "" or dst == "":
			e.status = "No Target"
			return
		if sat <= 0:
			e.status = "No Power"
			return
		var it := _pick_for(sid, src, dst)
		if it == "":
			e.status = "Waiting"
			return
		# Pick is atomic: of two inserters after the same last item, the lower id gets it.
		if take(src, it):
			e.held = it
			e.status = "Moving"
		return
	e.t_ms = mini(swing, int(e.t_ms) + dt * sat / 1000)
	if int(e.t_ms) < swing:
		e.status = "Moving" if sat > 0 else "No Power"
		return
	if dst != "" and accept(dst, String(e.held), (_cells_of[sid] as Array)[0]):
		e.held = ""
		e.t_ms = 0
		e.status = "Idle"
		stats.moved = int(stats.moved) + 1
	else:
		# Target filled up meanwhile: keep holding (never dropped, never lost).
		e.status = "Target Full"


# --- Machine auto-output onto outward belts -----------------------------------------------------------

func _machine_output(sid: String) -> void:
	var e: Dictionary = ent[sid]
	if not bool(e.get("auto_out", true)) or (e.outb as Dictionary).is_empty():
		return
	var lay := layer_of(sid)
	var own: Array = _cells_of[sid]
	var keys := (e.outb as Dictionary).keys()
	keys.sort()
	for c in own:
		for d in DIRS:
			var nc: Vector2i = c + d
			if own.has(nc):
				continue
			var b := at_cell(lay, nc, elev_of(sid))
			if b == "" or (kind_of(b) != "conveyor" and kind_of(b) != "item_lift"):
				continue
			# Only belts that point away from the machine (item_lifts accept from any side).
			if kind_of(b) == "conveyor" and fwd(float(outpost.structures[b].rotation_deg)) != d:
				continue
			for k in keys:
				if int((e.outb as Dictionary).get(k, 0)) > 0 and accept(b, String(k), c):
					_dict_add(e.outb, String(k), -1)
					stats.moved = int(stats.moved) + 1
					break


# --- Step ------------------------------------------------------------------------------------------

func tick(delta: float, on_home_planet: bool) -> void:
	if not on_home_planet or delta <= 0.0:
		return
	_acc_ms += int(round(delta * 1000.0))
	var step_ms := int(tune("sim_step_ms", 100))
	var n := 0
	var max_steps := int(tune("max_steps_per_tick", 40))
	while _acc_ms >= step_ms and n < max_steps:
		_acc_ms -= step_ms
		step_ms_run(step_ms)
		n += 1
	if n >= max_steps:
		# Long frame (load, tab hidden): the backlog is dropped, not replayed in a burst.
		_acc_ms = mini(_acc_ms, step_ms)


## Run whole ms in fixed steps (tests and off-screen catch-up use this).
func tick_ms(ms: int) -> void:
	var step_ms := int(tune("sim_step_ms", 100))
	var left := ms
	while left > 0:
		var d := mini(step_ms, left)
		step_ms_run(d)
		left -= d


func step_ms_run(dt: int) -> void:
	_ensure_topology()
	step += 1
	_power_step(dt)
	var ids := _sorted_sids()
	var belts: Array = []
	for sid in ids:
		match kind_of(sid):
			"machine":
				_machine_step(sid, dt)
			"conveyor", "conveyor_link":
				belts.append(sid)
	_belts_advance(dt, belts)
	_belts_handoff(belts)
	for sid in ids:
		if kind_of(sid) == "flow":
			_flow_step(sid)
	for sid in ids:
		if kind_of(sid) == "inserter":
			_inserter_step(sid, dt)
	for sid in ids:
		if kind_of(sid) == "machine":
			_machine_output(sid)
	for sid in ids:
		if kind_of(sid) == "item_lift":
			_item_lift_step(sid, dt)
	air.step(dt)
	_research_step(dt)
	labor.step(dt)
	if analytics != null:
		analytics.sample(dt)


# --- Phase 4P P3: Vertical Item Lift (elevation levels 0..3 at same cell) -------------------------

func toggle_item_lift_dir(sid: String) -> String:
	_ensure_topology()
	if not ent.has(sid) or kind_of(sid) != "item_lift":
		return ""
	ent[sid].dir = "down" if String(ent[sid].dir) == "up" else "up"
	return String(ent[sid].dir)


func _item_lift_partner(sid: String, dir: String) -> String:
	var lay := layer_of(sid)
	var el := elev_of(sid)
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	var step_e := 1 if dir == "up" else -1
	var e := el + step_e
	while e >= 0 and e <= ConstructionState.MAX_ELEVATION:
		var cand := at_cell(lay, c0, e)
		if cand != "" and kind_of(cand) == "item_lift":
			return cand
		e += step_e
	return ""


func _item_lift_step(sid: String, dt: int) -> void:
	var e: Dictionary = ent[sid]
	var b := bdef(String(outpost.structures[sid].module_id))
	var t_req := int(b.get("transfer_ms", 1200))
	var cap := int(b.get("buffer_slots", 4))
	var dir := String(e.get("dir", "up"))
	var lay := layer_of(sid)
	var el := elev_of(sid)
	var c0: Vector2i = (_cells_of[sid] as Array)[0]
	var f := fwd(float(outpost.structures[sid].rotation_deg))
	# 1. Auto-push any item in out_buf onto an outward belt/building at this elevation.
	var obuf: Array = e.out_buf
	if not obuf.is_empty():
		var ahead := at_cell(lay, c0 + f, el)
		if ahead != "" and accept(ahead, String(obuf[0]), c0):
			obuf.remove_at(0)
			stats.moved = int(stats.moved) + 1
	# 2. Vertical transfer from in_buf -> transit -> partner out_buf (or direct exit at el +- 1).
	var ibuf: Array = e.in_buf
	var trans: Array = e.transit
	if trans.is_empty() and ibuf.is_empty():
		e.t_ms = 0
		e.status = "Idle"
		return
	var sat := satisfaction(sid)
	if sat <= 0:
		e.status = "No Power"
		return
	if trans.is_empty() and not ibuf.is_empty():
		trans.append([String(ibuf[0]), 1])
		ibuf.remove_at(0)
		e.t_ms = 0
	var eff := dt * sat / 1000
	e.t_ms = mini(t_req, int(e.t_ms) + eff)
	if int(e.t_ms) < t_req:
		e.status = "Working" if sat >= 1000 else "Low Power"
		return
	# Arrived at destination elevation: deliver to partner lift's out_buf OR direct adjacent receiver at target elevation!
	var item := String(trans[0][0])
	var partner := _item_lift_partner(sid, dir)
	if partner != "" and ent.has(partner):
		var pob: Array = ent[partner].out_buf
		if pob.size() < cap:
			pob.append(item)
			trans.remove_at(0)
			e.t_ms = 0
			e.status = "Working"
			stats.moved = int(stats.moved) + 1
		else:
			e.status = "Output Full"
		return
	var target_el := clampi(el + (1 if dir == "up" else -1), 0, ConstructionState.MAX_ELEVATION)
	if target_el == el:
		e.status = "No Target"
		return
	var direct := at_cell(lay, c0 + f, target_el)
	if direct != "" and accept(direct, item, c0):
		trans.remove_at(0)
		e.t_ms = 0
		e.status = "Working"
		stats.moved = int(stats.moved) + 1
	elif direct == "":
		e.status = "No Target"
	else:
		e.status = "Output Full"


func _research_step(dt: int) -> void:
	if research_active == "":
		return
	var best := 0
	for sid in research_stations():
		best = maxi(best, satisfaction(sid))
	research_ms += dt * best / 1000 + labor.research_boost_ms(dt)
	var n := research_node(research_active)
	if research_ms >= int(n.get("ms", 60000)):
		research_done[research_active] = true
		research_active = ""
		research_ms = 0
		# Machines already built keep working; newly unlocked recipes become selectable.


# --- Player actions -----------------------------------------------------------------------------------

## E on an industrial building: fill it from the bag (fuel, research materials,
## storage, machine inputs). Returns {ok, reason, moved}.
func deposit_from(sid: String, bag: Inventory) -> Dictionary:
	_ensure_topology()
	if not ent.has(sid):
		return {"ok": false, "reason": "Nothing to load here"}
	var moved := 0
	var stacks := bag.stacks.duplicate(true)
	for st in stacks:
		var iid := String(st.item_id)
		var n := int(st.count)
		var put := 0
		while put < n and accept(sid, iid):
			put += 1
		if put > 0:
			bag.remove({iid: put})
			moved += put
	return {"ok": moved > 0, "moved": moved, "reason": "" if moved > 0 else "Nothing in the bag fits here"}


## C on an industrial building: take its output/contents into the bag (what fits).
func withdraw_to(sid: String, bag: Inventory) -> Dictionary:
	_ensure_topology()
	if not ent.has(sid):
		return {"ok": false, "reason": "Nothing to take"}
	var moved := 0
	var guard := 0
	while guard < 400:
		guard += 1
		var it := peek_take(sid)
		if kind_of(sid) == "storage" or kind_of(sid) == "drone_station" or kind_of(sid) == "lift":
			it = ""
			for st in (ent[sid].inv as Inventory).stacks:
				if bag.space_for(String(st.item_id)) > 0:
					it = String(st.item_id)
					break
		if it == "" or bag.space_for(it) <= 0:
			break
		if kind_of(sid) in ["storage", "drone_station", "lift"]:
			(ent[sid].inv as Inventory).remove({it: 1})
		elif not take(sid, it):
			break
		bag.add(it, 1)
		moved += 1
	return {"ok": moved > 0, "moved": moved, "reason": "" if moved > 0 else "Bag full or nothing to take"}


## Everything a building holds (dismantle refund, conservation checks).
func contents_of(sid: String) -> Dictionary:
	var out := {}
	var e: Dictionary = ent.get(sid, {})
	for k in ["inb", "outb", "partial"]:
		if e.has(k):
			for iid in e[k]:
				_dict_add(out, String(iid), int(e[k][iid]))
	for k in ["inv", "fuel"]:
		if e.has(k):
			for st in (e[k] as Inventory).stacks:
				_dict_add(out, String(st.item_id), int(st.count))
	if e.has("items"):
		for it in e.items:
			_dict_add(out, String(it[0]), 1)
	if e.has("buf"):
		for it in e.buf:
			_dict_add(out, String(it), 1)
	for bk in ["in_buf", "out_buf"]:
		if e.has(bk):
			for it in e[bk]:
				_dict_add(out, String(it), 1)
	if e.has("held") and String(e.held) != "":
		_dict_add(out, String(e.held), 1)
	if e.has("transit"):
		for st in e.transit:
			_dict_add(out, String(st[0]), int(st[1]))
	for d in air.drones_home(sid):
		_dict_add(out, String(d.kind), 1)
		for iid in d.cargo:
			_dict_add(out, String(iid), int(d.cargo[iid]))
	return out


## OutpostState calls this before removing a structure: everything inside goes back to the player.
func on_dismantle(sid: String) -> Dictionary:
	var c := contents_of(sid)
	# 4W-05C: a cycle that is already running has taken its inputs out of the hopper (they come back as outputs only
	# when it finishes). Cancelling the building returns those inputs, never the unfinished products.
	var e0: Dictionary = ent.get(sid, {})
	if int(e0.get("progress_ms", 0)) > 0 and String(e0.get("recipe", "")) != "":
		var r0 := recipe(String(e0.recipe))
		for iid: String in r0.get("inputs", {}):
			_dict_add(c, iid, int(r0.inputs[iid]))
	labor.release_site(sid)
	air.release_site(sid)
	ent.erase(sid)
	return c


## Dismantle check: a building with a drone flying a route or a lift in transit waits.
func dismantle_block(sid: String) -> String:
	if not ent.has(sid):
		return ""
	if kind_of(sid) == "lift" and not (ent[sid].transit as Array).is_empty():
		return "Cargo is moving in the lift: wait for it to arrive"
	if air.has_flying_from(sid):
		return "A drone from this station is flying: recall it first"
	return ""


## All items inside the industrial system (conservation checks).
func total_items() -> Dictionary:
	var out := {}
	for sid in ent:
		var c := contents_of(String(sid))
		for iid in c:
			_dict_add(out, String(iid), int(c[iid]))
	for d in air.drones_flying():
		for iid in d.cargo:
			_dict_add(out, String(iid), int(d.cargo[iid]))
	var lc := labor.carried()
	for iid in lc:
		_dict_add(out, String(iid), int(lc[iid]))
	return out


# --- Placement hook for OutpostState ---------------------------------------------------------------------

## Extra rules for an industrial building ("" = fine): research, grid, layer.
func placement_block(mid: String, pos: Vector3, rot_deg: float, layer_id: String) -> String:
	if not is_industrial(mid):
		return ""
	var b := bdef(mid)
	if not is_unlocked(mid):
		return "Research %s first" % String(research_node(String(b.research)).get("name", b.research))
	if layer_id != "surface" and not bool(b.get("underground_allowed", true)):
		return "%s works on the surface only" % String(b.name)
	var only := String(b.get("only_layer", ""))
	if only != "" and layer_id != only:
		return "Only in %s" % ("the Abyssal Mineral Depths (L-4)" if only == "underground_l4" else only)
	if rot_index(rot_deg) * 90 != posmod(int(round(rot_deg)), 360):
		return "Industrial parts turn in 90 degree steps"
	return ""


# --- SaveV3 "industry_4m" ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	_ensure_topology()
	var es := {}
	for sid in _sorted_sids():
		if not ent.has(sid):
			continue
		var e: Dictionary = ent[sid]
		var o := {}
		for k in e:
			var v: Variant = e[k]
			if v is Inventory:
				o[k] = (v as Inventory).to_array()
			elif v is Dictionary or v is Array:
				o[k] = (v as Variant).duplicate(true)
			else:
				o[k] = v
		es[sid] = o
	var done := research_done.keys()
	done.sort()
	return {"version": SAVE_VERSION, "step": step, "entities": es, "research_done": done,
		"research_active": research_active, "research_ms": research_ms,
		"stats": stats.duplicate(), "drones": air.to_dict(), "labor": labor.to_dict()}


static func _is_int(v: Variant) -> bool:
	return (v is int or v is float) and float(v) == float(int(v))


## Strict restore (after the outpost is restored). Returns errors; nothing changes on error.
func load_dict(d: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	if not d is Dictionary:
		errs.append("industry_4m must be a Dictionary")
		return errs
	for k in d:
		if not String(k) in ["version", "step", "entities", "research_done", "research_active", "research_ms", "stats", "drones", "labor"]:
			errs.append("industry_4m: unknown field '%s'" % String(k))
	if int(d.get("version", 0)) != SAVE_VERSION:
		errs.append("industry_4m: unsupported version")
	for k in ["step", "research_ms"]:
		if not _is_int(d.get(k, null)) or int(d.get(k, -1)) < 0:
			errs.append("industry_4m: bad %s (whole ms / steps only)" % k)
	if not d.get("entities") is Dictionary or not d.get("research_done") is Array or not d.get("stats") is Dictionary:
		errs.append("industry_4m: bad entities/research/stats")
		return errs
	var done := {}
	for nid in d.research_done:
		if research_node(String(nid)).is_empty():
			errs.append("industry_4m: unknown research '%s'" % String(nid))
		done[String(nid)] = true
	var act := String(d.get("research_active", ""))
	if act != "" and (research_node(act).is_empty() or done.has(act)):
		errs.append("industry_4m: bad research_active")
	# Rebuild runtime records against the restored outpost.
	_topo_rev = -1
	var saved_ent := ent
	ent = {}
	var saved_done := research_done
	research_done = done
	_ensure_topology()
	for sid in d.entities:
		var sv: Variant = d.entities[sid]
		if not ent.has(String(sid)) or not sv is Dictionary:
			errs.append("industry_4m: entity '%s' has no matching structure" % String(sid))
			continue
		var e: Dictionary = ent[String(sid)]
		for k in sv:
			if not e.has(k):
				errs.append("industry_4m.%s: unknown field '%s'" % [String(sid), String(k)])
				continue
			var cur: Variant = e[k]
			var v: Variant = sv[k]
			if cur is Inventory:
				if not v is Array:
					errs.append("industry_4m.%s.%s: not a stack list" % [String(sid), String(k)])
				else:
					for er in (cur as Inventory).load_array(v):
						errs.append("industry_4m.%s.%s: %s" % [String(sid), String(k), er])
			elif cur is int:
				if not _is_int(v) or int(v) < 0:
					errs.append("industry_4m.%s.%s: must be a whole number >= 0" % [String(sid), String(k)])
				else:
					e[k] = int(v)
			elif cur is bool:
				if not v is bool:
					errs.append("industry_4m.%s.%s: must be true/false" % [String(sid), String(k)])
				else:
					e[k] = v
			elif cur is String:
				if not v is String:
					errs.append("industry_4m.%s.%s: must be text" % [String(sid), String(k)])
				else:
					e[k] = String(v)
			elif cur is Dictionary:
				if not v is Dictionary:
					errs.append("industry_4m.%s.%s: must be a Dictionary" % [String(sid), String(k)])
				else:
					var nd := {}
					for ik in v:
						if not _is_int(v[ik]) or int(v[ik]) < 0 or (db != null and not db.has_item(String(ik))):
							errs.append("industry_4m.%s.%s: bad entry %s" % [String(sid), String(k), String(ik)])
						elif int(v[ik]) > 0:
							nd[String(ik)] = int(v[ik])
					e[k] = nd
			elif cur is Array:
				if not v is Array:
					errs.append("industry_4m.%s.%s: must be an Array" % [String(sid), String(k)])
				else:
					e[k] = _load_array_field(String(k), v, errs, String(sid))
		var er2 := _validate_entity(String(sid), e)
		if er2 != "":
			errs.append("industry_4m.%s: %s" % [String(sid), er2])
	var st: Dictionary = d.stats
	var new_stats := {}
	for k in stats:
		if not _is_int(st.get(k, null)) or int(st.get(k, -1)) < 0:
			errs.append("industry_4m: bad stats.%s" % k)
		else:
			new_stats[k] = int(st[k])
	if errs.is_empty():
		errs.append_array(air.load_dict(d.get("drones", {})))
	if errs.is_empty():
		errs.append_array(labor.load_dict(d.get("labor", {})))
	if not errs.is_empty():
		ent = saved_ent
		research_done = saved_done
		_topo_rev = -1
		return errs
	step = int(d.step)
	research_active = act
	research_ms = int(d.research_ms)
	stats = new_stats
	_acc_ms = 0
	_topo_rev = -1
	return errs


func _load_array_field(k: String, v: Array, errs: PackedStringArray, sid: String) -> Array:
	var out: Array = []
	match k:
		"items":
			for it in v:
				if not it is Array or (it as Array).size() != 2 or not _is_int(it[1]) or int(it[1]) < 0 or (db != null and not db.has_item(String(it[0]))):
					errs.append("industry_4m.%s.items: bad belt item" % sid)
					continue
				out.append([String(it[0]), int(it[1])])
		"buf", "in_buf", "out_buf":
			for it in v:
				if db != null and not db.has_item(String(it)):
					errs.append("industry_4m.%s.%s: unknown item" % [sid, k])
					continue
				out.append(String(it))
		"filter", "docks":
			for it in v:
				out.append(String(it))
		"transit":
			for it in v:
				if not it is Array or (it as Array).size() != 2 or not _is_int(it[1]) or int(it[1]) <= 0 or (db != null and not db.has_item(String(it[0]))):
					errs.append("industry_4m.%s.transit: bad stack" % sid)
					continue
				out.append([String(it[0]), int(it[1])])
		_:
			errs.append("industry_4m.%s: unexpected list '%s'" % [sid, k])
	return out


func _validate_entity(sid: String, e: Dictionary) -> String:
	var s: Dictionary = outpost.structures[sid]
	var mid := String(s.module_id)
	match kind_of(sid):
		"machine":
			if String(e.recipe) != "" and not (recipe(String(e.recipe)).get("machines", []) as Array).has(mid):
				return "recipe %s does not run on %s" % [String(e.recipe), mid]
			if String(e.recipe) == "" and int(e.progress_ms) > 0:
				return "progress without a recipe"
			if String(e.recipe) != "" and int(e.progress_ms) >= int(recipe(String(e.recipe)).ms):
				return "progress past the cycle"
		"conveyor", "conveyor_link":
			if (e.items as Array).size() > int(bdef(mid).get("capacity", 4)):
				return "more items than the belt holds"
		"flow":
			if (e.buf as Array).size() > 2:
				return "flow buffer over 2"
		"inserter":
			if String(e.held) != "" and db != null and not db.has_item(String(e.held)):
				return "unknown held item"
			if String(e.filter) != "" and db != null and not db.has_item(String(e.filter)):
				return "unknown filter item"
			if int(e.t_ms) > int(bdef(mid).get("swing_ms", 1200)):
				return "swing past its end"
		"battery":
			if int(e.charge_j) > battery_cap(sid):
				return "charge over capacity"
		"lift":
			var tl := String(e.target_layer)
			if tl != "" and not LAYER_ORDER.has(tl):
				return "unknown target layer"
		"item_lift":
			if not String(e.dir) in ["up", "down"]:
				return "bad item_lift dir"
			var bcap := int(bdef(mid).get("buffer_slots", 4))
			if (e.in_buf as Array).size() > bcap or (e.out_buf as Array).size() > bcap:
				return "item_lift buffer overflow"
			if int(e.t_ms) > int(bdef(mid).get("transfer_ms", 1200)):
				return "item_lift timer past end"
	return ""
