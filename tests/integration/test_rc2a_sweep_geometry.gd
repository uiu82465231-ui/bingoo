extends RefCounted
## RC2-A BUG-01 regression suite: Guardian 3-prong sweep geometry & visual/damage parity.
## Tests Rift Monolith (resonance_beam), Tidal Conduit (current_surge) across phases 1..3,
## pause freeze, retreat/death/reload cleanup, and Legacy single-beam compatibility.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE_PATH := "user://test_saves/rc2a_sweep_geometry.json"

var t


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	SaveService.new(SAVE_PATH).delete_save()
	await _test_standard_sweeps()
	await _test_legacy_single_beam()
	SaveService.new(SAVE_PATH).delete_save()


func _boot(rules: String) -> ForestLanding:
	var sc := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	sc.save_path = SAVE_PATH
	sc.survival_rules = rules
	sc.load_save_on_start = false
	sc.autosave = false
	sc.enemy_ai_enabled = false
	sc.hide_os_cursor = false
	t.root.add_child(sc)
	t.current_scene = sc
	await t.physics_frames(6)
	sc.new_game()
	await t.physics_frames(6)
	sc.player.use_sim_input = true
	sc.player.use_sim_aim = true
	return sc


func _free_scene(sc: ForestLanding) -> void:
	sc.queue_free()
	await t.process_frame
	await t.process_frame


static func _shape_angles_deg(boss: GuardianBoss) -> Array[float]:
	var out: Array[float] = []
	for e in boss.attack.get("shapes", []):
		var d: Vector2 = e.shape.dir
		out.append(rad_to_deg(d.angle()))
	return out


static func _ang_diff_deg(a: float, b: float) -> float:
	return rad_to_deg(angle_difference(deg_to_rad(a), deg_to_rad(b)))


static func _visual_matches_damage(boss: GuardianBoss) -> bool:
	var shapes: Array = boss.attack.get("shapes", [])
	if shapes.is_empty():
		return false
	for e in shapes:
		var node: Node3D = e.get("node")
		if node == null or not is_instance_valid(node):
			return false
		var d: Vector2 = e.shape.dir
		var want_yaw := atan2(d.x, d.y)
		if absf(angle_difference(node.rotation.y, want_yaw)) > 0.02:
			return false
		var meta_shape: Dictionary = node.get_meta("shape", {})
		if not meta_shape.has("dir") or (meta_shape.dir as Vector2).distance_to(d) > 0.002:
			return false
	return true


