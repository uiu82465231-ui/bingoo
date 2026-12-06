class_name IndustryDrones
extends RefCounted
## Phase 4M cargo drones and cargo lifts (rules only; part of IndustryState).
##
## A cargo drone is registered at a Cargo Drone Station / Depot (its home dock)
## from a drone airframe item. Its route is source -> destination on the home
## layer: it loads at the source, flies, unloads, flies home and charges at the
## dock. Position (whole mm), energy (J), cargo and leg are saved, also while
## flying. It turns home early when its energy only just covers the way back
## (Emergency Return). Flight is logic only: it does not need loaded chunks.
##
## A Cargo Lift sends its contents to the first Cargo Lift (lowest id) on its
## target layer; the trip takes layer_ms per layer and needs power.

const STATES := ["Docked", "Charging", "Loading", "Flying", "Unloading", "Returning", "Waiting",
	"Emergency Return", "No Route", "Destination Full", "Waiting for Lift", "Transferring"]
const KINDS := ["light_cargo_drone", "industrial_cargo_drone", "heavy_transport_drone"]
const INV_KINDS := ["drone_station", "storage", "legacy_storage", "lift"]

## Weak link back to the owner (no reference cycle, so a discarded game state is freed).
var _ind_ref: WeakRef
var ind: IndustryState:
	get:
		return _ind_ref.get_ref() as IndustryState
var drones: Dictionary = {}       # id -> drone Dictionary
var next_id := 1
## Runtime pickup reservations (sid|item -> count) preventing race with inserters/haulers (derived, not saved).
var _reserved: Dictionary = {}


func _init(p_ind: IndustryState) -> void:
	_ind_ref = weakref(p_ind)


func reset() -> void:
	drones = {}
	next_id = 1
	_reserved = {}


func reserved_at(sid: String, item: String) -> int:
	return int(_reserved.get(sid + "|" + item, 0))


func _rebuild_reservations() -> void:
	_reserved.clear()
	for id in _ids():
		var d: Dictionary = drones[id]
		if bool(d.flying) and String(d.leg) == "pickup" and String(d.src) != "" and String(d.item) != "":
			var cap := int(d.get("batch_size", 0))
			if cap <= 0:
				cap = int(stats_of(String(d.kind)).get("capacity", 10))
			var k := String(d.src) + "|" + String(d.item)
			_reserved[k] = int(_reserved.get(k, 0)) + cap


func find_lift_bridge(from_layer: String, to_layer: String) -> Dictionary:
	if from_layer == "" or to_layer == "" or from_layer == to_layer:
		return {}
	var from_sid := ""
	var to_sid := ""
	for sid in ind._sorted_sids():
		if ind.kind_of(sid) != "lift":
			continue
		var lay := ind.layer_of(sid)
		if lay == from_layer and from_sid == "":
			from_sid = sid
		elif lay == to_layer and to_sid == "":
			to_sid = sid
	if from_sid != "" and to_sid != "":
		return {"from_lift": from_sid, "to_lift": to_sid}
	return {}


## Phase 4P P5: Automated cross-layer logistics dispatch pairing a source-layer drone,
## paired Surface/Underground Transfer Hubs (or Cargo Lifts), and a destination-layer drone.
func set_cross_layer_route(src_drone_id: String, dst_drone_id: String, src: String, dst: String,
		item: String = "", min_stock := 0, max_stock := 0, batch_size := 0) -> String:
	if not drones.has(src_drone_id) or not drones.has(dst_drone_id):
		return "Cross-layer route requires an active drone on both layers"
	var from_l := ind.layer_of(src)
	var to_l := ind.layer_of(dst)
	if from_l == to_l:
		return set_route(src_drone_id, src, dst, item)
	var br := find_lift_bridge(from_l, to_l)
	if br.is_empty():
		return "Build a Transfer Hub / Cargo Lift on both %s and %s first" % [from_l, to_l]
	var fl := String(br.from_lift)
	var tl := String(br.to_lift)
	var err1 := set_route(src_drone_id, src, fl, item)
	if err1 != "":
		return err1
	var err2 := set_route(dst_drone_id, tl, dst, item)
	if err2 != "":
		return err2
	set_lift_target(fl, to_l)
	set_route_policy(src_drone_id, min_stock, 0, batch_size)
	set_route_policy(dst_drone_id, 0, max_stock, batch_size)
	return ""


