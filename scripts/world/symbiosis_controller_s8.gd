class_name SymbiosisControllerS8
extends Node3D
## Sprint 8 scene side (`ForestLanding.symb_ctl`). Rules: SymbiosisS8 (`state.symb8`).
## * Bait: Shift+R (sim action `bait`) drops a cooked meal in front of the explorer: a small marker (meal + amber ring, no light,
##   no per-frame work); `feed_brain` offers the nearest bait to each Basalt Behemoth brain, `on_megafauna_event` handles the lure
##   roar, the eaten bait and a monolith hit.
## * Sealed Basalt Monoliths: `build_monolith` (from FrontierController._load_chunk) builds the intact rock (Layer-1, climbable, E = hint
##   toast) or, once breached, rubble around a hidden mine shaft whose E point (DigControllerS6.KIND_CAVE) climbs down to L-1.
## * Canopy clusters on a Titan's back (`MegafaunaBodyS7.canopy_points`): E harvests (SymbiosisS8.harvest_canopy).
## * L-1 tremors: polled 4x/s only while the explorer is in L-1: giants walking near the surface point above the shaft rumble
##   (SFX + the megafauna camera shake, which respects Settings -> Screen Shake) and shake loose Fallen Crystal Shards (E).

const POLL_S := 0.25
const MAX_SHARD_NODES := 4
const SHARD_CLEAR_M := 1.6          # from any other E point (ladders, shafts, exits) and the layer entry / exit
const MONOLITH_R := 1.4

static var _mat_basalt: StandardMaterial3D
static var _mat_bait: StandardMaterial3D
static var _mat_ring: StandardMaterial3D

var host                             # ForestLanding
var bait_nodes: Dictionary = {}      # bait id -> Node3D
var shard_nodes: Array[Interactable] = []
var shatters := 0
var rumbles := 0
var shards_spawned := 0
var shards_collected := 0
var last_tremor: Dictionary = {}
var last_hint := ""
var _rev_seen := -1
var _wraps_seen := -1
var _poll_left := 0.0


func setup(p_host) -> void:
	host = p_host
	name = "SymbiosisS8"


func s8() -> SymbiosisS8:
	return host.state.symb8


func apply_world() -> void:
	for id in bait_nodes:
		if is_instance_valid(bait_nodes[id]):
			(bait_nodes[id] as Node).queue_free()
	bait_nodes.clear()
	_clear_shards()
	_rev_seen = -1
	sync_baits()


func on_home_surface() -> bool:
	var st = host.state
	return st.planet_id == Phase2BState.HOME and not st.cave.in_cave and not st.ug.is_underground() and not st.in_dungeon() \
		and String(st.location) != "ship"


func in_l1() -> bool:
	var st = host.state
	return st.planet_id == Phase2BState.HOME and st.ug.is_underground() and String(st.ug.current_layer) == SymbiosisS8.TREMOR_LAYER


## Called every physics frame by ForestLanding (cheap unless something changed).
func tick(delta: float) -> void:
	if host == null or host.state == null or host.state.symb8 == null:
		return
	var wraps: int = host.wrap_ctl.wraps if host.get("wrap_ctl") != null and host.wrap_ctl != null else 0
	if s8().rev != _rev_seen or wraps != _wraps_seen:
		_wraps_seen = wraps
		sync_baits()
	if in_l1():
		_poll_left -= delta
		if _poll_left <= 0.0:
			_poll_left = POLL_S
			tremor_poll()
	elif not shard_nodes.is_empty():
		_clear_shards()


# --- bait ---------------------------------------------------------------------------------------------------------------

