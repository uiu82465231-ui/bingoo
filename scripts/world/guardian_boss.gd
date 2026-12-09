class_name GuardianBoss
extends CharacterBody3D
## Reusable Phase 4G Planet Guardian Boss Controller (Vespara, Kryolith, Neravoss).
## Supports all 10 states, 3 combat phases, telegraphed attacks, weak-point windows,
## arena boundary leashing, damage feedback, and clean reset/defeat lifecycle.

signal defeated(guardian_id: String)

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")

enum BossState {
	DORMANT,
	AWAKENING,
	PATROL,
	COMBAT,
	TELEGRAPH,
	ATTACKING,
	RECOVERING,
	ENRAGED,
	DEFEATED,
	RESETTING,
}

var guardian_id := "vespara"
var display_name := ""
var def: Dictionary = {}
var host        # ForestLanding
var arena_rect := Rect2()
var home_pos := Vector3.ZERO
var underwater_only := false

var max_hp := 600.0
var hp := 600.0
var phase := 1
var boss_state: BossState = BossState.DORMANT
var weak_point_open := false
var attack_warning := ""
var ai_enabled := true

var _prop: ForestProp
var _light: OmniLight3D
var _warn_label: Label3D
var _t := 0.0
var _state_t := 0.0
var _cooldown := 1.0
var _attack_dir := Vector3.FORWARD
var _attack_speed := 8.0
var _attack_hit := false
var last_attack_name := ""
var last_damage_taken := 0.0
## Phase 4W-01A diagnostics (not saved): the last weapon hit and the number of weapon hits taken.
var last_hit: Dictionary = {}
var hits_taken := 0
var last_damage_dealt := 0
var _flash_t := 0.0
var _textures := {}
var _glows := {}


var is_rematch := false
var _dot_left := 0.0
var _dot_dps := 0.0
var _dot_acc := 0.0
## Total Venom damage dealt by ticks (diagnostics, not saved).
var dot_damage_total := 0.0


func setup(p_host, gid: String, p_home: Vector3, p_arena: Rect2, p_underwater := false, p_rematch := false) -> void:
	host = p_host
	guardian_id = gid
	home_pos = p_home
	arena_rect = p_arena
	underwater_only = p_underwater
	is_rematch = p_rematch
	def = host.state.guardians.guardian_def(gid)
	display_name = String(def.get("name", gid.capitalize())) + (" (Rematch)" if is_rematch else "")
	max_hp = float(def.get("max_hp", 600))
	hp = max_hp
	phase = 1
	add_to_group("enemy")
	collision_layer = 4 # Enemy layer (AimResolver & ShotResolver hit natively!)
	collision_mask = 1
	position = home_pos
	_load_sprites()
	_build_body()
	boss_state = BossState.DEFEATED if (not is_rematch and host.state.guardians.is_defeated(gid)) else BossState.DORMANT
	if boss_state == BossState.DEFEATED:
		visible = false
		collision_layer = 0
		set_physics_process(false)


## Phase 4V: delivered Batch D poses (slot guardian.<id>.<pose>) when present, else the night-pack sprites.
var art_source := "night"
var art_pixel_size := 0.014


func _load_sprites() -> void:
	var delivered := 0
	for pose in ["idle_01", "idle_02", "telegraph", "attack", "enraged", "defeated"]:
		var sid := "guardian.%s.%s" % [guardian_id, pose]
		if AssetLibrary4V.is_filled(sid):
			delivered += 1
		var tex := AssetLibrary4V.texture(sid)
		if tex != null:
			_textures[pose] = tex
		var gl := AssetLibrary4V.glow_for(sid)
		if gl != null:
			_glows[pose] = gl
	# Mixed sets would change scale between poses: use the delivered set only when it is complete.
	if delivered == 6:
		art_source = "slot"
		art_pixel_size = AssetLibrary4V.pixel_size("guardian.%s.idle_01" % guardian_id, 0.014)
	elif delivered > 0:
		for pose in ["idle_01", "idle_02", "telegraph", "attack", "enraged", "defeated"]:
			var p := "res://assets/sprites/starlit_night/guardian_%s_%s.png" % [guardian_id, pose]
			var gp := "res://assets/sprites/starlit_night/guardian_%s_%s_glow.png" % [guardian_id, pose]
			if ResourceLoader.exists(p):
				_textures[pose] = load(p)
			if ResourceLoader.exists(gp):
				_glows[pose] = load(gp)


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	# Matches full visible boss silhouette (head + torso + base) so RMB clicks never slip to floor behind!
	cyl.radius = 1.35
	cyl.height = 2.8
	cs.shape = cyl
	cs.position.y = 1.4
	add_child(cs)
	_prop = ForestProp.new()
	_prop.name = "Prop"
	_prop.custom_texture = _textures.get("idle_01")
	_prop.glow_texture = _glows.get("idle_01")
	_prop.custom_pivot_px = Vector2(192.0, 360.0) if art_source == "slot" else Vector2(112.0, 176.0)
	_prop.smooth_alpha = true
	_prop.pixel_size = art_pixel_size
	_prop.shaded = true
	add_child(_prop)
	add_child(ClickFeedbackScript.make_contact_shadow(1.35, 0.95))
	_light = OmniLight3D.new()
	_light.name = "BossLight"
	_light.position = Vector3(0.0, 1.4, 0.0)
	_light.light_color = _accent_color()
	_light.light_energy = 1.6
	_light.omni_range = 7.5
	add_child(_light)
	_warn_label = Label3D.new()
	_warn_label.name = "WarnLabel"
	_warn_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_warn_label.font_size = 40
	_warn_label.outline_size = 10
	_warn_label.pixel_size = 0.0058
	_warn_label.no_depth_test = true
	_warn_label.render_priority = 12
	_warn_label.position = Vector3(0.0, 2.75, 0.0)
	_warn_label.visible = false
	add_child(_warn_label)


