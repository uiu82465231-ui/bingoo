class_name MegafaunaBodyS7
extends StaticBody3D
## Sprint 7 megafauna body (scene side). Assembles the articulated MegafaunaMeshS7 parts under `Visual`, animates them (leg stride,
## neck sway, wing flap, tendril trail), and drives MegafaunaBrainS7 in canonical coordinates: the node itself is drawn at the
## copy of its canonical position nearest to the explorer (WorldWrap.nearest_image), so it never needs a seam shift.
## Canopy Titan / Basalt Behemoth: an enemy-layer (bit 4) hit box, so weapons, lock-on and the aim ray reach them; no world-layer
## collider, so they never block or trap the explorer. Sky Leviathan: no collider at all, a soft ground shadow below.
## Group "megafauna_s7" only (never "enemy" / "wildlife"). Frozen under every blocking modal (ModalFreeze).

signal defeated(body: MegafaunaBodyS7)

var host: Node = null
var sid := ""
var territory_key := ""
var loot_id := ""
var brain: MegafaunaBrainS7
var canon_pos := Vector3.ZERO      # canonical ground position (y = 0)
var hp := 0
var max_hp := 0
var display_name := ""
var visual: Node3D
var parts: Dictionary = {}         # role -> Node3D pivot
var shadow: MeshInstance3D
var last_events: Array = []
var hits_on_player := 0
var footsteps := 0
var pods_shed := 0
var _anim_t := 0.0
var _flash_left := 0.0
var _sky_ms := 0
var _sky_phase := 0.0


func setup(p_host: Node, p_sid: String, terr: Dictionary) -> void:
	host = p_host
	sid = p_sid
	territory_key = "%d,%d" % [int(terr.get("cx", 0)), int(terr.get("cz", 0))]
	loot_id = String(terr.get("loot_id", ""))
	var d := MegafaunaS7.def(sid)
	display_name = String(d.get("name", sid))
	name = "Megafauna_%s" % sid
	canon_pos = terr.get("home", Vector3.ZERO)
	_sky_phase = float(absi(territory_key.hash()) % 628) / 100.0
	brain = MegafaunaBrainS7.new(sid, canon_pos, _sky_phase)
	hp = brain.hp
	max_hp = brain.max_hp
	collision_mask = 0
	collision_layer = ShotResolver.LAYER_ENEMY if MegafaunaS7.is_damageable(sid) else 0
	add_to_group(MegafaunaS7.GROUP)
	_build_visual()
	if MegafaunaS7.is_damageable(sid):
		var hb: Array = d.get("hit_box", [Vector3(0, 2, 0), Vector3(3, 3, 5)])
		var cs := CollisionShape3D.new()
		cs.name = "HitBox"
		var bx := BoxShape3D.new()
		bx.size = hb[1]
		cs.shape = bx
		cs.position = hb[0]
		add_child(cs)


func _build_visual() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	for e in MegafaunaMeshS7.layout(sid):
		var pivot := Node3D.new()
		pivot.name = String(e.role).capitalize().replace(" ", "")
		pivot.position = e.pivot
		visual.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = e.mesh
		mi.visibility_range_end = 140.0
		pivot.add_child(mi)
		parts[String(e.role)] = pivot
	if sid == "sky_leviathan":
		shadow = MeshInstance3D.new()
		shadow.name = "GroundShadow"
		var pm := PlaneMesh.new()
		pm.size = Vector2(12.0, 9.0)
		shadow.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.02, 0.02, 0.06, 0.32)
		m.render_priority = -1
		shadow.material_override = m
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)


func aim_center() -> Vector3:
	var hb: Array = MegafaunaS7.def(sid).get("hit_box", [Vector3(0, 2, 0)])
	return global_position + (hb[0] as Vector3)


func is_alive() -> bool:
	return hp > 0 or not MegafaunaS7.is_damageable(sid)


func _player():
	return host.get("player") if host != null else null


