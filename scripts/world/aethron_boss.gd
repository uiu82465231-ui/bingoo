class_name AethronBoss
extends CharacterBody3D
## Phase 4K Underground Miniboss: AETHRON — The Forgotten Sentinel (L-5 Guardian Hall).
## Attack Patterns: Energy Beam, Shockwave, Summon Defense Drones, Shield Phase,
## and Weak-Point Exposure (1.75x damage). Integrates cleanly with RMB Target-Lock,
## LMB ShotResolver hitscan, HUD BossPanel, and SaveV3 defeat persistence.

signal defeated(boss: AethronBoss)

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const UG_DIR := "res://assets/sprites/underground_4k/"

enum State { DORMANT, COMBAT, TELEGRAPH, ATTACKING, RECOVERING, SHIELDED, DEFEATED }

var host            # ForestLanding
var guardian_id := "aethron"
var display_name := "AETHRON — The Forgotten Sentinel"
var def: Dictionary = {}
var home_pos := Vector3.ZERO
var arena_rect := Rect2()

var max_hp := 780.0
var hp := 780.0
var phase := 1
var boss_state: int = GuardianBoss.BossState.DORMANT
## Phase 4W-01A diagnostics (not saved).
var last_damage_taken := 0.0
var _state: State = State.DORMANT
var weak_point_open := false
var shield_active := false
var attack_warning := ""
var last_attack_name := ""
var ai_enabled := true

var _sprite: Sprite3D
var _light: OmniLight3D
var _warn_label: Label3D
var _tex: Dictionary = {}
var _t := 0.0
var _state_t := 0.0
var _cooldown := 1.4
var _attack_idx := 0
var _attack_hit := false
var _drones: Array[WildlifeBody] = []


func setup(p_host, p_home: Vector3, p_arena: Rect2) -> void:
	host = p_host
	home_pos = p_home
	arena_rect = p_arena
	def = host.state.ug.aethron_def()
	display_name = String(def.get("name", display_name))
	max_hp = float(def.get("max_hp", 780.0))
	hp = max_hp
	phase = 1
	add_to_group("enemy")
	collision_layer = ShotResolver.LAYER_ENEMY
	collision_mask = 1
	position = home_pos
	for pose in ["idle", "telegraph", "attack", "shield", "defeated"]:
		var p := UG_DIR + "aethron_%s.png" % pose
		var art := SpriteManifest.study_texture("wild_aethron_" + pose)
		if art:
			_tex[pose] = art
		elif ResourceLoader.exists(p):
			_tex[pose] = load(p)
	_build_body()
	if host.state.ug.aethron_defeated:
		_state = State.DEFEATED
		boss_state = GuardianBoss.BossState.DEFEATED
		visible = false
		collision_layer = 0
		set_physics_process(false)


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.45
	cyl.height = 3.0
	cs.shape = cyl
	cs.position.y = 1.5
	add_child(cs)

	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = _tex.get("idle")
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.pixel_size = 0.020
	_sprite.position = Vector3(0.0, 1.55, 0.0)
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	add_child(ClickFeedbackScript.make_contact_shadow(1.45, 1.0))

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.6, 0.3)
	_light.light_color = Color(0.36, 0.94, 1.0)
	_light.omni_range = 8.5
	_light.light_energy = 1.85
	add_child(_light)

	_warn_label = Label3D.new()
	_warn_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_warn_label.font_size = 40
	_warn_label.outline_size = 10
	_warn_label.pixel_size = 0.0058
	_warn_label.no_depth_test = true
	_warn_label.render_priority = 14
	_warn_label.position = Vector3(0.0, 3.05, 0.0)
	_warn_label.visible = false
	add_child(_warn_label)


func phase_title() -> String:
	var names: Array = def.get("phase_names", ["Phase 1", "Phase 2", "Phase 3"])
	return String(names[clampi(phase - 1, 0, names.size() - 1)])