func set_route_policy(id: String, min_stock := 0, max_stock := 0, batch_size := 0) -> bool:
	if not drones.has(id):
		return false
	var d: Dictionary = drones[id]
	if min_stock > 0:
		d["min_stock"] = min_stock
	else:
		d.erase("min_stock")
	if max_stock > 0:
		d["max_stock"] = max_stock
	else:
		d.erase("max_stock")
	if batch_size > 0:
		d["batch_size"] = batch_size
	else:
		d.erase("batch_size")
	return true


func drone_eta_s(id: String) -> float:
	if not drones.has(id):
		return 0.0
	var d: Dictionary = drones[id]
	if not bool(d.flying):
		return 0.0
	var st := stats_of(String(d.kind))
	if String(d.state) in ["Loading", "Unloading"]:
		return maxf(0.0, float(int(st.get("load_ms", 2000)) - int(d.t_ms)) / 1000.0)
	var pos := Vector2i(int(d.x_mm), int(d.z_mm))
	var dist_m := float(_dist_mm(pos, _target_mm(d))) / 1000.0
	var spd := maxf(0.5, float(st.get("speed_mps", 6.0)))
	return snappedf(dist_m / spd, 0.1)


func stats_of(kind: String) -> Dictionary:
	return (ind.tune("drone_stats", {}) as Dictionary).get(kind, {})


func on_topology() -> void:
	pass


func _ids() -> Array:
	var ids := drones.keys()
	ids.sort_custom(func(a, b): return int(String(a).get_slice("_", 1)) < int(String(b).get_slice("_", 1)))
	return ids


func docks_of(sid: String) -> int:
	if not ind.outpost.structures.has(sid):
		return 0
	return int(ind.bdef(String(ind.outpost.structures[sid].module_id)).get("docks", 0))


func drones_at(sid: String) -> Array:
	var out: Array = []
	for id in _ids():
		if String(drones[id].home) == sid:
			out.append(drones[id])
	return out


## Drones docked at their home station (counted in that station's contents).
func drones_home(sid: String) -> Array:
	var out: Array = []
	for d in drones_at(sid):
		if not bool(d.flying):
			out.append(d)
	return out


func drones_flying() -> Array:
	var out: Array = []
	for id in _ids():
		if bool(drones[id].flying):
			out.append(drones[id])
	return out


func has_flying_from(sid: String) -> bool:
	for d in drones_at(sid):
		if bool(d.flying):
			return true
	return false


func _home_mm(sid: String) -> Vector2i:
	var p: Vector3 = ind.outpost.structures[sid].position
	return Vector2i(int(round(p.x * 1000.0)), int(round(p.z * 1000.0)))


## Register a drone airframe from the bag at a station with a free dock.
func register(sid: String, bag: Inventory, kind: String = "") -> String:
	if ind.kind_of(sid) != "drone_station" or docks_of(sid) <= 0:
		return "Drones dock at a Cargo Drone Station or Depot"
	if drones_at(sid).size() >= docks_of(sid):
		return "Every dock here is taken (%d)" % docks_of(sid)
	var pick := kind
	if pick == "":
		for k in KINDS:
			if bag.count(k) > 0:
				pick = k
	if pick == "" or bag.count(pick) <= 0:
		return "Carry a cargo drone (make one at an assembler)"
	bag.remove({pick: 1})
	var id := "drone_%d" % next_id
	next_id += 1
	var h := _home_mm(sid)
	drones[id] = {"id": id, "kind": pick, "home": sid, "layer": ind.layer_of(sid), "state": "No Route",
		"energy_j": int(stats_of(pick).get("energy_j", 300000)), "x_mm": h.x, "z_mm": h.y, "flying": false,
		"leg": "", "t_ms": 0, "cargo": {}, "src": "", "dst": "", "item": "", "enabled": true, "trips": 0, "delivered": 0}
	return ""


## Take a docked drone back as an item (cargo goes into the station).
func unregister(id: String, bag: Inventory) -> String:
	if not drones.has(id):
		return "No such drone"
	var d: Dictionary = drones[id]
	if bool(d.flying):
		return "Recall it first"
	if not (d.cargo as Dictionary).is_empty():
		return "Unload its cargo first"
	if bag.space_for(String(d.kind)) <= 0:
		return "Bag full"
	bag.add(String(d.kind), 1)
	drones.erase(id)
	return ""