func _verify_sweep_boss(sc: ForestLanding, gid: String, aid: String, underwater: bool) -> void:
	var player := sc.player
	var arena: Dictionary = sc.guardian_ctl.arena_for(gid)
	var home: Vector3 = arena.home
	sc.state.uw.diving = underwater
	player.diving = underwater
	player.reset_to(home + Vector3(0.0, 0.0, 2.5))
	await t.physics_frames(20)
	var boss: GuardianBoss = sc.guardian_ctl.bosses.get(gid)
	t.check(is_instance_valid(boss), "RC2-A 01 (%s): boss instance exists" % gid)
	if not is_instance_valid(boss):
		return
	var center := boss.arena_rect.get_center()
	var bpos := Vector3(center.x, 0.0, center.y)
	boss.global_position = bpos

	for ph in [1, 2, 3]:
		boss.phase = ph
		player.reset_to(bpos + Vector3(0.0, 0.0, 3.0))
		await t.physics_frames(2)
		boss._enter_state(GuardianBoss.BossState.COMBAT)
		boss._make_attack(aid)
		boss._enter_state(GuardianBoss.BossState.TELEGRAPH)
		var init_angles := _shape_angles_deg(boss)
		var init_base := rad_to_deg((boss.attack.dir as Vector2).angle())
		t.check(init_angles.size() == 3
			and absf(absf(_ang_diff_deg(init_angles[0], init_angles[1])) - 39.0) < 0.5
			and absf(absf(_ang_diff_deg(init_angles[1], init_angles[2])) - 39.0) < 0.5,
			"RC2-A 01 (%s p%d): initial 3-prong sweep has -39/0/+39 deg separation" % [gid, ph],
			str(init_angles))
		player.reset_to(bpos + Vector3(3.0, 0.0, 1.0))
		var rotated := false
		var offsets_ok := true
		var visual_ok := true
		var sample_detail := ""
		for tick in range(1, 61):
			if boss.boss_state != GuardianBoss.BossState.TELEGRAPH:
				break
			boss.attack["track_left"] = maxf(float(boss.attack.get("track_left", 0.0)), 2.0)
			boss._state_t = minf(boss._state_t, float(boss.attack.t_tel) * 0.5)
			await t.physics_frame
			if tick in [1, 5, 10, 60]:
				var angs := _shape_angles_deg(boss)
				var base_deg := rad_to_deg((boss.attack.dir as Vector2).angle())
				if absf(_ang_diff_deg(base_deg, init_base)) > 2.0:
					rotated = true
				var sep01 := absf(_ang_diff_deg(angs[0], angs[1]))
				var sep12 := absf(_ang_diff_deg(angs[1], angs[2]))
				var sep02 := absf(_ang_diff_deg(angs[0], angs[2]))
				var off0 := _ang_diff_deg(base_deg, angs[0])
				var off1 := _ang_diff_deg(base_deg, angs[1])
				var off2 := _ang_diff_deg(base_deg, angs[2])
				if absf(sep01 - 39.0) > 0.6 or absf(sep12 - 39.0) > 0.6 or absf(sep02 - 78.0) > 0.8 \
						or absf(off0 + 39.0) > 0.6 or absf(off1) > 0.6 or absf(off2 - 39.0) > 0.6:
					offsets_ok = false
					sample_detail = "tick=%d base=%.1f angs=%s offs=[%.1f,%.1f,%.1f]" % [tick, base_deg, str(angs), off0, off1, off2]
				if not _visual_matches_damage(boss):
					visual_ok = false
		t.check(offsets_ok, "RC2-A 01 (%s p%d): sweep preserves -39/0/+39 deg offsets after 1,5,10,60 ticks (no accumulation)" % [gid, ph], sample_detail)
		t.check(rotated, "RC2-A 01 (%s p%d): tracking rotates entire fan toward moving player" % [gid, ph])
		t.check(visual_ok, "RC2-A 01 (%s p%d): visual telegraph matches damage geometry on all 3 prongs" % [gid, ph])

	# Hit detection matches rotated outer prong direction (not collapsed center)
	var prong0: Dictionary = boss.attack.shapes[0].shape
	var prong1: Dictionary = boss.attack.shapes[1].shape
	var prong0_dir: Vector2 = prong0.dir
	var hit_pt: Vector2 = Vector2(prong0.c) + prong0_dir * (float(prong0.r) * 0.6)
	var gap_pt: Vector2 = Vector2(prong0.c) + prong0_dir.rotated(deg_to_rad(19.5)) * (float(prong0.r) * 0.6)
	t.check(GuardianAttacks4W.contains(prong0, hit_pt) and not GuardianAttacks4W.contains(prong1, hit_pt)
		and not GuardianAttacks4W.contains(prong0, gap_pt) and not GuardianAttacks4W.contains(prong1, gap_pt),
		"RC2-A 01 (%s): outer prong hit test is distinct from center prong and leaves safe gap" % gid)

	# Pause freezes tracking
	var dir_before: Vector2 = boss.attack.dir
	var angs_before := _shape_angles_deg(boss)
	player.reset_to(bpos + Vector3(-3.0, 0.0, -1.0))
	sc.phase4j_ui.open_panel("inventory")
	await t.physics_frames(15)
	t.check(dir_before.distance_to(boss.attack.dir) < 1e-5 and angs_before == _shape_angles_deg(boss),
		"RC2-A 01 (%s): modal pause freezes sweep tracking" % gid)
	sc.phase4j_ui.close()

	# Retreat removes danger zones
	boss._enter_state(GuardianBoss.BossState.RESETTING)
	await t.physics_frames(2)
	t.check(boss.danger_zones().is_empty(), "RC2-A 01 (%s): retreat clears sweep danger zones" % gid)

	# Death clears danger zones
	player.reset_to(bpos + Vector3(0.0, 0.0, 2.5))
	boss._enter_state(GuardianBoss.BossState.COMBAT)
	boss._make_attack(aid)
	boss._enter_state(GuardianBoss.BossState.TELEGRAPH)
	await t.physics_frames(2)
	t.check(boss.danger_zones().size() == 3, "RC2-A 01 (%s): 3 danger zones active before defeat" % gid)
	boss._enter_state(GuardianBoss.BossState.DEFEATED)
	await t.physics_frames(2)
	t.check(boss.danger_zones().is_empty(), "RC2-A 01 (%s): death clears sweep danger zones" % gid)

	# Reload cleans active attack state and danger zones
	sc.save_game("rc2a_sweep_reload")
	player.reset_to(bpos + Vector3(0.0, 0.0, 2.5))
	boss._enter_state(GuardianBoss.BossState.COMBAT)
	boss._make_attack(aid)
	boss._enter_state(GuardianBoss.BossState.TELEGRAPH)
	await t.physics_frames(2)
	t.check(boss.danger_zones().size() == 3, "RC2-A 01 (%s): active telegraph before reload has 3 zones" % gid)
	t.check(sc.load_game() == SaveService.Status.OK, "RC2-A 01 (%s): reload succeeds" % gid)
	await t.physics_frames(4)
	var boss_after: GuardianBoss = sc.guardian_ctl.bosses.get(gid)
	t.check(is_instance_valid(boss_after) and boss_after.danger_zones().is_empty() and boss_after.attack.is_empty(),
		"RC2-A 01 (%s): reload cleans active attack state and danger zones" % gid)
	sc.state.uw.diving = false
	player.diving = false