func is_engaged() -> bool:
	return _state != State.DORMANT and _state != State.DEFEATED


func aim_center() -> Vector3:
	return global_position + Vector3.UP * 1.45


func apply_shot(raw_dmg: int, res: Dictionary = {}) -> void:
	take_hit(float(res.get("raw_damage", raw_dmg)), String(res.get("weapon_id", "")))


## Phase 4W-01A: the same damage boundary as GuardianBoss.take_hit (actual weapon damage x tier scale x weak point), with the
## energy shield as the damage factor while it is up and the weak point is closed. It used to charge the full tier value per
## call whatever the weapon (a shotgun trigger = 5 x 30). No Venom, no armour penetration on the shield.
func take_hit(raw_dmg: float = 24.0, weapon_id := "") -> void:
	if _state == State.DEFEATED or hp <= 0.0:
		return
	if _state == State.DORMANT:
		_state = State.COMBAT
		boss_state = GuardianBoss.BossState.COMBAT
		if host and host.hud:
			host.hud.show_toast("Sentinel Awakened: %s!" % display_name, 3.0)
	var st = host.state
	var fx := WeaponCombat4W.guardian_weapon_effects(st.guardian4r, weapon_id)
	var shielded := shield_active and not weak_point_open
	var r := WeaponCombat4W.guardian_hit(raw_dmg, {
		"tier_value": st.guardians.guardian_shot_damage(false),
		"reference": WeaponCombat4W.reference_damage(st.s4s),
		"weak_point": weak_point_open,
		"weak_point_mult": float(st.guardians.defs.get("weak_point_multiplier", 1.75)),
		"weak_point_bonus": float(fx.get("weak_point_bonus", 0.0)),
		"armor": float(def.get("armor_shield", 0.45)) if shielded else 1.0,
	})
	var dmg: float = r.damage
	last_damage_taken = dmg
	hp = maxf(0.0, hp - dmg)
	var ratio := hp / maxf(1.0, max_hp)
	phase = 3 if ratio <= 0.35 else (2 if ratio <= 0.70 else 1)
	if is_inside_tree():
		ActionJuiceScript.spawn_burst(host, aim_center(), Color(0.95, 0.78, 0.34, 0.95) if weak_point_open else Color(0.40, 0.94, 1.0, 0.9), 10, 2.8, 0.12, 0.38)
		SfxSynthScript.play_tone(self, &"ore_hit")
	if hp <= 0.0:
		_on_defeated()


func _paint(pose: String) -> void:
	var idx := ["idle","telegraph","attack","shield","defeated"].find(pose)
	var row := CanopyFacing.heading(self, host.player.global_position - global_position)
	var art := CanopyFacing.frame("turn_aethron", idx, row, 5, Vector2i(160,160))
	_sprite.texture = art if art else _tex.get(pose)


func _on_defeated() -> void:
	if _sprite and is_inside_tree() and host and host.player and SpriteManifest.study_id() == "B":
		_paint("defeated")
		CanopyFacing.collapse(_sprite, get_parent(), "aethron", 0)
	_state = State.DEFEATED
	boss_state = GuardianBoss.BossState.DEFEATED
	weak_point_open = false
	shield_active = false
	attack_warning = ""
	if _warn_label:
		_warn_label.visible = false
	collision_layer = 0
	visible = false
	set_physics_process(false)
	for d in _drones:
		if is_instance_valid(d):
			d.queue_free()
	_drones.clear()
	if host and host.player and host.player.click_orders and host.player.click_orders.target == self:
		host.player.click_orders.clear_target()
	host.state.ug.aethron_defeated = true
	if is_inside_tree():
		ActionJuiceScript.spawn_burst(host, global_position + Vector3.UP * 1.3, Color(1.0, 0.84, 0.36, 0.95), 24, 4.2, 0.18, 0.75)
		SfxSynthScript.play_tone(self, &"deposit")
	if host and host.hud:
		host.hud.show_toast("AETHRON DEFEATED! Claim the Ancient Technology Core!", 3.8)
	defeated.emit(self)