func _accent_color() -> Color:
	match guardian_id:
		"vespara": return Color(0.95, 0.25, 0.65)
		"kryolith": return Color(0.42, 0.72, 1.0)
		_: return Color(0.28, 0.94, 1.0)


func state_name() -> String:
	return ["dormant", "awakening", "patrol", "combat", "telegraph", "attacking", "recovering", "enraged", "defeated", "resetting"][boss_state]


func phase_title() -> String:
	var names: Array = def.get("phase_names", ["Phase 1", "Phase 2", "Phase 3"])
	return String(names[clampi(phase - 1, 0, names.size() - 1)])


func is_engaged() -> bool:
	return boss_state in [BossState.AWAKENING, BossState.COMBAT, BossState.TELEGRAPH, BossState.ATTACKING, BossState.RECOVERING, BossState.ENRAGED]


func aim_center() -> Vector3:
	return global_position + Vector3.UP * 1.25


## Weapon hits from PlayerController.fire_at(): one call per target per attack (a shotgun trigger sums the pellets that hit
## this Guardian). shot_res carries weapon_id, raw_damage (float, weapon units) and pellets_hit (Phase 4W-01A).
func apply_shot(raw_dmg: int, shot_res: Dictionary = {}) -> void:
	take_hit(float(shot_res.get("raw_damage", raw_dmg)), shot_res.get("origin", Vector3.ZERO),
		String(shot_res.get("weapon_id", "")), int(shot_res.get("pellets_hit", 1)))


## Phase 4W-01A authoritative Guardian damage boundary. `raw_dmg` is the actual weapon damage in weapon units (one Pulse
## Rifle shot = 24) after falloff, chain decay, underwater bonus, suit modules and buffs (SandboxState4S.effective_damage);
## it is no longer replaced by the fixed tier value. Here, once each: tier scale (4G weapon_damage / 24), weak point
## (1.75 x (1 + Guardian-weapon weak_point_bonus)), armour (with the firing weapon's armor_penetration; ignored while the weak
## point is open or after a scan), floor 1. `weapon_id` selects the effects of the weapon that fired ("" = neutral hit).
## Last damage and HP are floats; the popup shows the value rounded half away from zero.
func take_hit(raw_dmg: float, _from: Vector3 = Vector3.ZERO, weapon_id := "", pellets := 1) -> void:
	if boss_state == BossState.DEFEATED or hp <= 0.0:
		return
	if underwater_only and host != null and not host.state.uw.diving:
		last_damage_taken = 0.0
		_spawn_status_popup("DIVE [V] TO ENGAGE!", Color(0.42, 0.94, 1.0))
		if host.hud:
			host.hud.show_toast("Neravoss is underwater — dive [V] in Wetlands to fight!", 2.4)
		return
	if boss_state == BossState.DORMANT or boss_state == BossState.PATROL:
		_enter_state(BossState.AWAKENING)
		if host and host.hud:
			host.hud.show_toast("Guardian Awakened: %s!" % display_name, 2.6)
	var st = host.state
	var g4r: GuardianProgression4R = st.guardian4r
	var wdef: Dictionary = st.s4s.weapon_def(weapon_id) if weapon_id != "" and st.s4s != null else {}
	var fx := WeaponCombat4W.guardian_weapon_effects(g4r, weapon_id)
	var scanned: bool = st.guardians.is_scanned(guardian_id)
	var r := WeaponCombat4W.guardian_hit(raw_dmg, {
		"tier_value": st.guardians.guardian_shot_damage(false),
		"reference": WeaponCombat4W.reference_damage(st.s4s),
		"weak_point": weak_point_open,
		"weak_point_mult": float(st.guardians.defs.get("weak_point_multiplier", 1.75)),
		"weak_point_bonus": float(fx.get("weak_point_bonus", 0.0)),
		"armor": float(def.get("armor", 1.0)),
		"armor_ignored": weak_point_open or scanned,
		"armor_pen": float(wdef.get("armor_penetration", 0.0)),
	})
	var dmg: float = r.damage
	var dot := float(fx.get("dot_dps", 0.0))
	if dot > 0.0:
		apply_dot(dot)
	last_damage_taken = dmg
	last_hit = {"raw": raw_dmg, "damage": dmg, "weapon_id": weapon_id, "pellets": pellets, "weak_point": weak_point_open,
		"armor_factor": r.armor_factor, "weak_mult": r.weak_mult}
	hits_taken += 1
	hp = maxf(0.0, hp - dmg)
	_flash_t = 0.16
	_spawn_dmg_popup(int(round(dmg)), weak_point_open, bool(r.armored), pellets)
	if is_inside_tree():
		ActionJuiceScript.spawn_burst(host, global_position + Vector3(0.0, 1.2, 0.0),
			Color(1.0, 0.85, 0.35, 0.9) if weak_point_open else _accent_color(), 8, 2.6, 0.12, 0.30)
	_check_phase_transition()
	if hp <= 0.0:
		_on_defeated()