func _test_standard_sweeps() -> void:
	var sc := await _boot("space")
	await _verify_sweep_boss(sc, "kryolith", "resonance_beam", false)
	await _verify_sweep_boss(sc, "neravoss", "current_surge", true)
	await _free_scene(sc)


func _test_legacy_single_beam() -> void:
	var sc := await _boot("legacy")
	var player := sc.player
	var k_arena: Dictionary = sc.guardian_ctl.arena_for("kryolith")
	player.reset_to((k_arena.home as Vector3) + Vector3(0.0, 0.0, 2.5))
	await t.physics_frames(20)
	var kryo: GuardianBoss = sc.guardian_ctl.bosses.get("kryolith")
	t.check(is_instance_valid(kryo), "RC2-A 01 (Legacy): Kryolith boss instance exists")
	if is_instance_valid(kryo):
		var c := kryo.arena_rect.get_center()
		kryo.global_position = Vector3(c.x, 0.0, c.y)
		player.reset_to(Vector3(c.x, 0.0, c.y + 3.0))
		await t.physics_frames(2)
		kryo._enter_state(GuardianBoss.BossState.COMBAT)
		kryo._make_attack("resonance_beam")
		kryo._enter_state(GuardianBoss.BossState.TELEGRAPH)
		t.check(kryo.attack.shapes.size() == 1 and String(kryo.attack.shapes[0].shape.type) == "rect",
			"RC2-A 01 (Legacy): Kryolith resonance_beam stays single-beam rect")
		player.reset_to(Vector3(c.x + 3.0, 0.0, c.y + 1.0))
		await t.physics_frames(6)
		t.check(_visual_matches_damage(kryo), "RC2-A 01 (Legacy): single-beam visual matches damage during tracking")
		kryo._enter_state(GuardianBoss.BossState.RESETTING)
	await _free_scene(sc)
