class_name DefenseController
extends Node3D
## Phase 4O base defense, scene side (rules: scripts/game/defense_state.gd, state.defense).
## Draws the 10 defense buildings (outpost modules placed in Build Mode, category "defense"),
## runs turrets (power + ammo + line of sight on the world layer + faction filter) and spike
## traps, spawns the raid's raiders (Enemy4O; they march on the base anchor and hit the
## nearest defense when the explorer is not close) and the Ashen patrol squads, and fills the
## Defense tab of the civ window. E on a building: turrets/depot load ammo (or cycle the
## target filter when full), anything damaged takes a Repair Kit. X dismantles (outpost rule).

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const PATROL_RANGE := 30.0
const PATROL_DESPAWN := 44.0
const ROLE_COLORS := {
	"block": Color(0.42, 0.34, 0.26), "gate": Color(0.48, 0.38, 0.26), "turret": Color(0.36, 0.42, 0.5),
	"trap": Color(0.5, 0.46, 0.4), "shield": Color(0.3, 0.6, 0.9), "sensor": Color(0.5, 0.7, 0.62),
	"repair": Color(0.4, 0.66, 0.4), "ammo": Color(0.56, 0.48, 0.3), "rally": Color(0.9, 0.62, 0.3),
}

var host                               # ForestLanding
var root: Node3D
var nodes: Dictionary = {}             # sid -> {root, label, head, mid}
var raiders: Dictionary = {}           # raider index -> Enemy4O
var patrol_nodes: Dictionary = {}      # "pid|i" -> Enemy4O
var _cool: Dictionary = {}             # sid -> seconds until the next shot / trap pulse
var _tracers: Array = []               # [{node, ttl}]
var shots_fired := 0


func setup(p_host) -> void:
	host = p_host
	root = Node3D.new()
	root.name = "Defense"
	host.get_node("Level").add_child(root)
	if host.civ_ui != null:
		host.civ_ui.providers["defense"] = Callable(self, "_fill_tab")


func dfs() -> DefenseState:
	return host.state.defense


func on_surface() -> bool:
	var st = host.state
	return st.planet_id == Phase2BState.HOME and not st.cave.in_cave and not st.ug.is_underground() and not st.in_dungeon()