## Venom (Guardian weapon dot_dps): refresh, never stack. A fresh application starts its tick clock, so the first tick comes
## DOT_TICK_S after the hit; the stronger of the running and the new rate is kept. One status per Guardian (no nodes).
func apply_dot(dps: float) -> void:
	if dps <= 0.0 or boss_state == BossState.DEFEATED:
		return
	if _dot_left <= 0.0:
		_dot_acc = 0.0
		_dot_dps = dps
	else:
		_dot_dps = maxf(_dot_dps, dps)
	_dot_left = WeaponCombat4W.DOT_DURATION_S


func clear_dot() -> void:
	_dot_left = 0.0
	_dot_dps = 0.0
	_dot_acc = 0.0


func dot_active() -> bool:
	return _dot_left > 0.0


## Returns true when the tick defeated the Guardian.
func _tick_dot(delta: float) -> bool:
	if _dot_left <= 0.0 or hp <= 0.0:
		return false
	var step := minf(delta, _dot_left)
	_dot_left = maxf(0.0, _dot_left - delta)
	_dot_acc += step
	while _dot_acc >= WeaponCombat4W.DOT_TICK_S - 1e-6 and hp > 0.0:
		_dot_acc -= WeaponCombat4W.DOT_TICK_S
		var tick_dmg := _dot_dps * WeaponCombat4W.DOT_TICK_S
		hp = maxf(0.0, hp - tick_dmg)
		dot_damage_total += tick_dmg
		_spawn_status_popup("-%d VENOM" % int(round(tick_dmg)), Color(0.62, 1.0, 0.48), 24)
		_check_phase_transition()
	if _dot_left <= 0.0:
		clear_dot()
	if hp <= 0.0:
		_on_defeated()
		return true
	return false


func _check_phase_transition() -> void:
	var frac := hp / maxf(max_hp, 1.0)
	var th: Array = def.get("phase_thresholds", [0.70, 0.35])
	var want_phase := 1
	if frac <= float(th[1]):
		want_phase = 3
	elif frac <= float(th[0]):
		want_phase = 2
	if want_phase > phase:
		phase = want_phase
		_enter_state(BossState.ENRAGED)
		if host and host.hud:
			host.hud.show_toast("%s — %s!" % [display_name, phase_title()], 2.6)
		if is_inside_tree():
			ActionJuiceScript.spawn_burst(host, global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.32, 0.52, 0.95), 16, 3.8, 0.16, 0.55)


func _on_defeated() -> void:
	if boss_state == BossState.DEFEATED:
		return
	clear_dot()
	boss_state = BossState.DEFEATED
	weak_point_open = false
	attack_warning = ""
	_set_pose("defeated")
	if _warn_label:
		_warn_label.visible = false
	collision_layer = 0
	if not is_rematch:
		host.state.guardians.mark_defeated(guardian_id)
	elif host != null and host.state != null and host.state.guardian4r != null:
		host.state.guardian4r.on_rematch_defeated(guardian_id)
	if is_inside_tree():
		ActionJuiceScript.spawn_burst(host, global_position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.86, 0.36, 0.95), 20, 4.0, 0.18, 0.65)
	defeated.emit(guardian_id)
	visible = false
	set_physics_process(false)