## The explorer may be engaged: on foot on the home surface, not aboard the ship, not downed, AI on.
func target_ok() -> bool:
	var p = _player()
	if p == null or bool(p.get("is_down")) or bool(p.get("in_vehicle")) or bool(p.get("remote_control")):
		return false
	var gs = host.get("state")
	if gs != null and String(gs.get("location")) == "ship":
		return false
	if host.get("enemy_ai_enabled") != null and not bool(host.get("enemy_ai_enabled")):
		return false
	return true


func _physics_process(delta: float) -> void:
	if host == null or brain == null or brain.is_dead() or not is_visible_in_tree():
		return
	if ModalFreeze.frozen_host(host):
		return
	step_ms(int(roundf(delta * 1000.0)))


## One gameplay step (tests call it directly). Moves, animates and applies the brain's events.
func step_ms(dt_ms: int) -> void:
	var p = _player()
	var pp: Vector3 = (p as Node3D).global_position if p != null else canon_pos
	var player_canon := WorldWrap.wrap_pos(pp)
	if sid == "sky_leviathan":
		_sky_ms += dt_ms
		var off := MegafaunaBrainS7.sky_offset(_sky_ms, _sky_phase)
		canon_pos = WorldWrap.wrap_pos(brain.home + Vector3(off.x, 0.0, off.z))
		_place(pp, off.y)
		rotation.y = MegafaunaBrainS7.sky_heading(_sky_ms, _sky_phase)
		if shadow != null:
			shadow.position = Vector3(0.0, -off.y + 0.04, 0.0)
		_animate(float(dt_ms) / 1000.0, true)
		return
	var res := brain.think(dt_ms, canon_pos, player_canon, target_ok())
	var mv: Vector3 = res.move
	canon_pos = WorldWrap.wrap_pos(canon_pos + mv)
	_place(pp, 0.0)
	if mv.length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(mv.x, mv.z), 0.08)
	last_events = res.events
	for ev: Dictionary in res.events:
		_handle_event(ev, pp)
	_animate(float(dt_ms) / 1000.0, mv.length() > 0.0005)


func _place(player_pos: Vector3, y: float) -> void:
	var img := WorldWrap.nearest_image(Vector3(player_pos.x, 0.0, player_pos.z), canon_pos)
	global_position = Vector3(img.x, y, img.z)


func _animate(dt: float, moving: bool) -> void:
	_anim_t += dt * (1.0 if moving else 0.35)
	var t := _anim_t
	if sid == "sky_leviathan":
		var flap := sin(t * 0.9) * 0.32
		if parts.has("wing_r"):
			(parts.wing_r as Node3D).rotation.z = flap
		if parts.has("wing_l"):
			(parts.wing_l as Node3D).rotation.z = -flap
		if parts.has("tail"):
			(parts.tail as Node3D).rotation = Vector3(sin(t * 0.7) * 0.12, sin(t * 0.5) * 0.25, 0.0)
		visual.rotation.z = sin(t * 0.45) * 0.06
		return
	var stride := 0.28 if sid == "canopy_titan" else 0.34
	var freq := 2.2 if sid == "canopy_titan" else 2.8
	for i in 4:
		var key := "leg_%d" % i
		if parts.has(key):
			var ph := 0.0 if (i == 0 or i == 3) else PI   # diagonal pairs
			(parts[key] as Node3D).rotation.x = sin(t * freq + ph) * stride if moving else lerpf((parts[key] as Node3D).rotation.x, 0.0, 0.1)
	if parts.has("neck"):
		(parts.neck as Node3D).rotation = Vector3(sin(t * 0.6) * 0.06, sin(t * 0.35) * 0.18, 0.0)
	if parts.has("tail"):
		(parts.tail as Node3D).rotation.y = sin(t * 0.8) * 0.25
	visual.position.y = absf(sin(t * freq)) * 0.08 if moving else 0.0
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - dt)
		visual.scale = Vector3.ONE * (1.0 + 0.03 * _flash_left)


func _fx_parent() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().current_scene if get_tree().current_scene else get_parent()


