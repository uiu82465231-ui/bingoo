class_name Enemy4O
extends WildlifeBody
## Phase 4O enemy actor (Ashen Scout / Marksman / Heavy, Ancient Defender, Security Drone,
## Crystal Warden). Stats come from civilization_4o.json "enemies" (EnemyRules).
## Hits come from 3D collision (ShotResolver hits the WildlifeBody collider); every attack is
## telegraphed on the floor first (ring for melee/slam, a line for ranged) and resolved against
## where the explorer stands when the telegraph ends, so it can be dodged. Timing is physics delta.
##   melee  — chase, wind up, strike anything within range + 0.4 m.
##   ranged — keep ~75% of range, lock a line, fire along it (hit within 0.55 m of the line).
##   slam   — lock the explorer's spot, smash a 1.7 m circle.
## Specials: Scout falls back once below 30% HP; Ancient Defender raises a guard (blocks) after
## every 3 hits; Crystal Warden takes half damage except while recovering from a slam;
## Security Drone hovers.

signal attacked(kind: String, target: String)

const KINDS := ["ashen_scout", "ashen_marksman", "ashen_heavy", "ancient_defender", "security_drone", "crystal_warden"]
const SPRITE_DIR := "res://assets/sprites/starlit_4o/"
enum S { IDLE, CHASE, TELEGRAPH, RECOVER, RETREAT }
const STATE_NAMES := ["IDLE", "CHASE", "TELEGRAPH", "RECOVER", "RETREAT"]
const BODY_COLORS := {
	"ashen_scout": Color(0.78, 0.36, 0.30), "ashen_marksman": Color(0.70, 0.30, 0.42),
	"ashen_heavy": Color(0.52, 0.26, 0.22), "ancient_defender": Color(0.42, 0.66, 0.62),
	"security_drone": Color(0.62, 0.70, 0.86), "crystal_warden": Color(0.58, 0.52, 0.96),
}

var kind := ""
var edef: Dictionary = {}
var faction := ""
var host                             # ForestLanding (player, state)
var state := S.IDLE
var home := Vector3.ZERO
var leash := 11.0
var aggro := 7.5
var bounds := Rect2()                # optional XZ clamp (dungeon room); size 0 = leash only
## Optional raid target: Callable() -> {"sid": String, "pos": Vector3} (nearest defense) and the
## hit callback Callable(sid, dmg). Unset outside raids.
var structure_target: Callable = Callable()
var structure_hit: Callable = Callable()
var paused := false                   # modal UI open: no AI step

var cd := 0.0
var tele_left := 0.0
var recover_left := 0.0
var retreat_left := 0.0
var guard_left := 0.0
var _hits_since_guard := 0
var _fled_once := false
var _locked := Vector3.ZERO
var _target_sid := ""
var _t := 0.0
var _phase := 0.0
var _stride := 0.0
var _visual: Node3D
var _tele: MeshInstance3D
var _tag: Label3D
var _hover := 0.0


func setup_kind(p_kind: String, p_edef: Dictionary, p_host, p_home: Vector3) -> void:
	kind = p_kind
	edef = p_edef
	host = p_host
	home = p_home
	faction = String(edef.get("faction")) if edef.get("faction") != null else ""
	_hover = 1.1 if kind == "security_drone" else 0.0
	var big := kind in ["ashen_heavy", "crystal_warden"]
	configure(kind, String(edef.get("name", kind)), int(edef.get("hp", 5)), 0.72 if big else 0.55,
		1.9 if big else 1.5, (0.95 if big else 0.75) + _hover, Color(1.0, 0.55, 0.45, 0.9))
	aggro = maxf(7.5, float(edef.get("range", 2.0)) + 2.5)
	_phase = float(absi(hash(name)) % 628) / 100.0
	stable_loot_id = "e4o_" + name


func _ready() -> void:
	super._ready()
	_build_visual()


