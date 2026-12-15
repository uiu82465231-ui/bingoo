extends Node3D
## Phase 4F Underwater Zone Controller (attached to ShallowGlowReef, AbyssalRootCaverns, CrystalAbyss).
## Spawns zone-specific aquatic alien creatures (Glowfin, Shellback, Lantern Stalker, Abyss Manta)
## and harvestable underwater resources (Aqua Crystal, Deepwater Fiber, Luminescent Pearl,
## Pressure Shell, Ancient Alloy) + Ancient Alien Signal monolith.
## All entities live as children of this chunk and are freed automatically on chunk unload.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")

enum StalkerState { PATROL, INVESTIGATE, WARN, CHASE, ATTACK, RETURN }

var glowfins: Array[Node3D] = []
var glowfin_vels: Array[Vector3] = []
var shellbacks: Array[Dictionary] = []      # {node, prop, home, dir, tucked}
var stalker: Dictionary = {}                # {node, prop, light, label, home, state, warn_t, cd, patrol_i}
var manta: Dictionary = {}                  # {node, prop, center, t}
var resource_nodes: Dictionary = {}         # node_id -> {it, prop, light}
var signal_node: Interactable
var _t := 0.0
var _bubble_t := 0.0


func _ready() -> void:
	match name:
		"ShallowGlowReef":
			_spawn_glowfins(Vector3(52.0, 0.75, -40.5), 4)
			_spawn_shellback(Vector3(49.0, 0.0, -44.5))
			_spawn_resource("uw_aqua_a", "uw_aqua_crystal", Vector3(47.2, 0.0, -38.5), Color(0.32, 0.96, 1.0))
			_spawn_resource("uw_aqua_b", "uw_aqua_crystal", Vector3(57.5, 0.0, -43.5), Color(0.32, 0.96, 1.0))
			_spawn_resource("uw_fiber_a", "uw_deepwater_fiber", Vector3(55.5, 0.0, -37.8), Color(0.40, 1.0, 0.84))
		"AbyssalRootCaverns":
			_spawn_shellback(Vector3(48.5, 0.0, -54.5))
			_spawn_stalker(Vector3(56.5, 0.0, -58.5))
			_spawn_resource("uw_pearl_a", "uw_luminescent_pearl", Vector3(47.5, 0.0, -58.5), Color(0.86, 0.96, 1.0))
			_spawn_resource("uw_pearl_b", "uw_luminescent_pearl", Vector3(58.0, 0.0, -53.2), Color(0.86, 0.96, 1.0))
			_spawn_resource("uw_shell_a", "uw_pressure_shell", Vector3(52.2, 0.0, -61.8), Color(0.62, 0.56, 1.0))
		"CrystalAbyss":
			_spawn_manta(Vector3(54.0, 1.3, -72.0))
			_spawn_resource("uw_alloy_a", "uw_ancient_alloy", Vector3(48.2, 0.0, -72.8), Color(1.0, 0.76, 0.34))
			_spawn_signal(Vector3(54.0, 0.0, -76.5))
	const Banks := preload("res://scripts/art/canopy_cave.gd")
	var bank_z := float({"ShallowGlowReef":-41,"AbyssalRootCaverns":-57,"CrystalAbyss":-73}.get(String(name),-41))
	for j in 4:
		for x in [46.5,50.0,57.8,61.0]:
			Banks.fringe(self,Vector3(x,.04,bank_z-5.5+j*3.7),5 if bank_z == -73 and j%2 else 0,j)
	if has_node("SurfaceVortex"):
		Banks.bubbles(self,$SurfaceVortex.position + Vector3.UP * .64)
	sync_resources_from_state()


func _uw() -> UnderwaterState:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc != null and sc.get("state") != null and sc.state.get("uw") != null:
		return sc.state.uw
	return null


## Phase 4U: the saved Planet Clock / weather (null outside the game scene).
func _planet() -> PlanetState:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc != null and sc.get("state") != null and sc.state.get("planet") != null:
		return sc.state.planet
	return null


## Glowfin school behaviour for the current weather (HabitatRules4U); "" = default schooling.
var glowfin_state := "schooling"