func _handle_event(ev: Dictionary, player_pos: Vector3) -> void:
	var fx := _fx_parent()
	match String(ev.kind):
		"footstep":
			footsteps += 1
			var reach := float(MegafaunaS7.def(sid).get("footstep_shake_m", 16.0))
			var d := Vector2(global_position.x - player_pos.x, global_position.z - player_pos.z).length()
			if d <= reach:
				var ctl = get_parent()
				if ctl != null and ctl.has_method("add_shake"):
					ctl.add_shake(0.06 * (1.0 - d / reach) + 0.02)
				SfxSynth.play_tone(self, &"ore_hit", -16.0)
		"shed_pod":
			pods_shed += 1
			var ctl2 = get_parent()
			if ctl2 != null and ctl2.has_method("spawn_pod"):
				ctl2.spawn_pod(self)
		"telegraph":
			if fx != null:
				var at: Vector3 = ev.get("at", canon_pos)
				var img := WorldWrap.nearest_image(Vector3(player_pos.x, 0.0, player_pos.z), at)
				ActionJuice.spawn_telegraph_ring(fx, Vector3(img.x, 0.05, img.z), float(ev.radius), Color(1.0, 0.45, 0.2, 0.75), float(int(ev.duration_ms)) / 1000.0)
			SfxSynth.play_tone(self, &"ore_hit", -6.0)
		"shockwave":
			if fx != null:
				ActionJuice.spawn_telegraph_ring(fx, global_position + Vector3(0.0, 0.06, 0.0), float(ev.radius), Color(1.0, 0.7, 0.3, 0.9), 0.35)
				ActionJuice.spawn_burst(fx, global_position + Vector3(0.0, 0.4, 0.0), Color(0.55, 0.45, 0.38, 0.9), 22, 5.0, 0.2, 0.6)
			var ctl3 = get_parent()
			if ctl3 != null and ctl3.has_method("add_shake"):
				ctl3.add_shake(0.18)
		"hit":
			var p = _player()
			if p != null and p.has_method("take_hit"):
				hits_on_player += 1
				p.take_hit(int(ev.damage), global_position)
				var kb: Vector3 = ev.knockback
				if p.has_method("apply_current"):
					p.apply_current(kb, 0.25)


## Weapon damage (player_controller delivers integer creature units here).
func apply_shot(dealt: int, _res: Dictionary = {}) -> void:
	if not MegafaunaS7.is_damageable(sid) or brain.is_dead() or dealt <= 0:
		return
	var r := brain.damage(dealt)
	hp = brain.hp
	_flash_left = 0.25
	var fx := _fx_parent()
	if fx != null:
		ActionJuice.spawn_burst(fx, aim_center(), Color(1.0, 0.75, 0.45, 0.9), 9, 2.6, 0.12, 0.35)
		ActionJuice.spawn_floating_text(fx, aim_center() + Vector3(0.0, 1.5, 0.0), "-%d (%d/%d)" % [dealt, hp, max_hp], Color(1.0, 0.72, 0.45))
	if bool(r.defeated):
		_die()


func _die() -> void:
	var gs = host.get("state") if host != null else null
	var drops := {}
	if gs != null:
		drops = MegafaunaS7.award(sid, gs.bag, gs.locker, MegafaunaS7.kill_roll(loot_id, int(brain.attacks)))
		for it in drops.get("items", []):
			gs.res4j.discover_resource(String(it[0]))
		gs.res4j.register_capture(loot_id, sid, canon_pos, MegafaunaS7.RESPAWN_MS)
		if host.get("hud") != null:
			var bits: PackedStringArray = []
			for it in drops.get("items", []):
				bits.append("+%d %s" % [int(it[1]), String(gs.db.item(String(it[0])).get("name", String(it[0])))])
			for it in drops.get("to_locker", []):
				bits.append("%d %s → ship locker" % [int(it[1]), String(gs.db.item(String(it[0])).get("name", String(it[0])))])
			host.hud.show_toast("%s defeated! %s" % [display_name, ", ".join(bits)], 3.5)
		if host.has_method("_autosave"):
			host._autosave("megafauna_kill")
	last_events = [{"kind": "defeated", "drops": drops}]
	var p = _player()
	if p != null and p.get("click_orders") != null and p.click_orders.target == self:
		p.click_orders.clear_target()
	collision_layer = 0
	hide()
	defeated.emit(self)