func _tex(fname: String) -> Texture2D:
	var p := SPRITE_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var tex := _tex(kind + ".png")
	if tex != null:
		var spr := Sprite3D.new()
		spr.name = "Sprite"
		var patrol := SpriteManifest.study_texture("patrol_" + kind)
		if patrol and patrol.get_size()==Vector2(384,1536):
			spr.texture = patrol
			spr.hframes = 4
			spr.vframes = 16
			spr.frame_coords = Vector2i(0,4)
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		else:
			spr.texture = tex
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.pixel_size = 0.0125 if kind in ["ashen_heavy", "crystal_warden"] else 0.011
		spr.position = Vector3(0.0, hit_center_y, 0.0)
		_visual.add_child(spr)
		var gtex := _tex(kind + "_glow.png")
		if gtex != null and spr.vframes == 1:
			var gl := Sprite3D.new()
			gl.name = "Glow"
			gl.texture = gtex
			gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gl.pixel_size = spr.pixel_size
			gl.shaded = false
			gl.position = spr.position + Vector3(0.0, 0.0, 0.02)
			_visual.add_child(gl)
	else:
		var col: Color = BODY_COLORS.get(kind, Color(0.8, 0.4, 0.4))
		var body := MeshInstance3D.new()
		body.name = "Body"
		var cap := CapsuleMesh.new()
		cap.radius = hit_radius * 0.8
		cap.height = hit_height
		body.mesh = cap
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		body.material_override = m
		body.position = Vector3(0.0, hit_center_y, 0.0)
		_visual.add_child(body)
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		eye.mesh = sm
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(1.0, 0.8, 0.4) if faction == "ashen" else Color(0.5, 1.0, 0.95)
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		eye.material_override = em
		eye.position = Vector3(0.0, hit_center_y + hit_height * 0.3, -hit_radius * 0.7)
		_visual.add_child(eye)
	_tag = Label3D.new()
	_tag.name = "Tag"
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 26
	_tag.outline_size = 8
	_tag.pixel_size = 0.0048
	_tag.no_depth_test = true
	_tag.modulate = Color(1.0, 0.62, 0.52) if faction == "ashen" else Color(0.62, 0.96, 1.0)
	_tag.position = Vector3(0.0, hit_center_y + hit_height * 0.5 + 0.35, 0.0)
	add_child(_tag)
	_tele = MeshInstance3D.new()
	_tele.name = "Telegraph"
	_tele.top_level = true
	_tele.visible = false
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(1.0, 0.25, 0.2, 0.42)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.no_depth_test = true
	tm.render_priority = 6
	_tele.material_override = tm
	add_child(_tele)
	_update_tag()


func _update_tag() -> void:
	if _tag != null:
		_tag.text = "%s %d/%d%s" % [display_name, hp, max_hp, "  [GUARD]" if guard_left > 0.0 else ""]


func state_name() -> String:
	return STATE_NAMES[state]


func apply_shot(damage: int, result: Dictionary = {}) -> void:
	if not is_alive():
		return
	var dmg := maxi(1, damage)
	if kind == "ancient_defender":
		if guard_left > 0.0:
			_spawn_popup("Blocked", Color(0.6, 0.9, 1.0))
			return
		_hits_since_guard += 1
		if _hits_since_guard >= 3:
			_hits_since_guard = 0
			guard_left = 1.5
	if kind == "crystal_warden" and state != S.RECOVER:
		dmg = maxi(1, dmg / 2)
	# Being shot from outside aggro range still wakes it.
	if state == S.IDLE:
		state = S.CHASE
	super.apply_shot(dmg, result)
	if kind == "ashen_scout" and not _fled_once and hp > 0 and hp * 10 <= max_hp * 3:
		_fled_once = true
		_enter(S.RETREAT)
		retreat_left = 2.5
	_update_tag()
	if not is_alive():
		_tele.visible = false


func _enter(s: S) -> void:
	state = s
	if s != S.TELEGRAPH:
		_tele.visible = false


