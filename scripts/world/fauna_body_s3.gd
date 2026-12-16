class_name FaunaBodyS3
extends WildlifeBody
## Sprint 3 alien fauna (scene side). A WildlifeBody (Layer-3 hurtbox, so every weapon, lock-on and Venom / Arc / Blade rule of the
## existing wildlife applies) driven by a FaunaBrainS3. The brain decides; this body moves (wall ray + ground snap), draws
## (existing sprite + tint, telegraph ring, glow) and applies the results: HP damage + knockback to the explorer, spit bolts,
## drops on death (bag, overflow to the ship locker) and the kill record (HarvestState capture, so nothing respawns early or twice).
##
## Everything runs in the chunk's canonical frame (the body is a child of the chunk root); the explorer is converted into that frame
## by subtracting the chunk image offset, and the brain measures with WorldWrap.wrapped_delta, so aggro / chase / leash work across
## the planet seam. Frozen under every blocking modal (ModalFreeze).

const WALL_MASK := 1
const GROUND_PROBE_UP := 3.0
const GROUND_PROBE_DOWN := 8.0
const ALERT_PERIOD_S := 2.0

var host: Node = null
var fdef: Dictionary = {}
var fauna_id := ""
var spawn_id := ""
var pack_id := ""
var brain: FaunaBrainS3
var home_local := Vector3.ZERO
var base_tint := Color.WHITE
var night_now := false
var kills_credited := 0
var last_events: Array = []           # diagnostics / tests: events of the latest think()
var last_telegraph := {}              # diagnostics: the latest telegraph event
var hits_on_player := 0
var respawn_ms := 120000
var _spr: Sprite3D
var _glow: Sprite3D
var _glow_light: OmniLight3D
var _face_flip := false
var _alert_cd := 0.0
var _tele_ring_left := 0.0
var _ground_y_off := 0.0
var _last_dir := Vector3.FORWARD


## Builds the visual + brain. Call before add_child.
func setup(p_host: Node, spawn: Dictionary, p_def: Dictionary, sid: String) -> void:
	host = p_host
	fdef = p_def
	fauna_id = sid
	spawn_id = String(spawn.id)
	pack_id = String(spawn.get("pack", ""))
	name = spawn_id
	stable_loot_id = "loot_fs3_" + spawn_id
	home_local = spawn.pos
	position = home_local
	var hr := float(p_def.get("hit_radius", 0.6))
	var hh := float(p_def.get("hit_height", 1.1))
	var tint_arr: Array = (p_def.sprite as Dictionary).get("tint", [1, 1, 1, 1])
	base_tint = Color(float(tint_arr[0]), float(tint_arr[1]), float(tint_arr[2]), float(tint_arr[3]))
	var hit_arr: Array = [1.0, 0.45, 0.35, 0.9]
	configure(sid, String(p_def.get("name", sid)), int(p_def.get("hp", 3)), hr, hh, hh * 0.5, Color(hit_arr[0], hit_arr[1], hit_arr[2], hit_arr[3]))
	combat_hostile = String(p_def.get("temperament", "hostile")) == "hostile"
	brain = FaunaBrainS3.new(p_def, home_local, float(spawn_id.hash() % 97) * 0.13)
	_build_visual()
	if pack_id != "":
		add_to_group("fauna_pack_" + pack_id)
	add_to_group("fauna_s3")


func _build_visual() -> void:
	var sp: Dictionary = fdef.sprite
	var tex: Texture2D = load(String(sp.path)) if ResourceLoader.exists(String(sp.path)) else null
	_face_flip = bool(sp.get("face_flip", false))
	_ground_y_off = float(sp.get("ground_offset_m", 0.6))
	_spr = Sprite3D.new()
	_spr.name = "Sprite"
	_spr.texture = tex
	_spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_spr.pixel_size = float(sp.get("pixel_size", 0.01))
	_spr.position = Vector3(0.0, _ground_y_off, 0.0)
	_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_spr.modulate = base_tint
	add_child(_spr)
	var g = sp.get("glow")
	if g is Array and tex != null:
		var gc := Color(float(g[0]), float(g[1]), float(g[2]), float(g[3]))
		_glow = Sprite3D.new()
		_glow.name = "Glow"
		_glow.texture = tex
		_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_glow.pixel_size = _spr.pixel_size
		_glow.position = Vector3(0.0, _ground_y_off, 0.02)
		_glow.shaded = false
		_glow.modulate = gc
		add_child(_glow)
		_glow_light = OmniLight3D.new()
		_glow_light.name = "CoreLight"
		_glow_light.light_color = Color(gc.r, gc.g, gc.b, 1.0)
		_glow_light.light_energy = 0.7
		_glow_light.omni_range = 3.2
		_glow_light.position = Vector3(0.0, _ground_y_off, 0.0)
		add_child(_glow_light)


