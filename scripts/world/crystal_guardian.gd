extends Node3D
## Phase 4E Crystal Highlands territorial alien guardian ("CrystalStalker").
##   - Spawns 1 guardian per chunk load at HOME_POS (away from chunk entrance & reload safe point)
##   - States: CALM (patrols crystal loop) -> WARN (visual flare + telegraph before attack) -> LUNGE
##   - Backing away returns guardian to CALM without damage; unloading chunk frees it cleanly.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const ClickFeedbackScript := preload("res://scripts/forest/click_feedback.gd")

enum StalkerMode { CALM, WARN, LUNGE, RETURN }

const HOME_POS := Vector3(55.4, 0.0, -9.2)
const PATROL_POINTS := [
	Vector3(55.4, 0.0, -9.2),
	Vector3(53.4, 0.0, -10.8),
	Vector3(55.8, 0.0, -11.4),
]

var guardian: WildlifeBody
var guardian_prop: ForestProp
var guardian_light: OmniLight3D
var warn_label: Label3D
var state: StalkerMode = StalkerMode.CALM
var patrol_idx := 0
var _warn_t := 0.0
var _cooldown := 0.0
var _telegraph_t := 0.0

var _tex_calm: Texture2D
var _tex_calm_glow: Texture2D
var _tex_warn: Texture2D
var _tex_warn_glow: Texture2D


func _ready() -> void:
	_tex_calm = _load_opt("res://assets/sprites/starlit_night/crystal_guardian_calm.png")
	_tex_calm_glow = _load_opt("res://assets/sprites/starlit_night/crystal_guardian_calm_glow.png")
	_tex_warn = _load_opt("res://assets/sprites/starlit_night/crystal_guardian_warn.png")
	_tex_warn_glow = _load_opt("res://assets/sprites/starlit_night/crystal_guardian_warn_glow.png")
	_spawn_guardian()