## Shift+R: drop the first cooked meal of the bag as bait in front of the explorer. {ok, reason}.
func place_bait() -> Dictionary:
	var p = host.player
	var why := ""
	if not on_home_surface():
		why = "Bait only works out on the planet surface"
	elif p.traverse != "walk" or p.in_vehicle or p.remote_control or p.is_down or not p.is_on_floor():
		why = "Stand on solid ground to drop bait"
	if why != "":
		host.hud.show_toast(why, 2.0)
		return {"ok": false, "reason": why}
	var dir := Vector3(p.aim_dir.x, 0.0, p.aim_dir.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var at: Vector3 = p.global_position + dir * SymbiosisS8.BAIT_PLACE_M
	var floor_y = _floor_y(at, p.global_position.y)
	if floor_y == null:
		at = p.global_position
	var r := s8().place_bait(host.state.bag, at)
	if not bool(r.ok):
		host.hud.show_toast(String(r.reason), 2.2)
		return r
	host.hud.show_toast("Dropped %s as bait (%d s): a Basalt Behemoth within %d m will charge it" % [_item_name(String(r.item)),
		SymbiosisS8.BAIT_MS / 1000, int(MegafaunaS7.def("basalt_behemoth").lure.range_m)], 3.0)
	SfxSynth.play_tone(self, &"deposit", -8.0)
	sync_baits()
	host._autosave("bait_s8")
	return r


func sync_baits() -> void:
	if host == null or host.state == null or host.state.symb8 == null:
		return
	_rev_seen = s8().rev
	var want := {}
	if on_home_surface():
		for b in s8().baits:
			want[int((b as Dictionary).id)] = b
	for id in bait_nodes.keys():
		if not want.has(id):
			if is_instance_valid(bait_nodes[id]):
				(bait_nodes[id] as Node).queue_free()
			bait_nodes.erase(id)
	var pp: Vector3 = host.player.global_position
	for id in want:
		var b: Dictionary = want[id]
		if not bait_nodes.has(id) or not is_instance_valid(bait_nodes[id]):
			bait_nodes[id] = _build_bait(int(id))
		var img := WorldWrap.nearest_image(Vector3(pp.x, 0.0, pp.z), s8().bait_pos(b))
		var y = _floor_y(img, pp.y)
		(bait_nodes[id] as Node3D).global_position = Vector3(img.x, float(y) if y != null else 0.0, img.z)


static func _mat(c: Color, glow: float, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Meal + amber ground ring; meshes set before the node enters the tree (small: never an occlusion candidate), no light.
func _build_bait(id: int) -> Node3D:
	if _mat_bait == null:
		_mat_bait = _mat(Color(0.72, 0.38, 0.18), 0.35)
		_mat_ring = _mat(Color(1.0, 0.68, 0.22), 1.4, true)
	var n := Node3D.new()
	n.name = "Bait_%d" % id
	var meal := MeshInstance3D.new()
	meal.name = "Meal"
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.26
	meal.mesh = sm
	meal.material_override = _mat_bait
	meal.position = Vector3(0.0, 0.13, 0.0)
	meal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(meal)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.6
	ring.mesh = tm
	ring.material_override = _mat_ring
	ring.position = Vector3(0.0, 0.03, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	add_child(n)
	return n


## Offers the nearest bait in lure range to a lure-able brain, and the intact monoliths of the resident chunks as obstacles.
func feed_brain(b: MegafaunaBodyS7) -> void:
	var lure: Dictionary = b.brain.def.get("lure", {})
	var bait := s8().nearest_bait(b.canon_pos, float(lure.get("range_m", 30.0)))
	if b.brain.state == MegafaunaBrainS7.S.LURED or b.brain.state == MegafaunaBrainS7.S.CHARGE_BAIT:
		var cur := s8().bait_by_id(b.brain.lure_id)
		if not cur.is_empty():
			bait = cur
	b.brain.bait = {} if bait.is_empty() else {"id": int(bait.id), "pos": s8().bait_pos(bait)}
	b.brain.obstacles = intact_monoliths()


func on_megafauna_event(b: MegafaunaBodyS7, ev: Dictionary) -> void:
	match String(ev.get("kind", "")):
		"telegraph":
			if String(ev.get("attack", "")) == "lure":
				s8().note_lure()
				host.hud.show_toast("The %s smells the bait: it lowers its head to charge!" % b.display_name, 2.6)
				SfxSynth.play_tone(self, &"ore_hit", -4.0)
		"bait_reached":
			if s8().consume_bait(int(ev.get("id", -1))):
				host.hud.show_toast("The %s gulps down the bait" % b.display_name, 2.0)
				sync_baits()
		"lure_timeout":
			s8().consume_bait(int(ev.get("id", -1)))
			sync_baits()
		"monolith_hit":
			shatter(String(ev.get("key", "")), b)


# --- monoliths ----------------------------------------------------------------------------------------------------------

## The chunk's Sealed Basalt Monolith spot ({} when it has none, or when one of the explorer's structures / utilities, beacons
## included, already stands there). FrontierController adds `SymbiosisS8.avoid_shape(m)` to the chunk's scatter keep-outs.
func monolith_spot(spec: Dictionary, avoid: Array) -> Dictionary:
	if String(spec.get("biome", "")) != SymbiosisS8.MONOLITH_BIOME or bool(spec.get("is_partial", false)) \
			or bool(spec.get("has_road", false)) or int(spec.get("cz", 0)) == 0:
		return {}
	var m := SymbiosisS8.monolith_for(spec, host.state.frontier.world_seed)
	if m.is_empty():
		return {}
	var mp: Vector3 = m.pos
	if DestructibleWorldS5.in_avoid(Vector2(mp.x, mp.z), SymbiosisS8.MONOLITH_CLEAR_R, avoid):
		return {}
	return m


## Builds the monolith (or its breached hidden shaft) under the chunk root. Returns the record kept in
## FrontierController.resident[k].s8_monolith: {key, pos (canonical), node}.
func build_monolith(root: Node3D, m: Dictionary) -> Dictionary:
	if m.is_empty():
		return {}
	var mp: Vector3 = m.pos
	var n := Node3D.new()
	n.name = "MonolithS8"
	n.position = mp
	n.rotation.y = float(m.yaw)
	root.add_child(n)
	var rec := {"key": String(m.key), "pos": mp, "node": n}
	_dress_monolith(rec)
	return rec


func _dress_monolith(rec: Dictionary) -> void:
	var n: Node3D = rec.node
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()
	var key := String(rec.key)
	if _mat_basalt == null:
		_mat_basalt = _mat(Color(0.16, 0.14, 0.17), 0.0)
	if not s8().is_breached(key):
		var mi := MeshInstance3D.new()
		mi.name = "Rock"
		mi.mesh = WorldMeshBuilderS5.mesh("rock_outcrop")
		mi.scale = Vector3(2.4, 2.3, 2.4)
		mi.material_override = _mat_basalt
		n.add_child(mi)
		var seam := MeshInstance3D.new()
		seam.name = "Seal"
		seam.mesh = WorldMeshBuilderS5.mesh("crystal")
		seam.scale = Vector3.ONE * 0.55
		seam.position = Vector3(0.0, 1.6, 0.0)
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(seam)
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("climbable")
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = MONOLITH_R
		cyl.height = 3.6
		cs.shape = cyl
		cs.position = Vector3(0.0, 1.8, 0.0)
		body.add_child(cs)
		n.add_child(body)
		var it := Interactable.new()
		it.name = "Use"
		it.kind = SymbiosisS8.MONOLITH_KIND
		it.target_id = key
		it.prompt = "Sealed Basalt Monolith"
		it.range_m = 2.6
		it.max_height_diff = 1.4
		it.needs_facing = false
		it.position = Vector3(0.0, 0.6, 0.0)
		n.add_child(it)
	else:
		var rub := MeshInstance3D.new()
		rub.name = "Rubble"
		rub.mesh = WorldMeshBuilderS5.mesh("rubble")
		rub.scale = Vector3.ONE * 2.2
		rub.material_override = _mat_basalt
		rub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(rub)
		var shaft := MeshInstance3D.new()
		shaft.name = "HiddenShaft"
		shaft.mesh = WorldMeshBuilderS5.mesh("mine_shaft")
		n.add_child(shaft)
		var it2 := Interactable.new()
		it2.name = "EnterShaft"
		it2.kind = DigControllerS6.KIND_CAVE
		it2.target_id = key
		it2.prompt = "Enter the hidden shaft"
		it2.range_m = 2.0
		it2.needs_facing = false
		it2.position = Vector3(0.0, 0.3, 0.0)
		it2.set_meta("front", (rec.pos as Vector3) + Vector3(0.0, 0.0, 2.2))
		n.add_child(it2)


## The intact monoliths of the resident Frontier chunks: [{key, pos}] canonical (obstacles for a lured charge).
func intact_monoliths() -> Array:
	var out: Array = []
	if host.frontier_ctl == null:
		return out
	for k in host.frontier_ctl.resident:
		var m: Dictionary = (host.frontier_ctl.resident[k] as Dictionary).get("s8_monolith", {})
		if not m.is_empty() and not s8().is_breached(String(m.key)):
			out.append({"key": String(m.key), "pos": m.pos})
	return out


func _monolith_rec(key: String) -> Dictionary:
	if host.frontier_ctl == null:
		return {}
	for k in host.frontier_ctl.resident:
		var m: Dictionary = (host.frontier_ctl.resident[k] as Dictionary).get("s8_monolith", {})
		if not m.is_empty() and String(m.key) == key:
			return m
	return {}


## A charging Behemoth smashed into a monolith: breached for good, bonus drops, the hidden shaft opens.
func shatter(key: String, b: MegafaunaBodyS7 = null) -> bool:
	var gs = host.state
	var r := s8().breach(key, gs.bag, gs.locker)
	if not bool(r.get("ok", false)):
		return false
	shatters += 1
	var bits: PackedStringArray = []
	for it in r.items:
		gs.res4j.discover_resource(String(it[0]))
		bits.append("+%d %s" % [int(it[1]), _item_name(String(it[0]))])
	for it in r.to_locker:
		bits.append("%d %s → ship locker" % [int(it[1]), _item_name(String(it[0]))])
	var rec := _monolith_rec(key)
	if not rec.is_empty() and is_instance_valid(rec.node):
		var at: Vector3 = (rec.node as Node3D).global_position
		_dress_monolith(rec)
		var fx: Node = get_tree().current_scene if is_inside_tree() and get_tree().current_scene else self
		ActionJuice.spawn_burst(fx, at + Vector3(0.0, 1.2, 0.0), Color(0.55, 0.42, 0.65, 0.95), 26, 5.5, 0.2, 0.7)
	var mf = host.frontier_ctl.megafauna_s7 if host.frontier_ctl != null else null
	if mf != null:
		mf.add_shake(0.22)
	SfxSynth.play_tone(self, &"ore_hit", -2.0)
	host.hud.show_toast("%s shatters the Sealed Basalt Monolith! %s · a hidden shaft opens" % [
		b.display_name if b != null else "The impact", ", ".join(bits)], 4.0)
	host._autosave("monolith_s8")
	return true


# --- E ------------------------------------------------------------------------------------------------------------------

func owns(it: Interactable) -> bool:
	return it != null and it.kind in [SymbiosisS8.CANOPY_KIND, SymbiosisS8.MONOLITH_KIND, SymbiosisS8.SHARD_KIND]


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	match it.kind:
		SymbiosisS8.CANOPY_KIND:
			if not s8().canopy_ready(it.target_id):
				return "Canopy mushrooms regrowing (%d s)" % ceili(float(s8().canopy_left_ms(it.target_id)) / 1000.0)
			return "[E] Harvest the glowing canopy mushrooms"
		SymbiosisS8.MONOLITH_KIND:
			return "[E] Sealed Basalt Monolith (too hard for hand tools)"
		SymbiosisS8.SHARD_KIND:
			return "[E] Pick up a Fallen Crystal Shard"
	return ""


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	var gs = host.state
	match it.kind:
		SymbiosisS8.CANOPY_KIND:
			var r := s8().harvest_canopy(it.target_id, gs.bag, gs.locker)
			if not bool(r.ok):
				host.hud.show_toast(prompt_for(it), 1.6)
				return true
			host.hud.show_toast("Canopy harvest: %s" % _paid_text(r), 2.6)
			SfxSynth.play_tone(self, &"deposit", -6.0)
			var b := it.get_parent() as MegafaunaBodyS7
			if b != null:
				b.sync_canopy()
			host._autosave("canopy_s8")
		SymbiosisS8.MONOLITH_KIND:
			last_hint = "Sealed Basalt Monolith: far too hard for hand tools. It needs a massive impact: lure a Basalt Behemoth into it with campfire bait (Shift+R)."
			host.hud.show_toast(last_hint, 3.6)
			SfxSynth.play_tone(self, &"ore_hit", -10.0)
		SymbiosisS8.SHARD_KIND:
			var paid := SymbiosisS8._pay(SymbiosisS8.SHARD_ITEMS, gs.bag, gs.locker)
			for e in paid.items:
				gs.res4j.discover_resource(String(e[0]))
			shards_collected += 1
			host.hud.show_toast("Fallen Crystal Shard: %s" % _paid_text(paid), 1.8)
			shard_nodes.erase(it)
			it.queue_free()
	return true


func _paid_text(r: Dictionary) -> String:
	var bits: PackedStringArray = []
	for e in r.get("items", []):
		host.state.res4j.discover_resource(String(e[0]))
		bits.append("+%d %s" % [int(e[1]), _item_name(String(e[0]))])
	for e in r.get("to_locker", []):
		bits.append("%d %s → ship locker" % [int(e[1]), _item_name(String(e[0]))])
	return ", ".join(bits)


func _item_name(iid: String) -> String:
	return String(host._db.item(iid).get("name", iid))


# --- L-1 tremors --------------------------------------------------------------------------------------------------------

## The surface point above the shaft the explorer came down (the L-1 way back up).
func tremor_anchor() -> Vector3:
	return WorldWrap.wrap_pos(host.state.cave.return_pos)


func overhead_giants() -> Array:
	var gs = host.state
	return SymbiosisS8.overhead_giants(gs.frontier, tremor_anchor(), int(gs.game_time_ms),
		func(loot: String) -> bool: return gs.res4j.is_creature_defeated(loot))


## One poll (4x/s in L-1): rumble + shake when a giant is overhead, and maybe a shard drop.
func tremor_poll() -> Dictionary:
	var shaft := SymbiosisS8.shaft_key(tremor_anchor())
	var res := s8().tremor_check(overhead_giants(), shaft)
	if not bool(res.rumble):
		return res
	rumbles += 1
	last_tremor = res
	SfxSynth.play_tone(self, &"ore_hit", -20.0)
	var mf = host.frontier_ctl.megafauna_s7 if host.frontier_ctl != null else null
	if mf != null:
		mf.add_shake(0.08)   # applied by MegafaunaControllerS7._settle_camera only when Settings -> Screen Shake is on
	if int(res.shards) > 0:
		var placed := spawn_shards(int(res.shards))
		s8().note_shards(shaft, placed)
		if placed > 0:
			host.hud.show_toast("The ceiling trembles: %d crystal shard%s shake loose" % [placed, "" if placed == 1 else "s"], 2.2)
	return res


## Up to n shards on open L-1 floor near the explorer: a floor hit at foot level, room for a shard, inside a cave room, clear of
## every other E point (ladders, shafts, exits) and of the layer's entry / exit. Returns how many were placed.
func spawn_shards(n: int) -> int:
	shard_nodes = shard_nodes.filter(func(x: Interactable) -> bool: return is_instance_valid(x))
	var placed := 0
	var p: Vector3 = host.player.global_position
	var spec: Dictionary = host.state.ug.current_spec()
	var seed_i := shards_spawned
	for k in 16:
		if placed >= n or shard_nodes.size() >= MAX_SHARD_NODES:
			break
		var a := TAU * float((k * 5 + seed_i) % 16) / 16.0
		var r := 1.8 + 1.4 * float(k % 3) / 2.0
		var c := p + Vector3(cos(a) * r, 0.0, sin(a) * r)
		var spot := valid_shard_spot(c, p.y, spec)
		if not spot.is_finite():
			continue
		var it := Interactable.new()
		it.name = "FallenShard_%d" % shards_spawned
		it.kind = SymbiosisS8.SHARD_KIND
		it.prompt = "Fallen Crystal Shard"
		it.range_m = 1.6
		it.needs_facing = false
		var mi := MeshInstance3D.new()
		mi.name = "Crystal"
		mi.mesh = WorldMeshBuilderS5.mesh("crystal")
		mi.scale = Vector3.ONE * 0.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(mi)
		it.position = spot
		add_child(it)
		shard_nodes.append(it)
		shards_spawned += 1
		placed += 1
	return placed


func valid_shard_spot(c: Vector3, foot_y: float, spec: Dictionary) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(0.0, 1.5, 0.0), c + Vector3(0.0, -2.0, 0.0), 1, [host.player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.75 or absf(float((hit.position as Vector3).y) - foot_y) > 0.5:
		return Vector3.INF
	var at: Vector3 = hit.position
	if not spec.is_empty() and CaveGenerator.room_at(spec, at).is_empty():
		return Vector3.INF
	for kk in ["entry_pos", "exit_pos"]:
		var e: Variant = spec.get(kk)
		if e is Vector3 and Vector2(at.x - (e as Vector3).x, at.z - (e as Vector3).z).length() < SHARD_CLEAR_M:
			return Vector3.INF
	for nd in get_tree().get_nodes_in_group("interactables"):
		var o := nd as Interactable
		if o != null and o.is_inside_tree() and absf(o.global_position.y - at.y) < 3.0 \
				and Vector2(o.global_position.x - at.x, o.global_position.z - at.z).length() < SHARD_CLEAR_M:
			return Vector3.INF
	var sq := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.3
	sq.shape = sh
	sq.transform = Transform3D(Basis(), at + Vector3(0.0, 0.4, 0.0))
	sq.collision_mask = 1
	if not space.intersect_shape(sq, 1).is_empty():
		return Vector3.INF
	return at


func _clear_shards() -> void:
	for it in shard_nodes:
		if is_instance_valid(it):
			it.queue_free()
	shard_nodes.clear()


func _floor_y(at: Vector3, near_y: float) -> Variant:
	if not is_inside_tree():
		return null
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.2, 0.0), at + Vector3(0.0, -1.6, 0.0), 1, [host.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7 or absf(float((hit.position as Vector3).y) - near_y) > 0.8:
		return null
	return float((hit.position as Vector3).y)


func debug() -> Dictionary:
	return {"baits": s8().baits.size(), "bait_nodes": bait_nodes.size(), "breached": s8().breached.size(), "shatters": shatters,
		"harvests": s8().harvests, "lures": s8().lures, "rumbles": rumbles, "shards": shard_nodes.size(),
		"shards_spawned": shards_spawned, "monoliths_resident": intact_monoliths().size()}
