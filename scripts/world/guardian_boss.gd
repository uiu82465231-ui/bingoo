class_name GuardianBoss
extends CharacterBody3D
## Reusable Phase 4G Planet Guardian Boss Controller (Vespara, Kryolith, Neravoss).
## Supports all 10 states, 3 combat phases, telegraphed attacks, weak-point windows,
## arena boundary leashing, damage feedback, and clean reset/defeat lifecycle.
## Phase 4W-01B: each Guardian has three attack families (data/definitions/guardian_combat_4w.json, rules in
## GuardianAttacks4W). Shared lifecycle: DORMANT (idle) -> AWAKENING (engage) -> COMBAT (select attack) -> TELEGRAPH
## -> ATTACKING (execute) -> RECOVERING (weak point after heavy attacks only) -> COMBAT; ENRAGED = phase transition,
## RESETTING = disengaged. Telegraph shape == hit shape; one hit per attack; hazards are bounded and freed with the boss.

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
## Direction of the current attack (x, 0, z); kept for older QA readers.
var _attack_dir := Vector3.FORWARD
var _attack_hit := false
## 4W-01B attack lifecycle (none of this is saved: a reload resets the encounter).
var difficulty := "standard"
var _prof: Dictionary = {}
var _gdef: Dictionary = {}
var _cursor := 0
var _gap := 1.0
var _grace := 0.0
var attack: Dictionary = {}
var attack_seq := 0
var hazards: Array = []
var hazards_spawned := 0
var hazards_peak := 0
var attack_counts := {}
var executed_counts := {}
var player_hits := {}
var dodged_counts := {}
var weak_windows := 0
var recover_windows := 0
var _weak_marker: MeshInstance3D
## Walkability of the arena (0.5 m cells; walls, spires, harvest rocks are solid), scanned once per encounter.
var arena_grid: Dictionary = {}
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
var _nest_hint_shown := false
var _dot_left := 0.0
var _dot_dps := 0.0
var _dot_acc := 0.0
## Total Venom damage dealt by ticks (diagnostics, not saved).
var dot_damage_total := 0.0


var _standard_body: Node3D
var _standard := false


func setup(p_host, gid: String, p_home: Vector3, p_arena: Rect2, p_underwater := false, p_rematch := false) -> void:
	host = p_host
	guardian_id = gid
	home_pos = p_home
	arena_rect = p_arena
	underwater_only = p_underwater
	is_rematch = p_rematch
	def = host.state.guardians.guardian_def(gid)
	_standard = host.state.habitat.enabled
	var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid] if _standard else {}
	display_name = String(encounter.get("name", def.get("name", gid.capitalize()))) + (" (Rematch)" if is_rematch else "")
	max_hp = float(encounter.get("hp", def.get("max_hp", 600)))
	hp = max_hp
	difficulty = String(host.state.p2.difficulty) if host.state != null and host.state.p2 != null else "standard"
	_prof = GuardianAttacks4W.profile(difficulty)
	_gdef = ExpeditionS15.encounter_attacks(gid) if _standard else GuardianAttacks4W.guardian(gid)
	phase = 1
	add_to_group("enemy")
	add_to_group("guardian_boss")
	collision_layer = 4 # Enemy layer (AimResolver & ShotResolver hit natively!)
	collision_mask = 1
	position = home_pos
	if not _standard:
		_load_sprites()
	else:
		art_source = "expedition"
	_build_body()
	boss_state = BossState.DEFEATED if (not is_rematch and host.state.guardians.is_defeated(gid)) else BossState.DORMANT
	if boss_state == BossState.DEFEATED:
		visible = false
		collision_layer = 0
		set_physics_process(false)


## Phase 4V: delivered Batch D poses (slot guardian.<id>.<pose>) when present, else the night-pack sprites.
var art_source := "night"
var art_pixel_size := 0.014
var canopy_art := false
var _skill_poses := {}
var _face_row := 4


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
	# The B set uses the night rig and pivot, with baked highlights rather than mismatched glow masks.
	if delivered == 0 and _textures.size() == 6 and SpriteManifest.study_id() == "B":
		var poses := {}
		for pose in _textures:
			var frame := SpriteManifest.study_texture("guardian_%s_%s" % [guardian_id, pose])
			if frame and frame.get_size() == Vector2(224, 224):
				poses[pose] = frame
		if poses.size() == 6:
			_textures = poses
			_glows.clear()
			canopy_art = true
			for id in GuardianAttacks4W.attack_ids(guardian_id):
				var frames := CanopyGuardianCue.poses(id)
				if frames.size() == 5:
					_skill_poses[id] = frames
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
	if _standard:
		_standard_body = ExpeditionS15.boss_body(self, guardian_id)
		add_child(ClickFeedbackScript.make_contact_shadow(1.35, 0.95))
	else:
		_prop = ForestProp.new()
		_prop.name = "Prop"
		_prop.custom_texture = _textures.get("idle_01")
		_prop.glow_texture = _glows.get("idle_01")
		_prop.custom_pivot_px = Vector2(192.0, 360.0) if art_source == "slot" else Vector2(112.0, 176.0)
		_prop.smooth_alpha = true
		_prop.pixel_size = art_pixel_size
		_prop.shaded = not canopy_art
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
	_warn_label.position = Vector3(0.0, 3.05 if canopy_art else 2.75, 0.0)
	_warn_label.visible = false
	add_child(_warn_label)
	# 4W-01B weak-point indicator: a bright core marker on the body while the weak point is open (shape + label, not colour only)
	_weak_marker = MeshInstance3D.new()
	_weak_marker.name = "WeakPointMarker"
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	_weak_marker.mesh = sm
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(1.0, 0.92, 0.4, 0.95)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.no_depth_test = true
	wm.render_priority = 11
	_weak_marker.material_override = wm
	_weak_marker.position = Vector3(0.0, 1.5, 0.45)
	_weak_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weak_marker.visible = false
	add_child(_weak_marker)