func _mat(c: Color, emissive := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m


func _mesh(parent: Node3D, nm: String, mesh: Mesh, pos: Vector3, col: Color, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = _mat(col, emissive)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _boxm(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return c


# --- Building visuals ------------------------------------------------------------------------

func _build_node(sid: String) -> Dictionary:
	var s: Dictionary = dfs().structure(sid)
	var mid := String(s.module_id)
	var d := dfs().ddef(mid)
	var role := String(d.get("role", "block"))
	var col: Color = ROLE_COLORS.get(role, Color(0.5, 0.5, 0.5))
	var n := Node3D.new()
	n.name = "Defense_" + sid
	root.add_child(n)
	n.global_position = s.position
	n.rotation_degrees.y = -float(s.rotation_deg)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("world")
	n.add_child(body)
	var fp: Array = host.state.outpost.module_def(mid).get("footprint", [1.0, 1.0])
	var h := 1.4 if role in ["block", "gate"] else 1.0
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = Vector3(float(fp[0]), h, float(fp[1])) if role != "trap" else Vector3(0.2, 0.2, 0.2)
	cs.shape = sh
	cs.position = Vector3(0, h * 0.5, 0)
	cs.disabled = role == "trap"
	body.add_child(cs)
	var head: Node3D = null
	match role:
		"block":
			_mesh(n, "Wall", _boxm(Vector3(float(fp[0]), h, float(fp[1]))), Vector3(0, h * 0.5, 0), col)
			for k in 3:
				_mesh(n, "Stake%d" % k, _boxm(Vector3(0.12, 0.5, 0.12)), Vector3(-0.7 + 0.7 * k, h + 0.2, 0), col.darkened(0.3))
		"gate":
			_mesh(n, "PostW", _boxm(Vector3(0.3, 1.8, 0.5)), Vector3(-0.85, 0.9, 0), col.darkened(0.2))
			_mesh(n, "PostE", _boxm(Vector3(0.3, 1.8, 0.5)), Vector3(0.85, 0.9, 0), col.darkened(0.2))
			_mesh(n, "Bars", _boxm(Vector3(1.4, 1.1, 0.12)), Vector3(0, 0.7, 0), col)
		"turret", "rally", "sensor", "shield", "repair", "ammo":
			_mesh(n, "Base", _cyl(0.45, 0.5), Vector3(0, 0.25, 0), col.darkened(0.35))
			head = Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 0.75, 0)
			n.add_child(head)
			match role:
				"turret":
					var big := mid == "defense_heavy_turret"
					_mesh(head, "Dome", SphereMesh.new(), Vector3.ZERO, col)
					_mesh(head, "Barrel", _boxm(Vector3(0.12, 0.12, 0.9 if big else 0.7)), Vector3(0, 0.05, -0.45), col.darkened(0.4))
					if big:
						head.scale = Vector3(1.3, 1.3, 1.3)
				"sensor":
					_mesh(head, "Mast", _boxm(Vector3(0.1, 1.4, 0.1)), Vector3(0, 0.5, 0), col.darkened(0.2))
					_mesh(head, "Dish", _cyl(0.32, 0.06), Vector3(0, 1.2, 0), col, 0.6)
				"shield":
					_mesh(head, "Core", SphereMesh.new(), Vector3(0, 0.2, 0), col, 1.2)
					var ring := _mesh(n, "Field", _cyl(float(dfs().ddef(mid).get("radius", 4.0)), 0.02), Vector3(0, 0.04, 0), Color(col.r, col.g, col.b, 0.18), 0.3)
					(ring.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				"repair":
					_mesh(head, "Arm", _boxm(Vector3(0.7, 0.18, 0.18)), Vector3(0, 0.2, 0), col)
					_mesh(head, "Cross", _boxm(Vector3(0.18, 0.5, 0.06)), Vector3(0, 0.55, 0), Color(0.6, 1.0, 0.6), 1.0)
				"ammo":
					_mesh(head, "Crate", _boxm(Vector3(0.9, 0.6, 0.7)), Vector3(0, 0.0, 0), col)
				"rally":
					_mesh(head, "Pole", _boxm(Vector3(0.08, 1.6, 0.08)), Vector3(0, 0.6, 0), col.darkened(0.3))
					_mesh(head, "Flag", _boxm(Vector3(0.6, 0.4, 0.04)), Vector3(0.32, 1.2, 0), col, 0.8)
		"trap":
			for k in 4:
				_mesh(n, "Spike%d" % k, _boxm(Vector3(0.1, 0.35, 0.1)), Vector3(-0.3 + 0.2 * k, 0.17, 0.15 * float(k % 2)), col.lightened(0.2))
			_mesh(n, "Pad", _boxm(Vector3(1.0, 0.04, 1.0)), Vector3(0, 0.02, 0), col.darkened(0.3))
	var lab := Label3D.new()
	lab.name = "Status"
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 22
	lab.outline_size = 7
	lab.pixel_size = 0.005
	lab.position = Vector3(0, 2.1, 0)
	n.add_child(lab)
	var it := Interactable.new()
	it.name = "Use"
	it.kind = "outpost_" + mid
	it.target_id = sid
	it.prompt = String(d.get("name", mid))
	it.range_m = 1.9
	n.add_child(it)
	it.position = Vector3(0, 0, 0)
	return {"root": n, "label": lab, "head": head, "mid": mid, "role": role}


func sync_all() -> void:
	var live := {}
	var show: bool = host.state.planet_id == Phase2BState.HOME
	for sid in dfs().defense_sids():
		live[sid] = true
		if not nodes.has(sid):
			nodes[sid] = _build_node(sid)
		_apply_gate(String(sid))
		var rec: Dictionary = nodes[sid]
		(rec.root as Node3D).visible = show
		(rec.root as Node3D).process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
	for sid in nodes.keys():
		if not live.has(sid):
			(nodes[sid].root as Node).queue_free()
			nodes.erase(sid)
	_refresh_labels()


func _refresh_labels() -> void:
	for sid in nodes:
		var rec: Dictionary = nodes[sid]
		var hp_v := int(dfs().hp.get(sid, 0))
		var txt := "%d/%d" % [hp_v, dfs().max_hp(sid)]
		var col := Color(0.7, 1.0, 0.8)
		if dfs().is_broken(sid):
			txt = "BROKEN"
			col = Color(1.0, 0.4, 0.4)
		elif String(rec.role) == "turret":
			var blk := dfs().turret_block(sid)
			txt += "  ammo %d" % dfs().ammo_of(sid) + ("" if blk == "" else "  [%s]" % blk.to_upper())
			if blk != "":
				col = Color(1.0, 0.8, 0.45)
		elif String(rec.role) == "ammo":
			txt += "  packs %d" % dfs().ammo_of(sid)
		elif int(dfs().ddef(String(rec.mid)).get("power_w", 0)) > 0 and not dfs().is_powered(sid):
			txt += "  [NO POWER]"
			col = Color(1.0, 0.8, 0.45)
		(rec.label as Label3D).text = txt
		(rec.label as Label3D).modulate = col


# --- Tick ------------------------------------------------------------------------------------

func apply_world() -> void:
	_clear_raiders()
	_clear_patrols()
	sync_all()


func tick(delta: float) -> void:
	if host.state.planet_id != Phase2BState.HOME:
		_clear_raiders()
		_clear_patrols()
		return
	if nodes.size() != dfs().defense_sids().size():
		sync_all()
	_events()
	_sync_raiders()
	_tick_patrols()
	_tick_turrets(delta)
	_tick_tracers(delta)
	var paused: bool = host.player.ui_modal_open
	for e in raiders.values():
		if is_instance_valid(e):
			(e as Enemy4O).paused = paused
	for e in patrol_nodes.values():
		if is_instance_valid(e):
			(e as Enemy4O).paused = paused
	_refresh_labels()


func _events() -> void:
	for ev in dfs().take_events():
		match String(ev.kind):
			"warning":
				host.hud.show_toast("ASHEN RAID incoming in %d s! Man the defenses." % (int(ev.ms) / 1000), 4.0)
				SfxSynthScript.play_tone(self, &"raid_alarm")
				if host.state.exp4q != null:
					host.state.exp4q.trigger_tip("first_raid")
				SfxSynthScript.play_tone(self, &"ore_hit")
			"phase":
				match String(ev.phase):
					"APPROACH":
						host.hud.show_toast("Raiders sighted · they are closing on the outpost", 3.0)
					"ASSAULT":
						host.hud.show_toast("The raiders are attacking!", 2.5)
					"RECOVERY":
						host.hud.show_toast("Raid over · repair your defenses", 2.5)
			"raid_won":
				host.hud.show_toast("Raid #%d repelled!" % int(ev.number), 3.5)
				SfxSynthScript.play_tone(self, &"deposit")
				host._autosave("raid_won")
			"raid_lost":
				host.hud.show_toast("Raid #%d: the raiders broke through and fled with salvage" % int(ev.number), 3.5)
				host._autosave("raid_lost")
			"broken":
				var mid := String(dfs().structure(String(ev.sid)).get("module_id", ""))
				host.hud.show_toast("%s broken!" % String(dfs().ddef(mid).get("name", mid)), 2.0)
			"patrol_back":
				pass


# --- Raiders -----------------------------------------------------------------------------------

func _clear_raiders() -> void:
	for e in raiders.values():
		if is_instance_valid(e):
			(e as Node).queue_free()
	raiders.clear()


func _sync_raiders() -> void:
	var ph := dfs().phase()
	if ph == "APPROACH" or ph == "ASSAULT":
		var rs: Array = dfs().raid.raiders
		for i in rs.size():
			if int(rs[i].hp) <= 0 or raiders.has(i):
				continue
			var kind := String(rs[i].kind)
			var e := Enemy4O.new()
			e.name = "Raider_%d_%d" % [int(dfs().raid.number), i]
			var sp := dfs().spawn_point(i)
			var a := dfs().anchor()
			e.setup_kind(kind, host.state.civ.cdb.enemy(kind), host, Vector3(a.x, 0.0, a.y))
			e.leash = 60.0
			e.aggro = 9.0
			e.structure_target = Callable(self, "_nearest_defense")
			e.structure_hit = Callable(self, "_hit_defense")
			root.add_child(e)
			e.global_position = Vector3(sp.x, 0.0, sp.y)
			e.hp = int(rs[i].hp)
			e.state = Enemy4O.S.CHASE
			e.hit_taken.connect(_on_raider_hit.bind(i))
			e.defeated.connect(_on_raider_defeated.bind(i, kind))
			raiders[i] = e
	elif ph == "RETREAT":
		for i in raiders:
			var e: Enemy4O = raiders[i]
			if is_instance_valid(e) and e.is_alive():
				var sp2 := dfs().spawn_point(int(i))
				e.structure_target = Callable()
				e.home = Vector3(sp2.x, 0.0, sp2.y) + (Vector3(sp2.x, 0.0, sp2.y) - e.global_position).normalized() * 6.0
				e.retreat_left = 9.0
				e.state = Enemy4O.S.RETREAT
	elif not raiders.is_empty():
		_clear_raiders()


## Nearest standing defense to `from` (raid target when the explorer is away).
func _nearest_defense(from: Vector3) -> Dictionary:
	var best := ""
	var bd := 1e9
	var bp := Vector3.ZERO
	for sid in dfs().defense_sids():
		if dfs().is_broken(sid):
			continue
		var p: Vector3 = dfs().structure(sid).position
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < bd:
			bd = d
			best = sid
			bp = p
	if best == "":
		return {}
	return {"sid": best, "pos": bp}


func _hit_defense(sid: String, dmg: int) -> void:
	dfs().damage_structure(sid, dmg)
	if nodes.has(sid):
		ActionJuiceScript.spawn_burst(self, (nodes[sid].root as Node3D).global_position + Vector3(0, 0.8, 0), Color(1.0, 0.5, 0.3), 8, 2.0, 0.1, 0.3)


func _on_raider_hit(_amount: int, remaining: int, i: int) -> void:
	dfs().set_raider_hp(i, remaining)


func _on_raider_defeated(_b: WildlifeBody, i: int, kind: String) -> void:
	dfs().set_raider_hp(i, 0)
	var aw := EnemyRules.award_kill(host.state, kind, dfs().rng)
	dfs().rng = int(aw.seed)
	host.combat_feedback(kind, aw)


# --- Patrols -------------------------------------------------------------------------------------

func _clear_patrols() -> void:
	for e in patrol_nodes.values():
		if is_instance_valid(e):
			(e as Node).queue_free()
	patrol_nodes.clear()


func _tick_patrols() -> void:
	if not on_surface() or not DefenseState.patrols_active(host.state):
		_clear_patrols()
		return
	var p: Vector3 = host.player.global_position
	for pid in DefenseState.PATROLS:
		var spec: Dictionary = DefenseState.PATROLS[pid]
		var c := Vector3(float(spec.pos[0]), 0.0, float(spec.pos[1]))
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		var kinds: Array = spec.kinds
		for i in kinds.size():
			var key := "%s|%d" % [pid, i]
			var alive := dfs().patrol_alive(pid, i)
			if patrol_nodes.has(key):
				var e: Enemy4O = patrol_nodes[key]
				if not is_instance_valid(e) or d > PATROL_DESPAWN or (not alive and not e.is_alive()):
					if is_instance_valid(e):
						e.queue_free()
					patrol_nodes.erase(key)
			elif alive and d < PATROL_RANGE:
				var kind := String(kinds[i])
				var e2 := Enemy4O.new()
				e2.name = "Patrol_%s_%d" % [pid, i]
				var home := c + Vector3(float(i) * 1.6 - 0.8, 0.0, float(i % 2) * 1.2)
				e2.setup_kind(kind, host.state.civ.cdb.enemy(kind), host, home)
				e2.leash = 12.0
				root.add_child(e2)
				e2.global_position = home
				e2.defeated.connect(_on_patrol_defeated.bind(pid, i, kind))
				patrol_nodes[key] = e2


func _on_patrol_defeated(_b: WildlifeBody, pid: String, i: int, kind: String) -> void:
	dfs().defeat_patrol_member(pid, i)
	var aw := EnemyRules.award_kill(host.state, kind, dfs().rng)
	dfs().rng = int(aw.seed)
	host.combat_feedback(kind, aw)


# --- Turrets & traps ---------------------------------------------------------------------------

func _hostiles() -> Array:
	var out: Array = []
	for e in raiders.values():
		if is_instance_valid(e) and (e as Enemy4O).is_alive():
			out.append(e)
	for e in patrol_nodes.values():
		if is_instance_valid(e) and (e as Enemy4O).is_alive():
			out.append(e)
	return out


func _los(a: Vector3, b: Vector3, ignore: Array) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b, ShotResolver.LAYER_WORLD)
	q.exclude = ignore
	return space.intersect_ray(q).is_empty()


func _tick_turrets(delta: float) -> void:
	var hostiles := _hostiles()
	for sid in nodes:
		_cool[sid] = maxf(0.0, float(_cool.get(sid, 0.0)) - delta)
	if hostiles.is_empty():
		return
	for sid in nodes:
		var rec: Dictionary = nodes[sid]
		var role := String(rec.role)
		if role != "turret" and role != "trap":
			continue
		if float(_cool[sid]) > 0.0 or dfs().is_broken(sid):
			continue
		var d := dfs().ddef(String(rec.mid))
		var pos: Vector3 = (rec.root as Node3D).global_position
		if role == "trap":
			var hit := false
			for e in hostiles:
				if Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length() <= 0.9:
					(e as Enemy4O).apply_shot(int(d.get("damage", 2)))
					hit = true
			if hit:
				_cool[sid] = float(d.get("cooldown", 1.5))
			continue
		var rng := float(d.get("range", 9.0))
		var best: Enemy4O = null
		var bd := rng
		var eye := pos + Vector3(0, 0.8, 0)
		var body: StaticBody3D = (rec.root as Node3D).get_node("Body")
		for e in hostiles:
			var en := e as Enemy4O
			if not dfs().turret_targets(sid, en.faction):
				continue
			var dd := Vector2(en.global_position.x - pos.x, en.global_position.z - pos.z).length()
			if dd <= bd and _los(eye, en.aim_center(), [body.get_rid()]):
				bd = dd
				best = en
		if best == null:
			continue
		if not dfs().fire(sid):
			_cool[sid] = 0.5
			continue
		shots_fired += 1
		_cool[sid] = float(d.get("cooldown", 1.0))
		if rec.head != null:
			(rec.head as Node3D).look_at(Vector3(best.global_position.x, (rec.head as Node3D).global_position.y, best.global_position.z), Vector3.UP)
		_tracer(eye, best.aim_center())
		best.apply_shot(int(d.get("damage", 2)))
		SfxSynthScript.play_tone(self, &"ore_hit")


func _tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _boxm(Vector3(0.06, 0.06, a.distance_to(b)))
	mi.material_override = _mat(Color(1.0, 0.85, 0.4), 2.5)
	root.add_child(mi)
	mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
	_tracers.append({"node": mi, "ttl": 0.08})


func _tick_tracers(delta: float) -> void:
	for tr in _tracers.duplicate():
		tr.ttl = float(tr.ttl) - delta
		if float(tr.ttl) <= 0.0:
			if is_instance_valid(tr.node):
				(tr.node as Node).queue_free()
			_tracers.erase(tr)


# --- Interaction ---------------------------------------------------------------------------------

## Open gate: bars hidden and its collider off; closed: solid.
func _apply_gate(sid: String) -> void:
	if not nodes.has(sid) or String(nodes[sid].role) != "gate":
		return
	var n: Node3D = nodes[sid].root
	var open := dfs().gate_open(sid)
	var bars := n.get_node_or_null("Bars") as Node3D
	if bars == null or bars.visible == (not open):
		return
	bars.visible = not open
	var cs := n.get_node_or_null("Body/Shape") as CollisionShape3D
	if cs:
		cs.set_deferred("disabled", open)


func handles(it: Interactable) -> bool:
	return it != null and it.kind.begins_with("outpost_defense_")


func prompt_for(it: Interactable) -> String:
	if not handles(it):
		return ""
	var sid := it.target_id
	var mid := it.kind.trim_prefix("outpost_")
	var d := dfs().ddef(mid)
	var nm := String(d.get("name", mid))
	var role := String(d.get("role", ""))
	var hp_v := int(dfs().hp.get(sid, 0))
	var mh := dfs().max_hp(sid)
	if hp_v < mh and host.state.bag.count("repair_kit") > 0:
		return "[E] Repair %s with a Repair Kit (%d/%d HP) · [X] Dismantle" % [nm, hp_v, mh]
	if role == "turret":
		if dfs().ammo_of(sid) + int(d.get("ammo_per_pack", 10)) <= dfs().max_ammo(sid) and host.state.bag.count("turret_ammo") > 0:
			return "[E] Load ammo into %s (%d/%d) · [X] Dismantle" % [nm, dfs().ammo_of(sid), dfs().max_ammo(sid)]
		return "[E] %s target: %s (tap to change) · [X] Dismantle" % [nm, "Raiders & machines" if String(dfs().filters.get(sid, "hostile")) == "hostile" else "Everything"]
	if role == "gate":
		return "[E] %s %s · [X] Dismantle" % ["Close" if dfs().gate_open(sid) else "Open", nm]
	if role == "ammo":
		return "[E] Stock %s with ammo packs (%d) · [X] Dismantle" % [nm, dfs().ammo_of(sid)]
	return "%s · %d/%d HP · [X] Dismantle" % [nm, hp_v, mh]


func interact(it: Interactable) -> bool:
	if not handles(it):
		return false
	var sid := it.target_id
	var mid := it.kind.trim_prefix("outpost_")
	var d := dfs().ddef(mid)
	var role := String(d.get("role", ""))
	var bag: Inventory = host.state.bag
	if int(dfs().hp.get(sid, 0)) < dfs().max_hp(sid) and bag.count("repair_kit") > 0:
		var r := dfs().repair_with_kit(sid, bag)
		host.hud.show_toast("Repaired · %d HP" % int(r.get("hp", 0)) if bool(r.ok) else String(r.reason), 1.8)
	elif role == "gate":
		dfs().toggle_gate(sid)
		_apply_gate(sid)
		host.hud.show_toast("%s %s" % [String(d.get("name", mid)), "open" if dfs().gate_open(sid) else "closed"], 1.4)
	elif role == "turret" or role == "ammo":
		var ld := dfs().load_ammo(sid, bag)
		if bool(ld.ok):
			host.hud.show_toast("Loaded %d ammo pack(s)" % int(ld.packs), 1.6)
		elif role == "turret":
			var f := dfs().cycle_filter(sid)
			host.hud.show_toast("Turret targets: %s" % ("Raiders & machines" if f == "hostile" else "Everything"), 1.8)
		else:
			host.hud.show_toast(String(ld.reason), 1.8)
	else:
		host.hud.show_toast("%s · %d/%d HP" % [String(d.get("name", mid)), int(dfs().hp.get(sid, 0)), dfs().max_hp(sid)], 1.6)
	_refresh_labels()
	host._autosave("defense_use")
	return true


# --- Defense tab ---------------------------------------------------------------------------------

func _line(box: Control, text: String, col := Color(0.86, 0.9, 0.95), size := 14) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)


func _fill_tab(left: Control, right: Control) -> void:
	var r: Dictionary = dfs().raid
	var ph := String(r.phase)
	var col := Color(1.0, 0.55, 0.45) if dfs().raid_active() else Color(0.7, 1.0, 0.8)
	_line(left, "Raid status: %s%s" % [ph, ("  ·  %d s" % (int(r.ms) / 1000)) if int(r.ms) > 0 else ""], col, 16)
	if dfs().raid_active():
		_line(left, "Raiders left: %d" % dfs().raiders_alive(), col)
	elif ph == "IDLE" and dfs().cooldown_ms > 0:
		_line(left, "Next raid possible in %d s" % (dfs().cooldown_ms / 1000))
	_line(left, "Warning time: %d s (Sensor Mast +15 s)" % (dfs().warning_ms() / 1000))
	var won := 0
	for h in dfs().history:
		if String(h.result) == "won":
			won += 1
	_line(left, "Raids: %d repelled · %d lost" % [won, dfs().history.size() - won])
	_line(left, "Build defenses with Build Mode [B] → [9] category Defense. E loads ammo / repairs; X dismantles.", Color(0.7, 0.78, 0.9), 13)
	var sids := dfs().defense_sids()
	if sids.is_empty():
		_line(right, "No defense buildings yet.")
	for sid in sids:
		var mid := String(dfs().structure(sid).module_id)
		var d := dfs().ddef(mid)
		var bits: Array = ["%d/%d HP" % [int(dfs().hp.get(sid, 0)), dfs().max_hp(sid)]]
		if String(d.role) == "turret":
			bits.append("ammo %d/%d" % [dfs().ammo_of(sid), dfs().max_ammo(sid)])
			var blk := dfs().turret_block(sid)
			bits.append("ready" if blk == "" else blk)
		elif String(d.role) == "ammo":
			bits.append("%d packs" % dfs().ammo_of(sid))
		if int(d.get("power_w", 0)) > 0:
			bits.append("powered" if dfs().is_powered(sid) else "NO POWER")
		_line(right, "%s (%s): %s" % [String(d.name), sid, " · ".join(bits)], Color(1.0, 0.5, 0.45) if dfs().is_broken(sid) else Color(0.86, 0.9, 0.95))


func debug() -> Dictionary:
	var rd: Array = []
	var cam: Camera3D = host.get_viewport().get_camera_3d() if host else null
	for i in raiders:
		if is_instance_valid(raiders[i]) and (raiders[i] as Enemy4O).is_alive():
			var ed := (raiders[i] as Enemy4O).debug()
			ed["name"] = String((raiders[i] as Node).name)
			if cam:
				var sp := cam.unproject_position((raiders[i] as Node3D).global_position + Vector3.UP * 0.7)
				ed["screen"] = [roundi(sp.x), roundi(sp.y)]
			rd.append(ed)
	var pt: Array = []
	for k in patrol_nodes:
		if is_instance_valid(patrol_nodes[k]) and (patrol_nodes[k] as Enemy4O).is_alive():
			pt.append(k)
	return {"phase": dfs().phase(), "ms": int(dfs().raid.ms), "raiders": rd, "patrols": pt, "buildings": nodes.size(), "shots": shots_fired}