func _load_tex(key: String) -> Texture2D:
	var art := SpriteManifest.study_texture("wild_" + key.trim_suffix("_glow"))
	if art:
		return null if key.ends_with("_glow") else art
	var p := "res://assets/sprites/starlit_night/%s.png" % key
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _spawn_glowfins(center: Vector3, count: int) -> void:
	var tex := _load_tex("uw_glowfin")
	var gtex := _load_tex("uw_glowfin_glow")
	for i in count:
		var n := WildlifeBody.new()
		n.configure("glowfin", "Glowfin", 2, 0.56, 0.90, 0.05, Color(0.42, 0.96, 1.0, 0.9))
		n.name = "Glowfin%d" % i
		n.stable_loot_id = "loot_uw_%s_glowfin_%d" % [name, i]
		n.position = center + Vector3(cos(i * 1.6) * 1.4, 0.0, sin(i * 1.6) * 1.4)
		add_child(n)
		var fp := ForestProp.new()
		fp.name = "Prop"
		fp.custom_texture = tex
		fp.glow_texture = gtex
		fp.custom_pivot_px = Vector2(48.0, 36.0)
		fp.smooth_alpha = true
		fp.pixel_size = 0.0082
		fp.shaded = false
		fp.cast_shadow = false
		n.add_child(fp)
		glowfins.append(n)
		glowfin_vels.append(Vector3(cos(i), 0.0, sin(i)))