func _physics_process(delta: float) -> void:
	if _state == State.DEFEATED or not ai_enabled or host == null or host.player == null:
		return
	if host.state.ug.current_layer != "underground_l5":
		return
	# 4W-05D: the same shared policy as GuardianBoss / Enemy4O. Esc, Star Map, lost focus (true pause) and ordinary modals
	# ([I] [O] [H], dialogue, civ, Beacon) freeze the encounter: timers, cooldown, telegraph, attack and movement.
	if host.has_method("combat_paused") and host.combat_paused():
		return
	_t += delta
	_state_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _sprite:
		_sprite.position.y = 1.55 + 0.14 * sin(_t * 2.6)

	var p: Vector3 = host.player.global_position
	var in_arena := arena_rect.has_point(Vector2(p.x, p.z))
	var dist := Vector2(p.x - global_position.x, p.z - global_position.z).length()

	match _state:
		State.DORMANT:
			if in_arena and dist < 10.5 and not host.player.is_down:
				_state = State.COMBAT
				boss_state = GuardianBoss.BossState.COMBAT
				_cooldown = 1.0
				if host.hud:
					host.hud.show_toast("AETHRON — The Forgotten Sentinel awakens!", 2.8)
		State.COMBAT:
			weak_point_open = false
			shield_active = false
			attack_warning = ""
			if _warn_label:
				_warn_label.visible = false
			if _sprite:
				_paint("idle")
			if not in_arena or host.player.is_down:
				position = position.move_toward(home_pos, delta * 2.5)
				return
			# Hover toward optimal range
			var goal := Vector3(clampf(p.x, arena_rect.position.x + 2.5, arena_rect.end.x - 2.5), home_pos.y, clampf(p.z - 4.2, arena_rect.position.y + 2.5, arena_rect.end.y - 2.5))
			position = position.move_toward(goal, delta * (2.6 if phase < 3 else 3.4))
			if _cooldown <= 0.0:
				_begin_next_pattern()
		State.TELEGRAPH:
			var tele_s := float(def.get("telegraph_s", 0.95)) * (0.85 if phase == 3 else 1.0)
			if _sprite:
				_paint("telegraph")
			if _light:
				_light.light_color = Color(1.0, 0.34, 0.42)
			if _state_t >= tele_s:
				_state = State.ATTACKING
				boss_state = GuardianBoss.BossState.ATTACKING
				_state_t = 0.0
				_attack_hit = false
		State.ATTACKING:
			if _sprite:
				_paint("attack")
			if not _attack_hit:
				_execute_attack(p, dist)
				_attack_hit = true
			if _state_t >= 0.48:
				_state = State.RECOVERING
				boss_state = GuardianBoss.BossState.RECOVERING
				_state_t = 0.0
				weak_point_open = true
				attack_warning = ""
				if _warn_label:
					_warn_label.text = "WEAK POINT EXPOSED!"
					_warn_label.modulate = Color(1.0, 0.92, 0.36)
					_warn_label.visible = true
		State.SHIELDED:
			shield_active = true
			weak_point_open = false
			if _sprite:
				_paint("shield")
			if _light:
				_light.light_color = Color(0.35, 0.90, 1.0)
			if _warn_label:
				_warn_label.text = "SHIELD PHASE"
				_warn_label.modulate = Color(0.45, 0.94, 1.0)
				_warn_label.visible = true
			if _state_t >= 2.2:
				shield_active = false
				_state = State.RECOVERING
				boss_state = GuardianBoss.BossState.RECOVERING
				_state_t = 0.0
				weak_point_open = true
				if _warn_label:
					_warn_label.text = "CORE OVERHEATED — WEAK POINT!"
					_warn_label.modulate = Color(1.0, 0.92, 0.36)
		State.RECOVERING:
			weak_point_open = true
			if _sprite:
				_paint("idle")
			if _light:
				_light.light_color = Color(1.0, 0.86, 0.34)
			if _state_t >= float(def.get("recover_s", 1.5)):
				weak_point_open = false
				_state = State.COMBAT
				boss_state = GuardianBoss.BossState.COMBAT
				_state_t = 0.0
				_cooldown = float(def.get("attack_cooldown_s", 2.3)) * (0.82 if phase == 3 else 1.0)