func _accent_color() -> Color:
	if _standard:
		return ExpeditionS15.ENCOUNTERS[guardian_id].tint
	match guardian_id:
		"vespara": return Color(0.95, 0.25, 0.65)
		"kryolith": return Color(0.42, 0.72, 1.0)
		_: return Color(0.28, 0.94, 1.0)


func state_name() -> String:
	return ["dormant", "awakening", "patrol", "combat", "telegraph", "attacking", "recovering", "enraged", "defeated", "resetting"][boss_state]


func phase_title() -> String:
	var names: Array = ExpeditionS15.ENCOUNTERS[guardian_id].phases if _standard \
		else def.get("phase_names", ["Phase 1", "Phase 2", "Phase 3"])
	return String(names[clampi(phase - 1, 0, names.size() - 1)])


## 4W-05B arena ownership: Vespara's arena is the Phase 2A nest clearing. While the Brood Mother is alive there, entering the
## arena belongs to the Brood Mother encounter (Vespara does not wake on arena entry). Only Vespara is affected.
func nest_holds_arena() -> bool:
	if guardian_id != "vespara" or host == null or not ("phase2a" in host) or host.phase2a == null:
		return false
	return host.phase2a.brood_holds_nest()


func is_engaged() -> bool:
	return boss_state in [BossState.AWAKENING, BossState.COMBAT, BossState.TELEGRAPH, BossState.ATTACKING, BossState.RECOVERING, BossState.ENRAGED]


## 4W-01B: true while a Guardian encounter is running and `p` is in (or within `margin` m of) its arena. Wildlife that lives
## near an arena (the Crystal Highlands stalker, the Abyss lantern stalker) stands down then, so no second attacker joins
## a Guardian fight.
static func encounter_near(tree: SceneTree, p: Vector3, margin := 2.0) -> bool:
	if tree == null:
		return false
	for b in tree.get_nodes_in_group("guardian_boss"):
		var gb := b as GuardianBoss
		if gb != null and gb.is_engaged() and gb.arena_rect.grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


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
	if _standard and (host.combat_paused() or host.player == null or not _player_inside(host.player)):
		return
	if _standard and boss_state == BossState.RESETTING:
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
		"armor": (0.90 if _standard else float(def.get("armor", 1.0))),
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
	_cancel_attack()
	clear_hazards()
	boss_state = BossState.DEFEATED
	weak_point_open = false
	if _weak_marker:
		_weak_marker.visible = false
	attack_warning = ""
	_set_pose("defeated")
	if canopy_art and _prop and is_inside_tree() and _prop.custom_texture is AtlasTexture:
		CanopyFacing.collapse(_prop.sprite, get_parent(), guardian_id, _face_row)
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
	if canopy_art and is_inside_tree() and host and host.player:
		var toward: Vector3 = host.player.global_position - global_position
		if attack.has("dir") and boss_state in [BossState.TELEGRAPH, BossState.ATTACKING, BossState.RECOVERING]:
			var aim: Vector2 = attack.dir
			toward = Vector3(aim.x, 0, aim.y)
		_face_row = CanopyFacing.heading(self, toward)
	if canopy_art and pose in ["telegraph", "attack"] and _skill_poses.has(attack.get("id", "")):
		var warning := pose == "telegraph"
		var duration := maxf(.001, float(attack.t_tel if warning else attack.t_exec))
		var progress := clampf(_state_t / duration, 0, 1)
		var frame := mini(2, int(progress * 3)) if warning else 3 + int(progress >= .5)
		tex = CanopyFacing.frame("skill_"+attack.id, frame, _face_row, 5, Vector2i(224,224))
		if not tex:
			tex = _skill_poses[attack.id][frame]
	elif canopy_art and pose in ["idle_01", "idle_02", "enraged", "defeated"]:
		var col := int(pose == "idle_02")
		if pose == "defeated":
			col = 10
		elif pose == "enraged":
			col = 6 + clampi(int(4.0 * _state_t / .95), 0, 3)
		elif boss_state == BossState.RECOVERING:
			col = 2 + clampi(int(4.0 * _state_t / maxf(.001, float(attack.get("t_rec", 1.0)))), 0, 3)
		var directed := CanopyFacing.frame("turn_"+guardian_id, col, _face_row, 14, Vector2i(224,224))
		if directed:
			tex = directed
	if canopy_art and tex is AtlasTexture and _prop.flip:
		_prop.flip = false
	if tex != null and _prop.custom_texture != tex:
		_prop.custom_texture = tex
	if _prop.glow_texture != gl:
		_prop.glow_texture = gl