## WildlifeBody tints the "sprite children" white after a hit flash; keep the species tint instead.
func _set_sprite_tint(col: Color) -> void:
	if _spr != null:
		_spr.modulate = Color(base_tint.r * col.r, base_tint.g * col.g, base_tint.b * col.b, base_tint.a * col.a)


func _wrapped_target() -> Dictionary:
	var player = host.get("player") if host != null else null
	if player == null:
		return {"ok": false, "pos": Vector3.ZERO}
	var off := Vector3.ZERO
	if get_parent() is Node3D:
		off = (get_parent() as Node3D).position
	var ok: bool = not bool(player.get("is_down")) and not bool(player.get("in_vehicle")) and not bool(player.get("remote_control"))
	# Sprint 4: an explorer aboard the ship (interior / deck) is safe: hostile fauna do not aggro, chase or shoot through the hull.
	var gs: Variant = host.get("state") if host != null else null
	if gs != null and String(gs.get("location")) == "ship":
		ok = false
	return {"ok": ok, "pos": (player as Node3D).global_position - off}


func _physics_process(delta: float) -> void:
	if hp <= 0 or not is_visible_in_tree() or brain == null:
		return
	if ModalFreeze.frozen_host(host):
		return
	night_now = FaunaS3.is_night(host.state) if host != null and host.get("state") != null else false
	var tgt := _wrapped_target()
	var res := brain.think(delta, position, tgt.pos, bool(tgt.ok), night_now)
	last_events = res.events
	_apply_move(res.move)
	for ev: Dictionary in res.events:
		_handle_event(ev, tgt.pos)
	_tick_pack_alert(delta)
	_animate(delta, res.move)


func _apply_move(mv: Vector3) -> void:
	var step := Vector2(mv.x, mv.z).length()
	if step < 0.0001:
		return
	var dir := Vector3(mv.x, 0.0, mv.z) / step
	_last_dir = dir
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var from := global_position + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (step + hit_radius), WALL_MASK)
		if not space.intersect_ray(q).is_empty():
			return
	position += Vector3(mv.x, 0.0, mv.z)
	_snap_ground()


func _snap_ground() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * GROUND_PROBE_UP
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (GROUND_PROBE_UP + GROUND_PROBE_DOWN), WALL_MASK)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.5:
		return
	var gy: float = (hit.position as Vector3).y
	position.y += gy - global_position.y


func _handle_event(ev: Dictionary, _target_local: Vector3) -> void:
	match String(ev.kind):
		"telegraph":
			last_telegraph = ev
			_tele_ring_left = float(ev.duration)
			_show_telegraph(ev)
		"hit":
			_deal_hit(int(ev.damage), ev.dir, float(ev.knockback))
		"spit":
			_spawn_bolt(ev)
		_:
			pass


func _show_telegraph(ev: Dictionary) -> void:
	if not is_inside_tree():
		return
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	var kind := String(ev.attack)
	var col := Color(1.0, 0.25, 0.18, 0.75)
	var radius := maxf(0.9, float(ev.range) * 0.5)
	var at := global_position
	match kind:
		"charge":
			radius = 1.1
			at = global_position + (ev.dir as Vector3) * minf(float(ev.range), 5.0) * 0.6
		"spit":
			col = Color(0.55, 1.0, 0.3, 0.75)
			radius = 0.8
			at = global_position + (ev.dir as Vector3) * 2.0
		"lunge":
			radius = 1.2
			at = global_position + (ev.dir as Vector3) * 1.6
		_:
			radius = maxf(0.9, float(ev.range) * 0.7)
	ActionJuice.spawn_telegraph_ring(parent, Vector3(at.x, global_position.y + 0.05, at.z), radius, col, float(ev.duration))
	SfxSynth.play_tone(self, &"creature_call")
	_spawn_popup("!", Color(1.0, 0.45, 0.35))


func _deal_hit(dmg: int, dir: Vector3, kb: float) -> void:
	var player = host.get("player") if host != null else null
	if player == null or bool(player.get("is_down")):
		return
	hits_on_player += 1
	player.take_hit(dmg, global_position, false)
	if kb > 0.0:
		player.apply_current(Vector3(dir.x, 0.0, dir.z) * kb, 0.18)
	if is_inside_tree():
		var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		ActionJuice.spawn_floating_text(parent, (player as Node3D).global_position + Vector3.UP * 1.4, "-%d HP" % dmg, Color(1.0, 0.42, 0.38), 30, 0.8)
		ActionJuice.spawn_burst(parent, (player as Node3D).global_position + Vector3.UP * 0.8, Color(1.0, 0.4, 0.3, 0.9), 8, 2.4, 0.1, 0.3)
		SfxSynth.play_tone(self, &"ore_hit")


func _spawn_bolt(ev: Dictionary) -> void:
	var bolt := FaunaBoltS3.new()
	bolt.name = "SpitBolt"
	bolt.position = position + Vector3(0.0, 0.6, 0.0) + (ev.dir as Vector3) * 0.5
	get_parent().add_child(bolt)
	bolt.setup(host, ev.dir, float(ev.speed), float(ev.life), float(ev.radius), int(ev.damage), float(ev.knockback))