func _has_inv(sid: String) -> bool:
	return INV_KINDS.has(ind.kind_of(sid))


func route_block(id: String, src: String, dst: String) -> String:
	if not drones.has(id):
		return "No such drone"
	var d: Dictionary = drones[id]
	if not _has_inv(src) or not _has_inv(dst):
		return "Routes run between stations, platforms and storage"
	if src == dst:
		return "Source and destination are the same"
	if ind.layer_of(src) != String(d.layer) or ind.layer_of(dst) != String(d.layer):
		return "Drones fly on their own layer (use a Cargo Lift between layers)"
	var st := stats_of(String(d.kind))
	var h := Vector2(float(d.x_mm), float(d.z_mm)) / 1000.0
	var hp: Vector3 = ind.outpost.structures[String(d.home)].position
	h = Vector2(hp.x, hp.z)
	var a := ind._pos2(src)
	var b := ind._pos2(dst)
	var trip := h.distance_to(a) + a.distance_to(b) + b.distance_to(h)
	if trip > float(st.get("range_m", 160)):
		return "Out of range: %.0f m round trip, %s flies %d m" % [trip, String(st.get("name", d.kind)), int(st.get("range_m", 160))]
	return ""


func set_route(id: String, src: String, dst: String, item: String = "") -> String:
	var why := route_block(id, src, dst)
	if why != "":
		return why
	var d: Dictionary = drones[id]
	d.src = src
	d.dst = dst
	d.item = item
	d.enabled = true
	if not bool(d.flying):
		d.state = "Docked"
	return ""


func clear_route(id: String) -> void:
	if drones.has(id):
		var d: Dictionary = drones[id]
		d.src = ""
		d.dst = ""
		d.item = ""
		if bool(d.flying):
			_go(d, "home", "Returning")
		else:
			d.state = "No Route"


## Fly home now (cargo kept).
func recall(id: String) -> String:
	if not drones.has(id):
		return "No such drone"
	var d: Dictionary = drones[id]
	d.enabled = false
	if bool(d.flying):
		_go(d, "home", "Returning")
	return ""


func resume(id: String) -> void:
	if drones.has(id):
		drones[id].enabled = true


func wants_charge(sid: String) -> bool:
	match ind.kind_of(sid):
		"drone_station":
			for d in drones_home(sid):
				if int(d.energy_j) < int(stats_of(String(d.kind)).get("energy_j", 0)):
					return true
		"drone_pad":
			for o in ind.ent:
				if ind.kind_of(String(o)) == "drone_station" and ind.layer_of(String(o)) == ind.layer_of(sid) \
						and ind._pos2(String(o)).distance_to(ind._pos2(sid)) <= 4.0 and wants_charge(String(o)):
					return true
	return false


func _pad_bonus(sid: String) -> int:
	var n := 0
	for o in ind.ent:
		if ind.kind_of(String(o)) == "drone_pad" and ind.layer_of(String(o)) == ind.layer_of(sid) \
				and ind._pos2(String(o)).distance_to(ind._pos2(sid)) <= 4.0 and ind.satisfaction(String(o)) > 0:
			n += int(round(float(ind.bdef(String(ind.outpost.structures[o].module_id)).get("charge_kw", 6)) * 1000.0)) * ind.satisfaction(String(o)) / 1000
	return n


func _target_mm(d: Dictionary) -> Vector2i:
	var sid := String(d.home)
	match String(d.leg):
		"pickup":
			sid = String(d.src)
		"deliver":
			sid = String(d.dst)
	if not ind.outpost.structures.has(sid):
		sid = String(d.home)
	return _home_mm(sid)


func _go(d: Dictionary, leg: String, state: String) -> void:
	d.leg = leg
	d.state = state
	d.flying = true
	d.t_ms = 0


func _dist_mm(a: Vector2i, b: Vector2i) -> int:
	return int(round(Vector2(a).distance_to(Vector2(b))))


## Joules to fly `mm` millimetres.
func _cost(d: Dictionary, mm: int) -> int:
	return (int(stats_of(String(d.kind)).get("j_per_m", 900)) * mm + 999) / 1000


func _trip_cost(d: Dictionary) -> int:
	var h := _home_mm(String(d.home))
	var a := _home_mm(String(d.src))
	var b := _home_mm(String(d.dst))
	return _cost(d, _dist_mm(h, a) + _dist_mm(a, b) + _dist_mm(b, h)) * 11 / 10