## Phase 4U: the latest Guardian emblem (under the Guardian's body: identity + cue, not a damage area; QA-C reads it).
var last_telegraph: Node3D = null
## Phase 4W-01B: the first danger telegraph of the current attack (the marked damage area).
var last_attack_telegraph: Node3D = null


func _enter_state(s: BossState) -> void:
	if s == BossState.RESETTING:
		clear_dot()   # 4W-01A: leaving the arena ends the Venom; it cannot finish a resetting Guardian
	if s in [BossState.RESETTING, BossState.DEFEATED, BossState.DORMANT]:
		_cancel_attack()
		clear_hazards()
	elif s == BossState.ENRAGED or s == BossState.COMBAT:
		# a phase transition interrupts the attack in progress (its telegraph disappears, nothing lands); placed hazards stay
		_cancel_attack()
	var was := boss_state
	boss_state = s
	_state_t = 0.0
	weak_point_open = s == BossState.RECOVERING and (_standard or bool(attack.get("heavy", false)))
	attack_warning = String(attack.get("name", _telegraph_label())) if s == BossState.TELEGRAPH else ""
	if s == BossState.AWAKENING:
		if host != null:
			host.state.guardians.mark_discovered(guardian_id)
		_gap = 1.0
		build_arena_grid()   # rescanned per encounter: a harvested rock frees its cells
	elif s == BossState.COMBAT and was == BossState.RECOVERING:
		_gap = GuardianAttacks4W.gap_s(guardian_id, phase, _prof)
	elif s == BossState.ENRAGED:
		_gap = 0.6
	elif s == BossState.RECOVERING:
		recover_windows += 1
		if _standard:
			SfxSynth.play_tone(self, &"switch_clack", -18.0)
		if weak_point_open:
			weak_windows += 1
	elif s == BossState.TELEGRAPH:
		if attack.is_empty():
			# entered from outside the scheduler (tests): the first attack of the phase pattern, deterministic
			var pat := GuardianAttacks4W.pattern(guardian_id, phase, _gdef)
			if not pat.is_empty():
				_make_attack(String(pat[0]))
		if is_inside_tree() and host != null:
			var rcol := Color(1.0, 0.22, 0.56, 0.78) if guardian_id == "vespara" else (Color(0.68, 0.36, 1.0, 0.78) if guardian_id == "kryolith" else Color(0.24, 0.90, 1.0, 0.78))
			SfxSynth.play_tone(self, SfxSynth.GUARDIAN_CUES.get(guardian_id, &"gdn_vespara_warn"), -6.0)
			if not _standard:
				last_telegraph = ActionJuiceScript.spawn_guardian_telegraph(host, global_position, 1.5, guardian_id, rcol, float(attack.get("t_tel", 0.9)))
			_spawn_attack_telegraphs()
	if canopy_art:
		# Render on the transition tick, including the frame when zones arm.
		if s == BossState.TELEGRAPH:
			_set_pose("telegraph")
		elif s == BossState.ATTACKING:
			_set_pose("attack")
			_warn_label.visible = false
		elif s == BossState.RECOVERING:
			_set_pose("idle_02")