## The explorer's position as the copy nearest to this enemy: after a seam crossing (Sprint 2 toroidal overworld) the enemy is shifted with
## the lattice but `home` / structure goals are canonical, so every vector below is measured on the shortest toroidal path.
func _player_pos() -> Vector3:
	if host == null or host.player == null:
		return Vector3(1e6, 0, 1e6)
	return WorldWrap.nearest_image(global_position, host.player.global_position)


func _player_ok() -> bool:
	return host != null and host.player != null and not host.player.is_down and not bool(host.get("dying")) and not host.player.in_vehicle


func _flat(a: Vector3, b: Vector3) -> float:
	return WorldWrap.wrapped_distance_xz(a, b)


func _physics_process(delta: float) -> void:
	if not is_alive() or paused or ModalFreeze.frozen_host(host):
		return
	_t += delta
	cd = maxf(0.0, cd - delta)
	guard_left = maxf(0.0, guard_left - delta)
	var pos := global_position
	var pp := _player_pos()
	var pd := _flat(pos, pp)
	var rng := float(edef.get("range", 2.0))
	var spd := float(edef.get("speed", 2.0))
	# Target: the explorer, or (raids) the nearest defense when the explorer is far.
	var goal := pp
	_target_sid = ""
	if structure_target.is_valid() and (pd > 6.0 or not _player_ok()):
		var st: Dictionary = structure_target.call(pos)
		if not st.is_empty():
			goal = WorldWrap.nearest_image(pos, st.pos)
			_target_sid = String(st.sid)
	var gd := _flat(pos, goal)
	var player_tgt := _target_sid == ""
	match state:
		S.IDLE:
			if (player_tgt and _player_ok() and pd <= aggro and absf(pp.y - pos.y + _hover) < 3.0) or (not player_tgt):
				_enter(S.CHASE)
			else:
				var wander := home + Vector3(cos(_t * 0.4 + _phase) * 1.6, 0.0, sin(_t * 0.31 + _phase) * 1.2)
				pos = _step_to(pos, wander, spd * 0.4, delta, 0.1)
		S.CHASE:
			if player_tgt and (not _player_ok() or _flat(pos, home) > leash):
				_enter(S.RETREAT)
				retreat_left = 3.0
			else:
				var want := rng * (0.75 if String(edef.get("attack")) == "ranged" else 0.9)
				if String(edef.get("attack")) == "ranged" and gd < 3.0:
					var away := Vector3(pos.x - goal.x, 0.0, pos.z - goal.z).normalized()
					pos = _step_to(pos, pos + away * 2.0, spd * 0.8, delta, 0.05)
				elif gd > want:
					pos = _step_to(pos, goal, spd, delta, want)
				if gd <= rng + 0.2 and cd <= 0.0:
					_begin_telegraph(pos, goal, rng)
		S.TELEGRAPH:
			tele_left -= delta
			if tele_left <= 0.0:
				_resolve(pos, rng)
		S.RECOVER:
			recover_left -= delta
			if recover_left <= 0.0:
				_enter(S.CHASE)
		S.RETREAT:
			retreat_left -= delta
			pos = _step_to(pos, home, spd * 1.1, delta, 0.2)
			if retreat_left <= 0.0 or _flat(pos, home) < 0.4:
				_enter(S.IDLE if not structure_target.is_valid() else S.CHASE)
	if bounds.size != Vector2.ZERO:
		pos.x = clampf(pos.x, bounds.position.x + 0.6, bounds.end.x - 0.6)
		pos.z = clampf(pos.z, bounds.position.y + 0.6, bounds.end.y - 0.6)
	var step := pos - global_position
	global_position = pos
	if _visual != null:
		_visual.position.y = sin(_t * 3.0 + _phase) * 0.08 if kind == "security_drone" else 0.0
		var spr := _visual.get_node_or_null("Sprite") as Sprite3D
		if spr and spr.vframes == 16:
			var cam := get_viewport().get_camera_3d()
			var heading := spr.frame_coords.y % 8
			if cam:
				heading = PlayerVisual.heading(goal-pos if state==S.TELEGRAPH else step,cam.global_basis,heading)
			_stride = fposmod(_stride + step.length(), 1.0)
			spr.frame_coords = Vector2i(int(_stride*4.),heading + (8 if state==S.TELEGRAPH else 0))
		elif spr != null and absf(goal.x - pos.x) > 0.2:
			spr.flip_h = goal.x < pos.x
	_update_tag()