func _spawn_dmg_popup(amount: int, crit: bool, armored := false, pellets := 1) -> void:
	var suffix := " WEAK!" if crit else (" ARMOR" if armored else "")
	if pellets > 1:
		suffix = " x%d%s" % [pellets, suffix]
	var col := Color(1.0, 0.88, 0.32) if crit else (Color(0.68, 0.86, 1.0) if armored else Color(0.95, 0.95, 1.0))
	_spawn_status_popup("-%d%s" % [amount, suffix], col, 38 if crit else 30)


func _spawn_status_popup(txt: String, col: Color, fsize := 30) -> void:
	if not is_inside_tree():
		return
	var pop := Label3D.new()
	pop.text = txt
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = fsize
	pop.outline_size = 9
	pop.pixel_size = 0.0055
	pop.no_depth_test = true
	pop.render_priority = 14
	pop.modulate = col
	host.add_child(pop)
	pop.global_position = global_position + Vector3(0.0, 2.35, 0.0)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "global_position:y", pop.global_position.y + 0.9, 0.65)
	tw.tween_property(pop, "modulate:a", 0.0, 0.65).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)


func _set_pose(pose: String) -> void:
	if _prop == null:
		return
	var tex: Texture2D = _textures.get(pose, _textures.get("idle_01"))
	var gl: Texture2D = _glows.get(pose, _glows.get("idle_01"))
	if tex != null and _prop.custom_texture != tex:
		_prop.custom_texture = tex
	if _prop.glow_texture != gl:
		_prop.glow_texture = gl


## Phase 4U: the latest telegraph node (QA reads its shape / duration).
var last_telegraph: Node3D = null


func _enter_state(s: BossState) -> void:
	if s == BossState.RESETTING:
		clear_dot()   # 4W-01A: leaving the arena ends the Venom; it cannot finish a resetting Guardian
	boss_state = s
	_state_t = 0.0
	weak_point_open = s == BossState.RECOVERING
	attack_warning = _telegraph_label() if s == BossState.TELEGRAPH else ""
	if s == BossState.AWAKENING:
		host.state.guardians.mark_discovered(guardian_id)
	elif s == BossState.TELEGRAPH and is_inside_tree() and host != null:
		var rcol := Color(1.0, 0.22, 0.56, 0.78) if guardian_id == "vespara" else (Color(0.68, 0.36, 1.0, 0.78) if guardian_id == "kryolith" else Color(0.24, 0.90, 1.0, 0.78))
		SfxSynth.play_tone(self, SfxSynth.GUARDIAN_CUES.get(guardian_id, &"gdn_vespara_warn"), -6.0)
		last_telegraph = ActionJuiceScript.spawn_guardian_telegraph(host, global_position, 2.8 + float(phase) * 0.45, guardian_id, rcol, float(def.get("telegraph_s", 0.9)))