func _physics_process(delta: float) -> void:
	if boss_state == BossState.DEFEATED or host == null:
		return
	# 4W-01B: a modal window, the menu or a lost window focus pauses the whole encounter (attacks, hazards, Venom).
	if host.has_method("combat_paused") and host.combat_paused():
		return
	# 4W-01A: the Venom status runs on game time even while the AI is paused (it is the target's state, not its behaviour).
	if _standard and is_engaged() and not _player_inside(host.player):
		_enter_state(BossState.RESETTING)
		return
	if _tick_dot(delta):
		return
	if not ai_enabled:
		return
	_t += delta
	_state_t += delta
	_gap = maxf(0.0, _gap - delta)
	_grace = maxf(0.0, _grace - delta)
	_flash_t = maxf(0.0, _flash_t - delta)
	if _prop and _prop.sprite:
		_prop.sprite.modulate = Color(1.5, 0.6, 0.6) if _flash_t > 0.0 else Color.WHITE
	if _standard_body:
		_standard_body.rotation.y += delta * (1.5 if boss_state == BossState.TELEGRAPH else 0.55)
		_standard_body.position.y = 1.4 + sin(_t * 2.5) * 0.11
	_tick_hazards(delta)

	var player: PlayerController = host.player
	if player == null or player.is_down or (underwater_only and not host.state.uw.diving):
		if is_engaged():
			_enter_state(BossState.RESETTING)
		return
	if canopy_art and player.camera:
		# Lift only the text when the camera projects the player under it.
		var view := player.camera.global_basis
		var delta_label := player.global_position - _warn_label.global_position
		var dy := delta_label.dot(view.y)
		var conflict := absf(delta_label.dot(view.x)) < 2.9 and dy > -1.9 and dy < .35
		_warn_label.offset.y = (dy + 1.95) / _warn_label.pixel_size if conflict else 0.0
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var in_arena := arena_rect.has_point(p2)
	var far_out := not arena_rect.grow(2.5).has_point(p2)
	var b2 := Vector2(global_position.x, global_position.z)
	var dist := b2.distance_to(p2)
	var speed := float(def.get("speed", 2.8)) * (1.0 + (phase - 1) * 0.16)
	if _weak_marker:
		_weak_marker.visible = weak_point_open
	# DISENGAGED: leaving the arena ends the encounter at once, whatever the Guardian is doing (the attack in progress and
	# every placed hazard are removed by RESETTING; nothing keeps running behind the explorer's back)
	if far_out and boss_state in [BossState.COMBAT, BossState.TELEGRAPH, BossState.ATTACKING, BossState.RECOVERING, BossState.ENRAGED]:
		_enter_state(BossState.RESETTING)
		return

	match boss_state:
		BossState.DORMANT:
			_set_pose("idle_01" if int(floor(_t * 2.0)) % 2 == 0 else "idle_02")
			_warn_label.visible = false
			if in_arena and not _standard and nest_holds_arena():
				# 4W-05B: walking into the nest clearing is the Brood Mother's fight; Vespara keeps sleeping (a deliberate hit on
				# Vespara still starts its encounter, and the Brood Mother then withdraws: see Phase2AController).
				if not _nest_hint_shown:
					_nest_hint_shown = true
					host.hud.show_toast("%s slumbers while the Brood Mother guards the nest. Strike %s to challenge it." % [display_name, display_name], 3.0)
			elif in_arena and not _nest_hint_shown:
				# (after a nest-held visit Vespara waits for a fresh entry: the Brood Mother's fall never chains straight into a
				# second boss fight while the explorer picks up the nest drop)
				_enter_state(BossState.AWAKENING)
				host.hud.show_toast("Guardian Awakened: %s!" % display_name, 3.0)
			elif not in_arena:
				_nest_hint_shown = false
		BossState.AWAKENING:
			_set_pose("enraged")
			_warn_label.text = display_name.to_upper()
			_warn_label.modulate = _accent_color()
			_warn_label.visible = true
			if _state_t >= 0.8:
				_enter_state(BossState.COMBAT)
		BossState.PATROL, BossState.COMBAT:
			# SELECT_ATTACK: close in to the Guardian's working distance, then start the next attack of the phase pattern
			_set_pose("idle_01" if int(floor(_t * 3.0)) % 2 == 0 else "idle_02")
			_warn_label.visible = false
			if far_out:
				_enter_state(BossState.RESETTING)
				return
			var keep := float(_gdef.get("keep_distance_m", 2.5))
			if dist > keep:
				var step := Vector3(player.global_position.x, position.y, player.global_position.z)
				var nxt := position.move_toward(step, delta * speed)
				if GuardianAttacks4W.grid_free(arena_grid, Vector2(nxt.x, nxt.z)) or not GuardianAttacks4W.grid_free(arena_grid, Vector2(position.x, position.z)):
					position = nxt
				_clamp_to_arena()
			if _prop and not (canopy_art and _prop.custom_texture is AtlasTexture):
				_prop.flip = player.global_position.x > global_position.x
			if _gap <= 0.0:
				var pick := GuardianAttacks4W.pick_attack(guardian_id, phase, _cursor, dist, _gdef)
				if String(pick.id) != "":
					_cursor = int(pick.cursor)
					_make_attack(String(pick.id))
					_enter_state(BossState.TELEGRAPH)
		BossState.TELEGRAPH:
			_set_pose("telegraph")
			_warn_label.text = "! " + attack_warning
			_warn_label.modulate = Color("fff588") if canopy_art else Color(1.0, 0.30, 0.42)
			_warn_label.visible = true
			_tick_tracking(delta, p2)
			var f := _state_t / maxf(0.01, float(attack.get("t_tel", 1.0)))
			for e in attack.get("shapes", []):
				GuardianTelegraph4W.set_progress(e.node, _state_t / maxf(0.01, float(attack.t_tel) + float(e.delay)))
			if f >= 1.0:
				_enter_state(BossState.ATTACKING)
				_start_execute()
		BossState.ATTACKING:
			_set_pose("attack")
			_warn_label.visible = false
			_tick_execute(delta, player, p2)
			if _state_t >= float(attack.get("t_exec", 0.3)):
				_finish_execute()
				_enter_state(BossState.RECOVERING)
		BossState.RECOVERING:
			_set_pose("idle_02")
			_warn_label.text = "WEAK POINT OPEN!" if weak_point_open else "RECOVERING"
			_warn_label.modulate = Color(1.0, 0.90, 0.34) if weak_point_open else Color(0.75, 0.85, 1.0)
			_warn_label.visible = true
			if _state_t >= float(attack.get("t_rec", 1.0)):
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
			position = position.move_toward(Vector3(home_pos.x, position.y, home_pos.z), delta * 4.5)
			if Vector2(position.x - home_pos.x, position.z - home_pos.z).length() < 0.25:
				hp = max_hp
				phase = 1
				_cursor = 0
				_enter_state(BossState.DORMANT)