## Pack mates wake up (from farther away) the moment one of them has noticed the explorer, or was hit.
func _tick_pack_alert(delta: float) -> void:
	_alert_cd = maxf(0.0, _alert_cd - delta)
	if pack_id == "" or _alert_cd > 0.0 or not is_inside_tree():
		return
	if brain.state == FaunaBrainS3.S.IDLE or brain.state == FaunaBrainS3.S.RETREAT:
		return
	_alert_cd = ALERT_PERIOD_S
	for m in get_tree().get_nodes_in_group("fauna_pack_" + pack_id):
		if m != self and m is FaunaBodyS3 and (m as FaunaBodyS3).hp > 0:
			(m as FaunaBodyS3).brain.alert()


func _animate(delta: float, mv: Vector3) -> void:
	if _spr == null:
		return
	if absf(mv.x) > 0.0005:
		_spr.flip_h = (mv.x < 0.0) != _face_flip
		if _glow != null:
			_glow.flip_h = _spr.flip_h
	var squash := 1.0
	if brain.state == FaunaBrainS3.S.TELEGRAPH:
		_tele_ring_left = maxf(0.0, _tele_ring_left - delta)
		squash = 0.88 + 0.04 * sin(brain._t * 40.0)
		if _flash_left <= 0.0:
			_set_sprite_tint(Color(1.0, 0.62, 0.62, 1.0))
	elif _flash_left <= 0.0:
		_set_sprite_tint(Color.WHITE)
	_spr.scale = Vector3(1.0, squash, 1.0)
	_spr.position.y = _ground_y_off * squash
	if _glow != null:
		_glow.scale = _spr.scale
		_glow.position.y = _spr.position.y
		if _glow_light != null:
			_glow_light.light_energy = 0.7 + 0.25 * sin(brain._t * 3.0 + brain.phase)


## The explorer hit it (any weapon): HP, feedback, provoke (neutral animals fight back), then the kill.
func apply_shot(damage: int, _result: Dictionary = {}) -> void:
	if hp <= 0 or not is_visible_in_tree():
		return
	var dealt := maxi(1, damage)
	hp = maxi(0, hp - dealt)
	_flash_left = 0.14
	_set_sprite_tint(Color(1.0, 0.45, 0.45, 1.0))
	if brain != null:
		brain.provoke()
		combat_hostile = true
		if pack_id != "" and is_inside_tree():
			for m in get_tree().get_nodes_in_group("fauna_pack_" + pack_id):
				if m != self and m is FaunaBodyS3:
					(m as FaunaBodyS3).brain.alert(10.0)
	if is_inside_tree():
		var fx_parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		if fx_parent:
			ActionJuice.spawn_burst(fx_parent, aim_center(), hit_color, 7 if hp > 0 else 14, 2.2 if hp > 0 else 3.0, 0.10, 0.32)
		SfxSynth.play_tone(self, &"ore_hit" if hp > 0 else &"deposit")
	hit_taken.emit(dealt, hp)
	if hp > 0:
		_spawn_popup("-%d (%d/%d)" % [dealt, hp, max_hp], Color(1.0, 0.72, 0.45))
		return
	_die()


func _die() -> void:
	_spawn_popup("%s defeated" % display_name, Color(0.55, 1.0, 0.82))
	kills_credited += 1
	var gs = host.get("state") if host != null else null
	var drops := {}
	if gs != null:
		var fd := fdef.duplicate()
		fd["id"] = fauna_id
		var kseed := FaunaS3.kill_seed(spawn_id, int(gs.surv3.kills) if gs.get("surv3") != null else 0)
		drops = FaunaS3.award(gs, fd, kseed)
		gs.res4j.register_capture(stable_loot_id, fauna_id, global_position, respawn_ms)
		_report_drops(drops)
		if host.has_method("_autosave"):
			host._autosave("fauna_kill")
	var player = host.get("player") if host != null else null
	if player != null and player.get("click_orders") != null and player.click_orders.target == self:
		player.click_orders.clear_target()
	collision_layer = 0
	hide()
	defeated.emit(self)


func _report_drops(drops: Dictionary) -> void:
	if host == null or host.get("hud") == null:
		return
	var db = host.get("_db")
	var bits: PackedStringArray = []
	for it in drops.get("items", []):
		var iname := String(db.item(String(it[0])).get("name", String(it[0]))) if db != null else String(it[0])
		bits.append("+%d %s" % [int(it[1]), iname])
	for it in drops.get("to_locker", []):
		var iname2 := String(db.item(String(it[0])).get("name", String(it[0]))) if db != null else String(it[0])
		bits.append("%d %s → ship locker" % [int(it[1]), iname2])
	if not bits.is_empty():
		host.hud.show_toast("%s: %s" % [display_name, ", ".join(bits)], 3.0)