func _spawn_shellback(pos: Vector3) -> void:
	var n := WildlifeBody.new()
	n.configure("shellback", "Shellback", 4, 0.72, 1.10, 0.55, Color(0.65, 0.85, 1.0, 0.9))
	n.name = "Shellback%d" % shellbacks.size()
	n.stable_loot_id = "loot_uw_%s_shellback_%d" % [name, shellbacks.size()]
	n.position = pos
	add_child(n)
	var fp := ForestProp.new()
	fp.name = "Prop"
	fp.custom_texture = _load_tex("uw_shellback")
	fp.glow_texture = _load_tex("uw_shellback_glow")
	fp.custom_pivot_px = Vector2(64.0, 96.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.0092
	n.add_child(fp)
	n.add_child(ClickFeedbackScript.make_contact_shadow(0.65, 0.45))
	shellbacks.append({"node": n, "prop": fp, "home": pos, "dir": 1.0, "tucked": false})


func _spawn_stalker(pos: Vector3) -> void:
	var n := WildlifeBody.new()
	n.configure("lantern_stalker", "Lantern Stalker", 5, 0.86, 1.70, 0.85, Color(1.0, 0.45, 0.55, 0.92))
	n.combat_hostile = true   # 4W-05B: chases and bites the diver
	n.hit_taken.connect(func(_amt: int, rem: int) -> void:
		if rem > 0 and not stalker.is_empty() and int(stalker.state) in [StalkerState.PATROL, StalkerState.INVESTIGATE]:
			stalker.state = StalkerState.WARN
			stalker.warn_t = 0.0)
	n.name = "LanternStalker"
	n.stable_loot_id = "loot_uw_%s_stalker" % name
	n.position = pos
	add_child(n)
	var fp := ForestProp.new()
	fp.name = "Prop"
	fp.custom_texture = _load_tex("uw_lantern_stalker_calm")
	fp.glow_texture = _load_tex("uw_lantern_stalker_calm_glow")
	fp.custom_pivot_px = Vector2(80.0, 96.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.0105
	n.add_child(fp)
	n.add_child(ClickFeedbackScript.make_contact_shadow(0.80, 0.52))
	var l := OmniLight3D.new()
	l.name = "LureLight"
	l.position = Vector3(0.0, 0.85, 0.0)
	l.light_color = Color(1.0, 0.78, 0.32)
	l.light_energy = 1.25
	l.omni_range = 4.6
	n.add_child(l)
	var lbl := Label3D.new()
	lbl.name = "WarnLabel"
	lbl.text = "! LANTERN STALKER"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 36
	lbl.outline_size = 10
	lbl.pixel_size = 0.0055
	lbl.no_depth_test = true
	lbl.render_priority = 10
	lbl.position = Vector3(0.0, 1.85, 0.0)
	lbl.modulate = Color(1.0, 0.30, 0.45)
	lbl.visible = false
	n.add_child(lbl)
	stalker = {"node": n, "prop": fp, "light": l, "label": lbl, "home": pos,
		"state": StalkerState.PATROL, "warn_t": 0.0, "cd": 0.0, "patrol_i": 0}


func _spawn_manta(center: Vector3) -> void:
	var n := WildlifeBody.new()
	n.configure("abyss_manta", "Abyss Manta", 6, 1.05, 1.35, 0.15, Color(0.38, 0.90, 1.0, 0.92))
	n.name = "AbyssManta"
	n.stable_loot_id = "loot_uw_%s_manta" % name
	n.position = center
	add_child(n)
	var fp := ForestProp.new()
	fp.name = "Prop"
	fp.custom_texture = _load_tex("uw_abyss_manta")
	fp.glow_texture = _load_tex("uw_abyss_manta_glow")
	fp.custom_pivot_px = Vector2(96.0, 64.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.0135
	fp.shaded = false
	fp.cast_shadow = false
	n.add_child(fp)
	var l := OmniLight3D.new()
	l.name = "MantaLight"
	l.light_color = Color(0.36, 0.88, 1.0)
	l.light_energy = 1.1
	l.omni_range = 5.5
	n.add_child(l)
	manta = {"node": n, "prop": fp, "center": center, "t": 0.0}


func _spawn_resource(node_id: String, sprite_key: String, pos: Vector3, glow_col: Color) -> void:
	var it := Interactable.new()
	it.name = "Res_" + node_id
	it.kind = "uw_resource"
	it.target_id = node_id
	it.prompt = "Harvest underwater resource"
	it.range_m = 2.0
	it.needs_facing = true
	it.position = pos
	add_child(it)
	var fp := ForestProp.new()
	fp.name = "Prop"
	fp.custom_texture = _load_tex(sprite_key)
	fp.glow_texture = _load_tex(sprite_key + "_glow")
	fp.custom_pivot_px = Vector2(56.0, 94.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.0085
	it.add_child(fp)
	it.add_child(ClickFeedbackScript.make_contact_shadow(0.55, 0.38))
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.position = Vector3(0.0, 0.65, 0.0)
	l.light_color = glow_col
	l.light_energy = 1.1
	l.omni_range = 3.6
	it.add_child(l)
	resource_nodes[node_id] = {"it": it, "prop": fp, "light": l}


func _spawn_signal(pos: Vector3) -> void:
	signal_node = Interactable.new()
	signal_node.name = "AncientAlienSignal"
	signal_node.kind = "ancient_signal"
	signal_node.target_id = "ancient_signal"
	signal_node.prompt = "Inspect Ancient Alien Signal"
	signal_node.range_m = 2.4
	signal_node.needs_facing = true
	signal_node.position = pos
	add_child(signal_node)
	var fp := ForestProp.new()
	fp.name = "Prop"
	fp.custom_texture = _load_tex("uw_ancient_signal")
	fp.glow_texture = _load_tex("uw_ancient_signal_glow")
	fp.custom_pivot_px = Vector2(80.0, 176.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.0125
	signal_node.add_child(fp)
	signal_node.add_child(ClickFeedbackScript.make_contact_shadow(1.0, 0.7))
	var l := OmniLight3D.new()
	l.name = "SignalLight"
	l.position = Vector3(0.0, 1.5, 0.0)
	l.light_color = Color(0.38, 0.94, 1.0)
	l.light_energy = 1.8
	l.omni_range = 7.5
	signal_node.add_child(l)


func sync_resources_from_state() -> void:
	var uw := _uw()
	if uw == null:
		return
	var defs := uw.node_defs()
	for nid: String in resource_nodes:
		var ch := uw.node_charges(nid)
		var r: Dictionary = resource_nodes[nid]
		var it: Interactable = r.it
		var fp: ForestProp = r.prop
		var l: OmniLight3D = r.light
		it.enabled = ch > 0
		var item_id := String(defs.get(nid, {}).get("item_id", nid))
		var item_name := String(uw.db.item(item_id).get("name", item_id))
		it.prompt = "Harvest %s (%d left)" % [item_name, ch]
		if fp and fp.sprite:
			fp.sprite.modulate = Color.WHITE if ch > 0 else Color(0.35, 0.40, 0.50, 0.75)
		if l:
			l.light_energy = 1.1 if ch > 0 else 0.0


func active_creature_count() -> int:
	var n := 0
	for f in glowfins:
		if is_instance_valid(f) and f.visible:
			n += 1
	for sb in shellbacks:
		if is_instance_valid(sb.node) and (sb.node as Node3D).visible:
			n += 1
	if not stalker.is_empty() and is_instance_valid(stalker.node) and (stalker.node as Node3D).visible:
		n += 1
	if not manta.is_empty() and is_instance_valid(manta.node) and (manta.node as Node3D).visible:
		n += 1
	return n


func stalker_state_name() -> String:
	if stalker.is_empty():
		return "none"
	return ["patrol", "investigate", "warn", "chase", "attack", "return"][int(stalker.state)]


func _physics_process(delta: float) -> void:
	if ModalFreeze.frozen(self):   # 4Y Issue M: sea life holds still under any blocking modal
		return
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var ppos := player.global_position if player != null else Vector3(999, 0, 999)
	_tick_glowfins(delta, ppos)
	_tick_shellbacks(delta, ppos)
	_tick_stalker(delta, player, ppos)
	_tick_manta(delta, ppos)
	_bubble_t += delta
	if _bubble_t >= 0.55 and is_inside_tree():
		_bubble_t = 0.0
		var bx := 47.0 + fmod(_t * 3.1, 13.0)
		var bz := -36.0 if name == "ShallowGlowReef" else (-52.0 if name == "AbyssalRootCaverns" else -68.0)
		bz -= fmod(_t * 2.7, 11.0)
		ActionJuiceScript.spawn_burst(self, Vector3(bx, 0.35, bz), Color(0.55, 0.96, 1.0, 0.55), 2, 0.9, 0.06, 0.55, 4)
	sync_resources_from_state()


func _tick_glowfins(delta: float, ppos: Vector3) -> void:
	if glowfins.is_empty():
		return
	var school_center := Vector3(52.0 + sin(_t * 0.45) * 3.2, 0.75, -40.5 + cos(_t * 0.38) * 2.6)
	# Phase 4U habitats: rain drops the school deeper and slower, spore wind spreads it on the current,
	# night packs it into a tight glowing ball.
	var hb := HabitatRules4U.decide("glowfin", HabitatRules4U.context(_planet(), false, 99.0))
	glowfin_state = String(hb.get("state", "schooling"))
	var spread := 1.4
	var speed := 2.4
	if not hb.is_empty():
		spread = maxf(0.6, float(hb.radius))
		speed = 2.4 * float(hb.speed)
		if String(hb.goal) == "deep":
			school_center.y = 0.42
	for i in glowfins.size():
		var f := glowfins[i]
		if not is_instance_valid(f) or not f.visible:
			continue
		var target := school_center + Vector3(cos(_t * 1.4 + i * 1.6) * spread, 0.15 * sin(_t * 2.6 + i), sin(_t * 1.4 + i * 1.6) * spread)
		if f.global_position.distance_to(ppos) < 2.8:
			var away := (f.global_position - ppos)
			away.y = 0.0
			target = f.position + away.normalized() * 3.5
		target.x = clampf(target.x, 45.5, 62.5)
		target.z = clampf(target.z, -47.5, -34.5)
		var prev := f.position
		f.position = f.position.move_toward(target, delta * speed)
		var fp := f.get_node_or_null("Prop") as ForestProp
		if fp and absf(f.position.x - prev.x) > 0.002:
			fp.flip = f.position.x < prev.x


func _tick_shellbacks(delta: float, ppos: Vector3) -> void:
	var tex_out := _load_tex("uw_shellback")
	var tex_in := _load_tex("uw_shellback_tuck")
	for sb in shellbacks:
		var n: Node3D = sb.node
		if not is_instance_valid(n) or not n.visible:
			continue
		var fp: ForestProp = sb.prop
		var near := n.global_position.distance_to(ppos) < 2.6
		if near != sb.tucked:
			sb.tucked = near
			var want := tex_in if near else tex_out
			if want != null and fp.custom_texture != want:
				fp.custom_texture = want
		if not sb.tucked:
			n.position.x += sb.dir * delta * 0.65
			if absf(n.position.x - sb.home.x) > 2.2:
				sb.dir = -sb.dir
			fp.flip = sb.dir < 0.0


func _tick_stalker(delta: float, player: Node3D, ppos: Vector3) -> void:
	if stalker.is_empty() or not stalker.node.visible:
		return
	stalker.cd = maxf(0.0, float(stalker.cd) - delta)
	var n: Node3D = stalker.node
	var fp: ForestProp = stalker.prop
	var l: OmniLight3D = stalker.light
	var lbl: Label3D = stalker.label
	var home: Vector3 = stalker.home
	var p_ok: bool = player != null and not bool(player.get("is_down"))
	var dist := n.global_position.distance_to(ppos) if p_ok else 999.0
	var home_dist := n.position.distance_to(home)
	# 4W-01B: no second attacker during a Neravoss encounter (the explorer is ignored while it runs)
	if p_ok and GuardianBoss.encounter_near(get_tree(), ppos):
		dist = 999.0
	var alert: bool = stalker.state in [StalkerState.WARN, StalkerState.CHASE, StalkerState.ATTACK]
	var tex := _load_tex("uw_lantern_stalker_warn" if alert else "uw_lantern_stalker_calm")
	var gtex := _load_tex("uw_lantern_stalker_warn_glow" if alert else "uw_lantern_stalker_calm_glow")
	if SpriteManifest.study_id() == "B":
		var prev: Vector3 = n.get_meta("canopy_previous", n.position)
		var row := CanopyFacing.heading(n, ppos-n.global_position if alert else n.position-prev)
		n.set_meta("canopy_previous",n.position)
		var cell := CanopyFacing.frame("turn_lantern", int(alert), row, 2, Vector2i(160,136))
		if cell:
			tex = cell
			gtex = null
	if tex != null and fp.custom_texture != tex:
		fp.custom_texture = tex
		fp.glow_texture = gtex
	l.light_color = Color(1.0, 0.26, 0.44) if alert else Color(1.0, 0.78, 0.32)
	lbl.visible = alert

	match stalker.state:
		StalkerState.PATROL:
			var pts := [home, home + Vector3(-2.8, 0.0, 1.4), home + Vector3(-1.4, 0.0, -2.4)]
			var goal: Vector3 = pts[int(stalker.patrol_i)]
			n.position = n.position.move_toward(goal, delta * 1.1)
			if n.position.distance_to(goal) < 0.2:
				stalker.patrol_i = (int(stalker.patrol_i) + 1) % pts.size()
			if dist < 6.0:
				stalker.state = StalkerState.INVESTIGATE
		StalkerState.INVESTIGATE:
			if dist > 6.8:
				stalker.state = StalkerState.RETURN
			elif dist < 4.8:
				stalker.state = StalkerState.WARN
				stalker.warn_t = 0.0
			else:
				n.position = n.position.move_toward(Vector3(ppos.x, 0.0, ppos.z), delta * 1.4)
		StalkerState.WARN:
			stalker.warn_t = float(stalker.warn_t) + delta
			if dist > 5.8:
				stalker.state = StalkerState.RETURN
			elif float(stalker.warn_t) >= 0.85:
				stalker.state = StalkerState.CHASE
		StalkerState.CHASE:
			if not p_ok or home_dist > 6.5 or dist > 6.5:
				stalker.state = StalkerState.RETURN
			else:
				n.position = n.position.move_toward(Vector3(ppos.x, 0.0, ppos.z), delta * 3.4)
				if dist <= 1.25 and float(stalker.cd) <= 0.0:
					stalker.state = StalkerState.ATTACK
		StalkerState.ATTACK:
			if p_ok and player.has_method("take_hit"):
				player.take_hit(1, n.global_position)
			stalker.cd = 1.8
			stalker.state = StalkerState.RETURN
		StalkerState.RETURN:
			n.position = n.position.move_toward(home, delta * 2.2)
			if n.position.distance_to(home) < 0.25:
				stalker.state = StalkerState.PATROL


func _tick_manta(delta: float, ppos: Vector3) -> void:
	if manta.is_empty() or not is_instance_valid(manta.node) or not (manta.node as Node3D).visible:
		return
	manta.t = float(manta.t) + delta * 0.45
	var n: Node3D = manta.node
	var fp: ForestProp = manta.prop
	var c: Vector3 = manta.center
	var target := c + Vector3(sin(manta.t) * 4.8, sin(manta.t * 1.7) * 0.55, sin(manta.t * 2.0) * 2.6)
	if n.global_position.distance_to(ppos) < 3.0:
		var away := (n.global_position - ppos)
		away.y = 0.0
		target += away.normalized() * 2.2
	var prev := n.position
	n.position = n.position.move_toward(target, delta * 2.0)
	if absf(n.position.x - prev.x) > 0.002:
		fp.flip = n.position.x < prev.x