# --- 4W-01B attack lifecycle ------------------------------------------------------------------------------------------

## Build the attack instance (shapes are fixed here, except the direction of tracking attacks during the telegraph).
func _make_attack(aid: String) -> void:
	var a: Dictionary = _gdef.get("attacks", {}).get(aid, {})
	if a.is_empty():
		attack = {}
		return
	attack_seq += 1
	var player: Node3D = host.player if host != null else null
	var b2 := Vector2(global_position.x, global_position.z)
	var p2 := Vector2(player.global_position.x, player.global_position.z) if player != null else b2 + Vector2(0.0, 1.0)
	var to_p := p2 - b2
	var dist := to_p.length()
	var dir := to_p / dist if dist > 0.05 else Vector2(0.0, 1.0)
	_attack_dir = Vector3(dir.x, 0.0, dir.y)
	var t_tel := GuardianAttacks4W.telegraph_s(a, _prof)
	var inst := {"id": aid, "seq": attack_seq, "name": String(a.get("name", aid.to_upper())), "kind": String(a.get("shape", "")),
		"heavy": bool(a.get("heavy", false)), "dmg": GuardianAttacks4W.damage_out(a, _prof), "t_tel": t_tel,
		"t_rec": GuardianAttacks4W.recover_s(a, _prof), "t_exec": float(a.get("execute_s", 0.2)),
		"track_left": t_tel * float(a.get("track_frac", 0.0)), "turn": GuardianAttacks4W.turn_rate(a, _prof),
		"dir": dir, "origin": b2, "hit": false, "shapes": [], "def": a}
	var shapes: Array = []
	match String(a.get("shape", "")):
		"rect":
			var ln := float(a.get("fixed_length", 0.0))
			if ln <= 0.0:
				ln = clampf(dist + float(a.get("length_extra", 2.0)), float(a.get("min_length", 4.0)), float(a.get("max_length", 9.0)))
			inst["len_max"] = ln
			ln = GuardianAttacks4W.lane_length(arena_grid, b2, dir, ln, arena_rect)
			inst["len"] = ln
			shapes.append({"shape": GuardianAttacks4W.rect(b2, dir, ln, float(a.get("half_width", 0.9))), "delay": 0.0, "active_s": float(a.get("execute_s", 0.3))})
		"sweep":
			var active := float(a.get("execute_s", 0.2))
			var radius := float(a.get("radius", 5.0))
			for index in 3:
				var offset := deg_to_rad(float(index - 1) * 39.0)
				shapes.append({"shape": GuardianAttacks4W.fan(b2, dir.rotated(offset), radius,
					deg_to_rad(18.0)), "delay": float(index) * active, "active_s": active, "offset_rad": offset})
			inst["t_exec"] = active * 3.0
		"fan":
			shapes.append({"shape": GuardianAttacks4W.fan(b2, dir, float(a.get("radius", 3.5)), deg_to_rad(float(a.get("half_angle_deg", 60.0)))), "delay": 0.0, "active_s": float(a.get("execute_s", 0.15))})
		"circle":
			shapes.append({"shape": GuardianAttacks4W.circle(b2, float(a.get("radius", 4.0))), "delay": 0.0, "active_s": float(a.get("execute_s", 0.15))})
		"quake":
			var r := float(a.get("radius", 4.2))
			var w := float(a.get("execute_s", 0.15))
			shapes.append({"shape": GuardianAttacks4W.circle(b2, r), "delay": 0.0, "active_s": w})
			if phase >= int(a.get("second_wave_from_phase", 2)):
				var dl := float(a.get("wave_delay_s", 0.6))
				shapes.append({"shape": GuardianAttacks4W.ring(b2, r, float(a.get("ring_outer", 7.2))), "delay": dl, "active_s": w})
				inst["t_exec"] = dl + w
		"zones":
			var zr := float(a.get("zone_radius", 1.3))
			var n := GuardianAttacks4W.zone_count(a, phase, _prof)
			var reach := _escape_speed() * t_tel * 0.8
			var pts := GuardianAttacks4W.place_zones(p2, b2, arena_rect, n, zr, float(a.get("spacing_m", 3.0)), attack_seq, reach, arena_grid)
			var burst := bool(a.get("burst", false))
			for c in pts:
				shapes.append({"shape": GuardianAttacks4W.circle(c, zr), "delay": 0.0, "active_s": float(a.get("execute_s", 0.1)) if burst else 0.0, "zone": true})
			inst["hazard_s"] = float(a.get("hazard_s", 3.0)) * float(_prof.get("hazard_duration_mult", 1.0))
			inst["burst"] = burst
	inst["shapes"] = shapes
	attack = inst
	last_attack_name = String(inst.name)
	_attack_hit = false
	attack_counts[aid] = int(attack_counts.get(aid, 0)) + 1