func _begin_next_pattern() -> void:
	var patterns := ["ENERGY BEAM", "SHOCKWAVE"]
	if phase >= 2:
		patterns.append("SHIELD PHASE")
		patterns.append("SUMMON DEFENSE DRONES")
	var pat: String = patterns[_attack_idx % patterns.size()]
	_attack_idx += 1
	last_attack_name = pat
	if pat == "SHIELD PHASE":
		_state = State.SHIELDED
		boss_state = GuardianBoss.BossState.COMBAT
		_state_t = 0.0
		attack_warning = "SHIELD PHASE"
		return
	_state = State.TELEGRAPH
	boss_state = GuardianBoss.BossState.TELEGRAPH
	_state_t = 0.0
	attack_warning = pat
	if _warn_label:
		_warn_label.text = "! " + pat
		_warn_label.modulate = Color(1.0, 0.34, 0.44)
		_warn_label.visible = true


func _execute_attack(p: Vector3, dist: float) -> void:
	var dmg := int(def.get("damage", 2))
	match last_attack_name:
		"ENERGY BEAM":
			ActionJuiceScript.spawn_burst(host, global_position.lerp(p, 0.5) + Vector3.UP * 0.9, Color(1.0, 0.34, 0.42, 0.95), 14, 3.6, 0.14, 0.45)
			if dist <= 7.5 and absf(p.x - global_position.x) < 2.2 and not host.player.dash.is_active():
				host.player.take_hit(dmg, global_position)
		"SHOCKWAVE":
			ActionJuiceScript.spawn_burst(host, global_position + Vector3.UP * 0.4, Color(1.0, 0.72, 0.28, 0.95), 18, 4.5, 0.16, 0.50)
			if dist <= 4.8 and not host.player.dash.is_active():
				host.player.take_hit(dmg, global_position)
		"SUMMON DEFENSE DRONES":
			_spawn_defense_drones()


func _spawn_defense_drones() -> void:
	# Cap at 2 active summoned defense drones
	var alive_list: Array[WildlifeBody] = []
	for d in _drones:
		if is_instance_valid(d) and d.is_alive():
			alive_list.append(d)
	_drones = alive_list
	if _drones.size() >= 2 or get_parent() == null:
		return
	var tex_d := SpriteManifest.study_texture("wild_creature_defense_drone")
	if not tex_d and ResourceLoader.exists(UG_DIR + "creature_defense_drone.png"):
		tex_d = load(UG_DIR + "creature_defense_drone.png")
	for side in [-2.6, 2.6]:
		if _drones.size() >= 2:
			break
		var dr := WildlifeBody.new()
		dr.name = "AethronDrone_%d_%d" % [int(_t * 10), _drones.size()]
		dr.stable_loot_id = "loot_aethron_drone_%d" % _drones.size()
		dr.configure("defense_drone", "Defense Drone", 2, 0.62, 1.15, 0.75, Color(1.0, 0.42, 0.52, 0.9))
		dr.combat_hostile = true   # 4W-05B: part of the boss encounter
		dr.position = position + Vector3(side, 0.4, 1.6)
		var spr := Sprite3D.new()
		spr.texture = tex_d
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.pixel_size = 0.013
		spr.position = Vector3(0.0, 0.72, 0.0)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		dr.add_child(spr)
		get_parent().add_child(dr)
		_drones.append(dr)