func _load_opt(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _cfg(key: String, fallback: float) -> float:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc != null and sc.get("state") != null and sc.state.get("eco") != null:
		return float(sc.state.eco.cfg(key, fallback))
	return fallback


func _standard_expedition() -> bool:
	var world := get_tree().current_scene as ForestLanding
	return world != null and world.state != null and world.state.habitat.enabled


func _sync_hostility(standard: bool) -> void:
	guardian.combat_hostile = not standard


func _spawn_guardian() -> void:
	var body := WildlifeBody.new()
	body.configure("crystal_guardian", "Crystal Guardian", 5, 0.88, 1.75, 0.88, Color(0.65, 0.72, 1.0, 0.92))
	body.stable_loot_id = "loot_crystal_guardian_hl"
	body.hit_taken.connect(func(_amt: int, rem: int) -> void:
		if rem > 0 and state == StalkerMode.CALM and not _standard_expedition():
			state = StalkerMode.WARN
			_warn_t = 0.0
			_set_visual_alert(true))
	guardian = body
	_sync_hostility(_standard_expedition())
	guardian.name = "CrystalGuardian"
	guardian.position = HOME_POS
	add_child(guardian)
	guardian_prop = ForestProp.new()
	guardian_prop.name = "Prop"
	guardian_prop.custom_texture = _tex_calm
	guardian_prop.glow_texture = _tex_calm_glow
	guardian_prop.custom_pivot_px = Vector2(80.0, 128.0)
	guardian_prop.smooth_alpha = true
	guardian_prop.pixel_size = 0.0096
	guardian_prop.shaded = true
	guardian.add_child(guardian_prop)
	guardian.add_child(ClickFeedbackScript.make_contact_shadow(0.75, 0.52))
	guardian_light = OmniLight3D.new()
	guardian_light.name = "Glow"
	guardian_light.position = Vector3(0.0, 0.9, 0.0)
	guardian_light.light_color = Color(0.55, 0.68, 1.0)
	guardian_light.light_energy = 1.0
	guardian_light.omni_range = 4.2
	guardian.add_child(guardian_light)
	warn_label = Label3D.new()
	warn_label.name = "WarnSign"
	warn_label.text = "! TERRITORY"
	warn_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	warn_label.font_size = 38
	warn_label.outline_size = 10
	warn_label.pixel_size = 0.0055
	warn_label.no_depth_test = true
	warn_label.render_priority = 10
	warn_label.position = Vector3(0.0, 1.85, 0.0)
	warn_label.modulate = Color(1.0, 0.30, 0.45)
	warn_label.visible = false
	guardian.add_child(warn_label)


func _set_visual_alert(alert: bool) -> void:
	if guardian_prop:
		var tex := _tex_warn if alert else _tex_calm
		var glow := _tex_warn_glow if alert else _tex_calm_glow
		if tex != null and guardian_prop.custom_texture != tex:
			guardian_prop.custom_texture = tex
		if guardian_prop.glow_texture != glow:
			guardian_prop.glow_texture = glow
	if guardian_light:
		guardian_light.light_color = Color(1.0, 0.25, 0.48) if alert else Color(0.55, 0.68, 1.0)
		guardian_light.light_energy = 1.85 if alert else 1.0
	if warn_label:
		warn_label.visible = alert


func state_name() -> String:
	return ["calm", "warn", "lunge", "return"][state]


func _physics_process(delta: float) -> void:
	if guardian == null or not guardian.visible or ModalFreeze.frozen(self):   # 4Y Issue M
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var warn_r := _cfg("guardian_warn_radius_m", 4.8)
	var release_r := _cfg("guardian_release_radius_m", 5.5)
	var atk_r := _cfg("guardian_attack_radius_m", 3.5)
	var warn_s := _cfg("guardian_warn_s", 0.9)
	var p_valid: bool = player != null and not bool(player.get("is_down")) and not bool(player.get("in_vehicle"))
	var dist := guardian.global_position.distance_to(player.global_position) if p_valid else 999.0
	var home_dist := guardian.position.distance_to(HOME_POS)
	# The original stalker shares the Standard expedition's arena and reward approach.
	var standard := _standard_expedition()
	if guardian.combat_hostile == standard:
		_sync_hostility(standard)
	# 4W-01B: the stalker ignores an explorer who is in a running Kryolith encounter (its patrol overlaps the arena), so it
	# never joins the Guardian fight; it returns home and stays calm until the encounter ends.
	if standard or (p_valid and GuardianBoss.encounter_near(get_tree(), player.global_position)):
		dist = 999.0

	match state:
		StalkerMode.CALM:
			_set_visual_alert(false)
			var goal: Vector3 = PATROL_POINTS[patrol_idx]
			var step := guardian.position.move_toward(goal, delta * 1.15)
			if guardian_prop and absf(step.x - guardian.position.x) > 0.002:
				guardian_prop.flip = step.x > guardian.position.x
			guardian.position = step
			if guardian.position.distance_to(goal) < 0.15:
				patrol_idx = (patrol_idx + 1) % PATROL_POINTS.size()
			if dist < warn_r:
				state = StalkerMode.WARN
				_warn_t = 0.0
				_telegraph_t = 0.0
				_set_visual_alert(true)
		StalkerMode.WARN:
			_set_visual_alert(true)
			if guardian_prop and p_valid:
				guardian_prop.flip = player.global_position.x > guardian.global_position.x
			_warn_t += delta
			_telegraph_t += delta
			if _telegraph_t >= 0.24 and is_inside_tree():
				_telegraph_t = 0.0
				ActionJuiceScript.spawn_burst(self, guardian.global_position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.24, 0.46, 0.85), 6, 2.0, 0.11, 0.28)
			if dist > release_r:
				state = StalkerMode.RETURN
			elif _warn_t >= warn_s and dist <= atk_r and _cooldown <= 0.0:
				state = StalkerMode.LUNGE
		StalkerMode.LUNGE:
			_set_visual_alert(true)
			if not p_valid or home_dist > 5.5 or dist > release_r:
				state = StalkerMode.RETURN
				return
			var target := Vector3(player.global_position.x, 0.0, player.global_position.z)
			guardian.position = guardian.position.move_toward(target, delta * 5.2)
			if guardian.global_position.distance_to(player.global_position) <= 1.15:
				if player.has_method("take_hit"):
					player.take_hit(int(_cfg("guardian_damage", 1.0)), guardian.global_position)
				_cooldown = _cfg("guardian_cooldown_s", 1.6)
				state = StalkerMode.RETURN
		StalkerMode.RETURN:
			_set_visual_alert(false)
			guardian.position = guardian.position.move_toward(HOME_POS, delta * 2.4)
			if guardian.position.distance_to(HOME_POS) < 0.2:
				state = StalkerMode.CALM