## Scan the arena once (0.5 m cells, a 0.45 m probe at body height against the world layer): walls, spires and rocks are
## solid. Escape routes, zone placement and lane lengths use it, so a safe spot is always a place the explorer can stand.
func build_arena_grid() -> void:
	arena_grid = GuardianAttacks4W.make_grid(arena_rect, 0.5)
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	var ex: Array[RID] = [get_rid()]
	if host != null and host.player != null:
		ex.append(host.player.get_rid())
	q.exclude = ex
	var y := global_position.y + 1.0
	var sol: PackedByteArray = arena_grid.solid
	for cz in int(arena_grid.r):
		for cx in int(arena_grid.c):
			var p := GuardianAttacks4W.grid_cell_pos(arena_grid, cx, cz)
			q.transform = Transform3D(Basis(), Vector3(p.x, y, p.y))
			if not space.intersect_shape(q, 1).is_empty():
				sol[cz * int(arena_grid.c) + cx] = 1
	arena_grid["solid"] = sol


## Movement speed the explorer has in this arena (walk, or dive underwater): used to keep every zone layout escapable.
func _escape_speed() -> float:
	if host != null and host.player != null:
		return float(host.player.dive_speed) if underwater_only else float(host.player.walk_speed)
	return 3.0


func _cue_id() -> String:
	return String(attack.get("id", "")) if canopy_art else ""


func _spawn_attack_telegraphs() -> void:
	last_attack_telegraph = null
	var col := _accent_color()
	for e in attack.get("shapes", []):
		var node := GuardianTelegraph4W.build(self, e.shape, global_position.y, col, bool(e.get("zone", false)), _cue_id())
		e["node"] = node
		if last_attack_telegraph == null:
			last_attack_telegraph = node
		if float(attack.get("track_left", 0.0)) <= 0.0:
			GuardianTelegraph4W.set_committed(node)


## Limited tracking before commitment: lanes / cones turn toward the explorer at turn_rate_deg/s for track_frac of the
## telegraph, then lock (the border turns solid). The Guardian never re-aims during the execute.
func _tick_tracking(delta: float, p2: Vector2) -> void:
	var left := float(attack.get("track_left", 0.0))
	if left <= 0.0:
		return
	left -= delta
	attack["track_left"] = left
	var b2: Vector2 = attack.origin
	var want := p2 - b2
	var dir: Vector2 = GuardianAttacks4W.rotate_toward(attack.dir, want, float(attack.turn) * delta)
	attack["dir"] = dir
	_attack_dir = Vector3(dir.x, 0.0, dir.y)
	for e in attack.shapes:
		var s: Dictionary = e.shape
		if s.has("dir"):
			var offset_rad := float(e.get("offset_rad", 0.0))
			var s_dir := dir.rotated(offset_rad) if offset_rad != 0.0 else dir
			s["dir"] = s_dir
			if String(s.get("type", "")) == "rect" and attack.has("len_max"):
				# the lane stops at a wall / spire: the marker is rebuilt when its length changes
				var ln := GuardianAttacks4W.lane_length(arena_grid, b2, s_dir, float(attack.len_max), arena_rect)
				if absf(ln - float(s.len)) > 0.2:
					s["len"] = ln
					attack["len"] = ln
					if e.node != null and is_instance_valid(e.node):
						e.node.queue_free()
					e["node"] = GuardianTelegraph4W.build(self, s, global_position.y, _accent_color(), false, _cue_id())
					GuardianTelegraph4W.set_progress(e.node, _state_t / maxf(0.01, float(attack.t_tel)))
					continue
			GuardianTelegraph4W.update_pose(e.node, s, global_position.y)
	if left <= 0.0:
		for e in attack.shapes:
			GuardianTelegraph4W.set_committed(e.node)