func _step_to(pos: Vector3, goal: Vector3, spd: float, delta: float, stop_at: float) -> Vector3:
	var wd := WorldWrap.wrapped_delta(pos, goal)
	var to := Vector3(wd.x, 0.0, wd.z)
	var d := to.length()
	if d <= stop_at or d < 0.001:
		return pos
	return pos + to / d * minf(d - stop_at, spd * delta)


func _begin_telegraph(pos: Vector3, goal: Vector3, rng: float) -> void:
	_enter(S.TELEGRAPH)
	tele_left = float(edef.get("telegraph_s", 0.6))
	var atk := String(edef.get("attack", "melee"))
	var floor_y := pos.y + 0.06
	if atk == "slam":
		var to := Vector3(goal.x - pos.x, 0.0, goal.z - pos.z)
		if to.length() > rng:
			to = to.normalized() * rng
		_locked = Vector3(pos.x + to.x, floor_y, pos.z + to.z)
		_tele.mesh = _disc(1.7)
		_tele.global_position = _locked
		_tele.rotation = Vector3.ZERO
	elif atk == "ranged":
		var dir := Vector3(goal.x - pos.x, 0.0, goal.z - pos.z).normalized()
		_locked = Vector3(pos.x + dir.x * rng, floor_y, pos.z + dir.z * rng)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.02, rng)
		_tele.mesh = bm
		_tele.global_position = Vector3((pos.x + _locked.x) * 0.5, floor_y, (pos.z + _locked.z) * 0.5)
		_tele.rotation = Vector3(0.0, atan2(dir.x, dir.z), 0.0)
	else:
		_locked = Vector3(pos.x, floor_y, pos.z)
		_tele.mesh = _disc(rng + 0.4)
		_tele.global_position = _locked
		_tele.rotation = Vector3.ZERO
	_tele.visible = true


static func _disc(r: float) -> Mesh:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 24
	return cm


func _resolve(pos: Vector3, rng: float) -> void:
	_tele.visible = false
	var atk := String(edef.get("attack", "melee"))
	var dmg := int(edef.get("damage", 1))
	var cool := float(edef.get("cooldown", 1.5))
	cd = cool
	var hit_player := false
	var pp := _player_pos()
	if _player_ok():
		match atk:
			"slam":
				hit_player = _flat(pp, _locked) <= 1.7
			"ranged":
				hit_player = _seg_dist(Vector2(pp.x, pp.z), Vector2(pos.x, pos.z), Vector2(_locked.x, _locked.z)) <= 0.55
			_:
				hit_player = _flat(pp, pos) <= rng + 0.4
		if hit_player and absf(pp.y - pos.y) > 2.5:
			hit_player = false
	if hit_player:
		host.player.take_hit(dmg, pos)
		attacked.emit(kind, "player")
	elif _target_sid != "" and structure_hit.is_valid():
		var st: Dictionary = structure_target.call(pos)
		if not st.is_empty() and String(st.sid) == _target_sid and _flat(st.pos, pos) <= rng + 1.2:
			structure_hit.call(_target_sid, dmg)
			attacked.emit(kind, _target_sid)
	_enter(S.RECOVER)
	recover_left = cool * (0.6 if atk == "slam" else 0.35)


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0 if ab.length_squared() < 0.0001 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func debug() -> Dictionary:
	return {"kind": kind, "hp": hp, "state": state_name(), "pos": [snappedf(global_position.x, 0.01), snappedf(global_position.z, 0.01)],
		"guard": guard_left > 0.0, "faction": faction}