func _physics_process(delta: float) -> void:
	if boss_state == BossState.DEFEATED or host == null:
		return
	# 4W-01A: the Venom status runs on game time even while the AI is paused (it is the target's state, not its behaviour).
	if _tick_dot(delta):
		return
	if not ai_enabled:
		return
	_t += delta
	_state_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_flash_t = maxf(0.0, _flash_t - delta)
	if _prop and _prop.sprite:
		_prop.sprite.modulate = Color(1.5, 0.6, 0.6) if _flash_t > 0.0 else Color.WHITE

	var player: PlayerController = host.player
	if player == null or player.is_down or (underwater_only and not host.state.uw.diving):
		if is_engaged():
			_enter_state(BossState.RESETTING)
		return
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var in_arena := arena_rect.has_point(p2)
	var far_out := not arena_rect.grow(2.5).has_point(p2)
	var dist := global_position.distance_to(player.global_position)
	var speed := float(def.get("speed", 2.8)) * (1.0 + (phase - 1) * 0.16)

	match boss_state:
		BossState.DORMANT:
			_set_pose("idle_01" if int(floor(_t * 2.0)) % 2 == 0 else "idle_02")
			_warn_label.visible = false
			if in_arena:
				_enter_state(BossState.AWAKENING)
				host.hud.show_toast("Guardian Awakened: %s!" % display_name, 3.0)
		BossState.AWAKENING:
			_set_pose("enraged")
			_warn_label.text = display_name.to_upper()
			_warn_label.modulate = _accent_color()
			_warn_label.visible = true
			if _state_t >= 0.8:
				_enter_state(BossState.COMBAT)
		BossState.PATROL, BossState.COMBAT:
			_set_pose("idle_01" if int(floor(_t * 3.0)) % 2 == 0 else "idle_02")
			_warn_label.visible = false
			if far_out:
				_enter_state(BossState.RESETTING)
				return
			var step := Vector3(player.global_position.x, 0.0, player.global_position.z)
			position = position.move_toward(step, delta * speed)
			_clamp_to_arena()
			if _prop:
				_prop.flip = player.global_position.x > global_position.x
			if _cooldown <= 0.0 and dist <= float(def.get("attack_range_m", 7.0)):
				var flat_to := Vector3(player.global_position.x - global_position.x, 0.0, player.global_position.z - global_position.z)
				var flat_len := flat_to.length()
				_attack_dir = flat_to.normalized() if flat_len > 0.05 else Vector3.FORWARD
				# Scale lunge velocity to cover the telegraphed distance cleanly (dodgeable by moving/dashing!)
				_attack_speed = clampf(maxf(speed * 2.6, flat_len / 0.44), speed * 2.2, 14.5)
				last_attack_name = _telegraph_label()
				_attack_hit = false
				_enter_state(BossState.TELEGRAPH)
		BossState.TELEGRAPH:
			_set_pose("telegraph")
			attack_warning = _telegraph_label()
			_warn_label.text = "! " + attack_warning
			_warn_label.modulate = Color(1.0, 0.30, 0.42)
			_warn_label.visible = true
			if int(floor(_state_t * 6.0)) != int(floor((_state_t - delta) * 6.0)):
				ActionJuiceScript.spawn_burst(host, global_position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.25, 0.42, 0.85), 6, 2.4, 0.12, 0.25)
			if _state_t >= float(def.get("telegraph_s", 0.9)):
				_enter_state(BossState.ATTACKING)
		BossState.ATTACKING:
			_set_pose("attack")
			_warn_label.visible = false
			position += _attack_dir * delta * _attack_speed
			_clamp_to_arena()
			var flat_d := Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()
			if not _attack_hit and flat_d <= 2.25:
				_attack_hit = true
				var dmg_out := int(def.get("damage", 1))
				last_damage_dealt = dmg_out
				player.take_hit(dmg_out, global_position)
				if is_inside_tree():
					ActionJuiceScript.spawn_burst(host, player.global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.30, 0.42, 0.95), 10, 3.0, 0.14, 0.35)
			if _state_t >= 0.48:
				_cooldown = float(def.get("attack_cooldown_s", 2.2)) * (0.82 if phase == 3 else 1.0)
				_enter_state(BossState.RECOVERING)
		BossState.RECOVERING:
			_set_pose("idle_02")
			weak_point_open = true
			_warn_label.text = "WEAK POINT OPEN!"
			_warn_label.modulate = Color(1.0, 0.90, 0.34)
			_warn_label.visible = true
			if _state_t >= float(def.get("recover_s", 1.4)):
				weak_point_open = false
				_enter_state(BossState.COMBAT)
		BossState.ENRAGED:
			_set_pose("enraged")
			_warn_label.text = phase_title().to_upper()
			_warn_label.modulate = Color(1.0, 0.35, 0.55)
			_warn_label.visible = true
			if _state_t >= 0.95:
				_enter_state(BossState.COMBAT)
		BossState.RESETTING:
			_set_pose("idle_01")
			_warn_label.visible = false
			position = position.move_toward(home_pos, delta * 4.5)
			if position.distance_to(home_pos) < 0.25:
				hp = max_hp
				phase = 1
				_enter_state(BossState.DORMANT)


func _telegraph_label() -> String:
	match guardian_id:
		"vespara": return ["VENOM LUNGE", "BROOD VINES", "QUEEN'S FURY"][clampi(phase - 1, 0, 2)]
		"kryolith": return ["GROUND SLAM", "CRYSTAL RUPTURE", "CORE OVERLOAD"][clampi(phase - 1, 0, 2)]
		_: return ["ABYSSAL LUNGE", "DEEPWATER VORTEX", "LEVIATHAN'S WRATH"][clampi(phase - 1, 0, 2)]


func _clamp_to_arena() -> void:
	position.x = clampf(position.x, arena_rect.position.x + 0.6, arena_rect.end.x - 0.6)
	position.z = clampf(position.z, arena_rect.position.y + 0.6, arena_rect.end.y - 0.6)