func _cargo_n(d: Dictionary) -> int:
	var n := 0
	for k in d.cargo:
		n += int(d.cargo[k])
	return n


func step(dt: int) -> void:
	_rebuild_reservations()
	for id in _ids():
		_drone_step(drones[id], dt)
	for sid in ind._sorted_sids():
		if ind.kind_of(sid) == "lift":
			_lift_step(sid, dt)
	_rebuild_reservations()


func _drone_step(d: Dictionary, dt: int) -> void:
	var st := stats_of(String(d.kind))
	var home := String(d.home)
	if not ind.outpost.structures.has(home):
		return
	if not bool(d.flying):
		# Docked: charge from the station (and pads next to it) while they have power.
		var cap := int(st.get("energy_j", 300000))
		if int(d.energy_j) < cap:
			var w := int(round(float(st.get("charge_kw", 6)) * 1000.0)) * ind.satisfaction(home) / 1000 + _pad_bonus(home)
			d.energy_j = mini(cap, int(d.energy_j) + w * dt / 1000)
		if _cargo_n(d) > 0 and (home == String(d.dst) or String(d.dst) == ""):
			_unload_into(d, home)
			d.state = "Destination Full" if _cargo_n(d) > 0 else ("No Route" if String(d.dst) == "" else "Docked")
			return
		if String(d.src) == "" or String(d.dst) == "":
			d.state = "No Route"
			return
		if not bool(d.enabled):
			d.state = "Docked"
			return
		if int(d.energy_j) < mini(cap, _trip_cost(d)):
			d.state = "Charging"
			return
		if _cargo_n(d) > 0:
			_go(d, "deliver", "Flying")
			return
		if not _source_ready(d):
			d.state = "Waiting"
			return
		if home == String(d.src):
			d.leg = "pickup"
			d.state = "Loading"
			d.flying = true       # off the dock while it works the route
			d.t_ms = 0
			return
		_go(d, "pickup", "Flying")
		return
	match String(d.state):
		"Loading":
			d.t_ms = int(d.t_ms) + dt
			if int(d.t_ms) >= int(st.get("load_ms", 2000)):
				_load_from(d, String(d.src))
				if _cargo_n(d) == 0:
					_go(d, "home", "Returning")
				elif String(d.dst) == String(d.src):
					_go(d, "home", "Returning")
				else:
					_go(d, "deliver", "Flying")
			return
		"Unloading":
			d.t_ms = int(d.t_ms) + dt
			if int(d.t_ms) >= int(st.get("load_ms", 2000)):
				_unload_into(d, String(d.dst))
				d.trips = int(d.trips) + 1
				_go(d, "home", "Destination Full" if _cargo_n(d) > 0 else "Returning")
			return
	# Flying a leg.
	var pos := Vector2i(int(d.x_mm), int(d.z_mm))
	var tgt := _target_mm(d)
	var to_home := _dist_mm(pos, _home_mm(home))
	if String(d.leg) != "home" and int(d.energy_j) <= _cost(d, to_home) + int(st.get("j_per_m", 900)) * 4:
		_go(d, "home", "Emergency Return")
		tgt = _target_mm(d)
	var left := _dist_mm(pos, tgt)
	var speed := float(st.get("speed_mps", 6.0))
	if int(d.energy_j) <= 0:
		speed *= 0.25      # flat battery: crawls home on reserve cells, nothing more is drawn
	var mv := mini(left, int(round(speed * float(dt))))
	if left > 0:
		var dir := Vector2(tgt - pos) / float(left)
		var np := Vector2(pos) + dir * float(mv)
		d.x_mm = int(round(np.x)) if mv < left else tgt.x
		d.z_mm = int(round(np.y)) if mv < left else tgt.y
		d.energy_j = maxi(0, int(d.energy_j) - _cost(d, mv))
	if mv >= left:
		d.x_mm = tgt.x
		d.z_mm = tgt.y
		match String(d.leg):
			"pickup":
				d.state = "Loading"
				d.t_ms = 0
			"deliver":
				d.state = "Unloading"
				d.t_ms = 0
			_:
				d.flying = false
				d.leg = ""
				d.state = "Docked"
				if _cargo_n(d) > 0 and home != String(d.dst):
					d.state = "Destination Full"