func _start_execute() -> void:
	if _standard:
		SfxSynth.play_tone(self, &"wpn_tidal", -19.0)
	executed_counts[String(attack.get("id", ""))] = int(executed_counts.get(String(attack.get("id", "")), 0)) + 1
	if String(attack.get("kind", "")) == "zones":
		# placed zones become timed hazards now (Spore Bloom arms; Crystal Eruption bursts, then lingers)
		for e in attack.shapes:
			_add_hazard(e.shape, e.node, float(attack.hazard_s), int(attack.dmg), String(attack.id), bool(attack.get("burst", false)))
			e["node"] = null
		attack["shapes"] = []
	if bool(attack.def.get("moves_boss", false)):
		var ln := float(attack.get("len", 4.0))
		attack["move_to"] = Vector2(attack.origin) + Vector2(attack.dir) * maxf(0.0, ln - 0.8)


func _tick_execute(delta: float, player: PlayerController, p2: Vector2) -> void:
	var t := _state_t
	if attack.has("move_to"):
		var tgt: Vector2 = attack.move_to
		var total := maxf(0.05, float(attack.t_exec))
		var o: Vector2 = attack.origin
		var cur := o.lerp(tgt, clampf(t / total, 0.0, 1.0))
		position.x = cur.x
		position.z = cur.y
		_clamp_to_arena()
	var pull := float(attack.def.get("pull_speed", 0.0))
	for e in attack.get("shapes", []):
		var t0 := float(e.delay)
		var t1 := t0 + float(e.active_s)
		if t < t0:
			GuardianTelegraph4W.set_progress(e.node, (float(attack.t_tel) + t) / maxf(0.01, float(attack.t_tel) + t0))
			continue
		if t <= t1:
			if not bool(e.get("lit", false)):
				e["lit"] = true
				GuardianTelegraph4W.set_active(e.node)
			if pull > 0.0:
				if _player_in(e.shape, player, p2):
					var d: Vector2 = attack.dir
					player.apply_current(Vector3(-d.x, 0.0, -d.y) * pull, 0.1)
					attack["pulled"] = true
			elif not bool(attack.hit) and _player_in(e.shape, player, p2):
				attack["hit"] = _hit_player(int(attack.dmg), String(attack.id))
		elif e.node != null and is_instance_valid(e.node):
			e.node.queue_free()
			e["node"] = null


func _finish_execute() -> void:
	_attack_hit = bool(attack.get("hit", false))
	if not _attack_hit and int(attack.get("dmg", 0)) > 0:
		dodged_counts[String(attack.id)] = int(dodged_counts.get(String(attack.id), 0)) + 1
	for e in attack.get("shapes", []):
		if e.get("node") != null and is_instance_valid(e.node):
			e.node.queue_free()
		e["node"] = null


func _cancel_attack() -> void:
	for e in attack.get("shapes", []):
		if e.get("node") != null and is_instance_valid(e.node):
			e.node.queue_free()
		e["node"] = null
	attack = {}


func _player_inside(player: PlayerController) -> bool:
	if player == null or player.is_down or player.in_vehicle or (underwater_only and not host.state.uw.diving):
		return false
	var p := player.global_position
	return absf(p.y - home_pos.y) <= 2.0 and arena_rect.has_point(Vector2(p.x, p.z))


func _player_in(shape: Dictionary, player: PlayerController, p2: Vector2) -> bool:
	if player == null or player.is_down or player.in_vehicle:
		return false
	if absf(player.global_position.y - global_position.y) > float(GuardianAttacks4W.data().get("body_vertical_tolerance_m", 3.0)):
		return false
	if not GuardianAttacks4W.contains(shape, p2):
		return false
	if not _standard:
		return true
	if not _player_inside(player):
		return false
	var origin: Vector2 = shape.get("c", shape.get("o", p2))
	var target := player.global_position + Vector3.UP * 0.8
	var source := Vector3(origin.x, global_position.y + 0.8, origin.y)
	if source.distance_squared_to(target) < 0.01:
		return true
	var query := PhysicsRayQueryParameters3D.create(source, target, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## 4W-02D: attacks that are biological, for the armour's spore / toxin resistance. Claws are physical.
const BIO_ATTACKS := ["spore_bloom"]


## One hit on the explorer from attack `aid`. A short shared grace (hit_grace_s) stops overlapping attacks / hazards from
## landing twice in a row. Returns true when the hit landed.
func _hit_player(dmg: int, aid: String) -> bool:
	if dmg <= 0 or _grace > 0.0 or host == null or host.player == null:
		return false
	var player: PlayerController = host.player
	_grace = float(GuardianAttacks4W.data().get("hit_grace_s", 0.9))
	last_damage_dealt = dmg
	player.take_hit(dmg, global_position, aid in BIO_ATTACKS)
	player_hits[aid] = int(player_hits.get(aid, 0)) + 1
	if is_inside_tree():
		ActionJuiceScript.spawn_burst(host, player.global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.30, 0.42, 0.95), 10, 3.0, 0.14, 0.35)
	return true


# --- hazards (temporary, bounded; children of the Guardian, freed with it) -----------------------------------------------