func _source_ready(d: Dictionary) -> bool:
	var src := String(d.src)
	var dst := String(d.dst)
	if not ind.outpost.structures.has(src) or not ind.outpost.structures.has(dst):
		return false
	var it := ind.peek_take(src, String(d.item))
	if it == "" or not ind.can_accept(dst, it):
		return false
	var min_s := int(d.get("min_stock", 0))
	if min_s > 0:
		var have_src := int(ind.contents_of(src).get(it, 0))
		if have_src <= min_s:
			return false
	var max_s := int(d.get("max_stock", 0))
	if max_s > 0:
		var have_dst := int(ind.contents_of(dst).get(it, 0))
		if have_dst >= max_s:
			return false
	return true


func _load_from(d: Dictionary, src: String) -> void:
	var cap := int(stats_of(String(d.kind)).get("capacity", 10))
	var bsz := int(d.get("batch_size", 0))
	if bsz > 0:
		cap = mini(cap, bsz)
	var min_s := int(d.get("min_stock", 0))
	var guard := 0
	while _cargo_n(d) < cap and guard < 200:
		guard += 1
		var it := ind.peek_take(src, String(d.item))
		if it == "":
			break
		if min_s > 0 and int(ind.contents_of(src).get(it, 0)) <= min_s:
			break
		if not ind.take(src, it):
			break
		IndustryState._dict_add(d.cargo, it, 1)


func _unload_into(d: Dictionary, dst: String) -> void:
	var keys := (d.cargo as Dictionary).keys()
	keys.sort()
	for k in keys:
		while int((d.cargo as Dictionary).get(k, 0)) > 0 and ind.accept(dst, String(k)):
			IndustryState._dict_add(d.cargo, String(k), -1)
			d.delivered = int(d.delivered) + 1


func release_site(sid: String) -> void:
	for id in _ids():
		var d: Dictionary = drones[id]
		if String(d.home) == sid:
			drones.erase(id)          # docked drones are refunded by the station's contents
			continue
		if String(d.src) == sid or String(d.dst) == sid:
			clear_route(String(id))


# --- Cargo lift ---------------------------------------------------------------------------------

func lift_partner(sid: String) -> String:
	var tl := String(ind.ent[sid].target_layer)
	if tl == "" or tl == ind.layer_of(sid):
		return ""
	for o in ind._sorted_sids():
		if ind.kind_of(o) == "lift" and ind.layer_of(o) == tl:
			return o
	return ""


func set_lift_target(sid: String, layer: String) -> String:
	if ind.kind_of(sid) != "lift":
		return "Not a cargo lift"
	if layer != "" and not IndustryState.LAYER_ORDER.has(layer):
		return "Unknown layer"
	ind.ent[sid].target_layer = layer
	return "" if layer == "" or lift_partner(sid) != "" else "No Cargo Lift on that layer yet"


func _lift_step(sid: String, dt: int) -> void:
	var e: Dictionary = ind.ent[sid]
	var b := ind.bdef(String(ind.outpost.structures[sid].module_id))
	var tr: Array = e.transit
	if not tr.is_empty():
		e.transit_ms = maxi(0, int(e.transit_ms) - dt * ind.satisfaction(sid) / 1000)
		if int(e.transit_ms) > 0:
			e.status = "Moving" if ind.satisfaction(sid) > 0 else "No Power"
			return
		var to := String(e.transit_to)
		if not ind.ent.has(to):
			to = lift_partner(sid)
		if to == "":
			e.status = "No Partner Lift"
			return
		var inv: Inventory = ind.ent[to].inv
		for st in tr.duplicate():
			var n := int(st[1])
			var left := inv.add(String(st[0]), n)
			if left == 0:
				tr.erase(st)
			else:
				st[1] = left
		e.status = "Destination Full" if not tr.is_empty() else "Idle"
		return
	var partner := lift_partner(sid)
	var src: Inventory = e.inv
	if partner == "" or src.is_empty():
		e.status = "Idle" if partner != "" else ("Set a target layer" if String(e.target_layer) == "" else "No Partner Lift")
		return
	var cap := int(b.get("batch", b.get("capacity", 20)))
	var moved := 0
	for st2 in src.stacks.duplicate(true):
		var n2 := mini(int(st2.count), cap - moved)
		if n2 <= 0:
			break
		src.remove({String(st2.item_id): n2})
		tr.append([String(st2.item_id), n2])
		moved += n2
	var depth := absi(IndustryState.LAYER_ORDER.find(String(e.target_layer)) - IndustryState.LAYER_ORDER.find(ind.layer_of(sid)))
	e.transit_ms = int(b.get("time_per_layer_ms", b.get("layer_ms", 15000))) * maxi(1, depth)
	e.transit_to = partner
	e.status = "Moving"