func _add_hazard(shape: Dictionary, node: Node3D, life: float, dmg: int, aid: String, burst: bool) -> void:
	var cap := int(GuardianAttacks4W.data().get("max_hazards", 8))
	while hazards.size() >= cap:
		_free_hazard(hazards.pop_front())
	if node == null or not is_instance_valid(node):
		node = GuardianTelegraph4W.build(self, shape, global_position.y, _accent_color(), true, aid if canopy_art else "")
	GuardianTelegraph4W.set_active(node)
	if burst and node != null:
		_add_crystals(node, shape)
	hazards.append({"shape": shape, "node": node, "life": life, "dmg": dmg, "attack": aid, "hit": false})
	hazards_spawned += 1
	hazards_peak = maxi(hazards_peak, hazards.size())


func _add_crystals(node: Node3D, shape: Dictionary) -> void:
	var r := float(shape.get("r", 1.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.72, 0.55, 1.0)
	for k in 3:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.35, 0.9 - 0.15 * float(k), 0.35)
		mi.mesh = pm
		mi.material_override = mat
		var a := TAU * float(k) / 3.0 + 0.4
		mi.position = Vector3(cos(a), 0.45, sin(a)) * Vector3(r * 0.4, 1.0, r * 0.4)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)


func _tick_hazards(delta: float) -> void:
	if hazards.is_empty():
		return
	var player: PlayerController = host.player if host != null else null
	var p2 := Vector2(player.global_position.x, player.global_position.z) if player != null else Vector2(INF, INF)
	var i := 0
	while i < hazards.size():
		var h: Dictionary = hazards[i]
		h.life = float(h.life) - delta
		if float(h.life) <= 0.0:
			_free_hazard(h)
			hazards.remove_at(i)
			continue
		if not bool(h.hit) and player != null and _player_in(h.shape, player, p2):
			h["hit"] = _hit_player(int(h.dmg), String(h.attack))
		i += 1


func _free_hazard(h: Dictionary) -> void:
	var n = h.get("node")
	if n != null and is_instance_valid(n):
		n.queue_free()
	h["node"] = null


func clear_hazards() -> void:
	for h in hazards:
		_free_hazard(h)
	hazards.clear()


func _exit_tree() -> void:
	_cancel_attack()
	clear_hazards()


## Everything that can hurt the explorer right now or soon (the telegraph a person reads). Each entry:
## {shape, attack, active (damaging now), t_damage (s until damaging), t_end (s until it stops)}. Read-only (QA agent, HUD).
func danger_zones() -> Array:
	var out: Array = []
	var tel := float(attack.get("t_tel", 0.0))
	if boss_state == BossState.TELEGRAPH or boss_state == BossState.ATTACKING:
		for e in attack.get("shapes", []):
			var start := (tel - _state_t if boss_state == BossState.TELEGRAPH else -_state_t) + float(e.delay)
			var dur := float(e.active_s)
			if bool(e.get("zone", false)):
				dur = float(attack.get("hazard_s", 3.0))
			if bool(attack.get("hit", false)) and not bool(e.get("zone", false)):
				continue
			out.append({"shape": e.shape, "attack": attack.id, "active": start <= 0.0, "t_damage": maxf(0.0, start), "t_end": start + dur,
				"pull": float(attack.def.get("pull_speed", 0.0)) > 0.0, "committed": float(attack.get("track_left", 0.0)) <= 0.0})
	for h in hazards:
		if not bool(h.hit):
			out.append({"shape": h.shape, "attack": h.attack, "active": true, "t_damage": 0.0, "t_end": float(h.life), "pull": false, "committed": true})
	return out


func current_attack_id() -> String:
	return String(attack.get("id", ""))


## Diagnostics for QA / measurement (not saved).
func combat_report() -> Dictionary:
	return {"attacks_started": attack_counts.duplicate(), "attacks_executed": executed_counts.duplicate(), "player_hits": player_hits.duplicate(),
		"dodged": dodged_counts.duplicate(), "hazards_spawned": hazards_spawned, "hazards_peak": hazards_peak, "hazards_live": hazards.size(),
		"weak_windows": weak_windows, "recover_windows": recover_windows, "difficulty": difficulty, "phase": phase, "hp": hp, "max_hp": max_hp}


func _telegraph_label() -> String:
	match guardian_id:
		"vespara": return ["VENOM LUNGE", "BROOD VINES", "QUEEN'S FURY"][clampi(phase - 1, 0, 2)]
		"kryolith": return ["GROUND SLAM", "CRYSTAL RUPTURE", "CORE OVERLOAD"][clampi(phase - 1, 0, 2)]
		_: return ["ABYSSAL LUNGE", "DEEPWATER VORTEX", "LEVIATHAN'S WRATH"][clampi(phase - 1, 0, 2)]


func _clamp_to_arena() -> void:
	position.x = clampf(position.x, arena_rect.position.x + 0.6, arena_rect.end.x - 0.6)
	position.z = clampf(position.z, arena_rect.position.y + 0.6, arena_rect.end.y - 0.6)