# --- Save -------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out := {}
	for id in _ids():
		out[id] = (drones[id] as Dictionary).duplicate(true)
	return {"next_id": next_id, "list": out}


func load_dict(d: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	if not d is Dictionary or not (d as Dictionary).get("list") is Dictionary or not IndustryState._is_int((d as Dictionary).get("next_id")):
		errs.append("industry_4m.drones: bad block")
		return errs
	var rebuilt := {}
	var per_home := {}
	for id in d.list:
		var v: Variant = d.list[id]
		if not v is Dictionary:
			errs.append("industry_4m.drones.%s: not a record" % String(id))
			continue
		var r: Dictionary = v
		for k in ["kind", "home", "layer", "state", "energy_j", "x_mm", "z_mm", "flying", "leg", "t_ms", "cargo", "src", "dst", "item", "enabled", "trips", "delivered"]:
			if not r.has(k):
				errs.append("industry_4m.drones.%s: missing %s" % [String(id), k])
		if not errs.is_empty():
			continue
		if not KINDS.has(String(r.kind)) or not STATES.has(String(r.state)) or not String(r.leg) in ["", "pickup", "deliver", "home"]:
			errs.append("industry_4m.drones.%s: bad kind/state/leg" % String(id))
			continue
		if ind.kind_of(String(r.home)) != "drone_station" or ind.layer_of(String(r.home)) != String(r.layer):
			errs.append("industry_4m.drones.%s: home station missing" % String(id))
			continue
		for k in ["energy_j", "t_ms", "trips", "delivered"]:
			if not IndustryState._is_int(r[k]) or int(r[k]) < 0:
				errs.append("industry_4m.drones.%s: %s must be a whole number" % [String(id), k])
		for k in ["x_mm", "z_mm"]:
			if not IndustryState._is_int(r[k]):
				errs.append("industry_4m.drones.%s: %s must be whole mm" % [String(id), k])
		if int(r.energy_j) > int(stats_of(String(r.kind)).get("energy_j", 0)):
			errs.append("industry_4m.drones.%s: energy over capacity" % String(id))
		if not r.cargo is Dictionary:
			errs.append("industry_4m.drones.%s: bad cargo" % String(id))
			continue
		var n := 0
		var cg := {}
		for iid in r.cargo:
			if not IndustryState._is_int(r.cargo[iid]) or int(r.cargo[iid]) <= 0 or (ind.db != null and not ind.db.has_item(String(iid))):
				errs.append("industry_4m.drones.%s: bad cargo entry" % String(id))
			else:
				cg[String(iid)] = int(r.cargo[iid])
				n += int(r.cargo[iid])
		if n > int(stats_of(String(r.kind)).get("capacity", 10)):
			errs.append("industry_4m.drones.%s: cargo over capacity" % String(id))
		for k in ["src", "dst"]:
			if String(r[k]) != "" and not ind.outpost.structures.has(String(r[k])):
				errs.append("industry_4m.drones.%s: %s structure missing" % [String(id), k])
		per_home[String(r.home)] = int(per_home.get(String(r.home), 0)) + 1
		var nr := r.duplicate(true)
		nr["cargo"] = cg
		nr["id"] = String(id)
		for k in ["energy_j", "t_ms", "trips", "delivered", "x_mm", "z_mm"]:
			nr[k] = int(r[k])
		for ok in ["min_stock", "max_stock", "batch_size"]:
			if r.has(ok):
				nr[ok] = maxi(0, int(r[ok]))
		nr["flying"] = r.flying == true
		nr["enabled"] = r.enabled == true
		rebuilt[String(id)] = nr
	for h in per_home:
		if int(per_home[h]) > docks_of(String(h)):
			errs.append("industry_4m.drones: more drones than docks at %s" % String(h))
	if errs.is_empty():
		drones = rebuilt
		next_id = int(d.next_id)
	return errs
