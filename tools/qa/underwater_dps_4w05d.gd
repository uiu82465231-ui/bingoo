extends SceneTree
## Phase 4W-05D D4 sustained underwater DPS measurement (diagnostic tool, not a suite). Run:
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/underwater_dps_4w05d.gd -- [window_s=60] [dist=5.0] [repeats=2]
## Matching conditions for every weapon: same Neravoss target (AI off, durable HP pool), same distance, same window, held real `shoot`
## (Input.action_press), RMB lock through click_orders.lock_target, PlayerController.fire_at -> SandboxState4S.effective_damage.
## Reported SEPARATELY per run: duration, total damage, shots fired (shot_fired signal), hits (frames in which the target lost HP),
## damage per hit (each distinct value + mean), Venom/DoT total, and breath refills.
## FIXTURES (labelled): weapons owned / Guardian weapons crafted through the state; Neravoss AI off + 1e9 HP; oxygen restored to 100 when it
## falls under 12 % (a surfacing at zero time cost: this is the "oxygen constraint" being removed, counted in `refills`); explorer HP kept full.

const WEAPONS := ["pulse_rifle", "tidal_pulse_weapon"]
var scene: ForestLanding
var st: GameState1B
var shots := 0
var window_s := 60
var dist := 5.0
var repeats := 2


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("window_s="):
			window_s = int(String(a).substr(9))
		if String(a).begins_with("dist="):
			dist = float(String(a).substr(5))
		if String(a).begins_with("repeats="):
			repeats = int(String(a).substr(8))
	create_timer(1500.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame


func _on_shot(_r: Dictionary) -> void:
	shots += 1


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/underwater_dps_4w05d.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	st = scene.state
	scene.enemy.ai_enabled = false
	scene.player.shot_fired.connect(_on_shot)
	for gid in ["vespara", "kryolith", "neravoss"]:
		st.guardian4r.attuned[gid] = true
	for wid in ["pulse_rifle", "tidal_pulse_weapon"]:
		st.s4s.owned_weapons[wid] = true
	st.guardian4r.crafted_tech["tidal_pulse_weapon"] = true
	var p := scene.player
	var nhome: Vector3 = GuardianController.ARENAS["neravoss"].home
	st.uw.enter_dive(nhome + Vector3(4.0, 0.0, 0.0))
	p.diving = true
	var nb: GuardianBoss = null
	for _attempt in 4:
		p.reset_to(nhome + Vector3(4.0, 0.1, 0.0))
		await _step(30)
		scene.guardian_ctl.apply_world()
		await _step(20)
		nb = scene.guardian_ctl.bosses.get("neravoss")
		if nb != null:
			break
	if nb == null:
		print("MEASURE_JSON ", JSON.stringify({"error": "Neravoss did not spawn"}))
		quit(1)
		return
	var results := []
	for rep in repeats:
		for wid in WEAPONS:
			results.append(await _window(wid, nb, rep))
	var summary := {"window_s": window_s, "distance_m": dist, "fixture": "Neravoss AI off, 1e9 HP; O2 refilled <12%; HP full; weapons via state", "runs": results}
	print("MEASURE_JSON ", JSON.stringify(summary))
	quit(0)


func _window(wid: String, nb: GuardianBoss, rep: int) -> Dictionary:
	var p := scene.player
	st.s4s.equip_primary(wid)
	var nhome: Vector3 = GuardianController.ARENAS["neravoss"].home
	st.uw.enter_dive(nhome + Vector3(4.0, 0.0, 0.0))
	st.uw.oxygen = 100.0
	p.diving = true
	nb = scene.guardian_ctl.bosses.get("neravoss")
	nb.ai_enabled = false
	nb.max_hp = 1.0e9
	nb.hp = 1.0e9
	nb.clear_dot()
	nb.dot_damage_total = 0.0
	nb.weak_point_open = false
	p.teleport_to(nb.global_position + Vector3(dist, 0.1, 0.0))
	await _step(6)
	p.click_orders.lock_target(nb)
	Input.action_press("shoot")
	await _step(10)   # warm-up: aim settles before the window opens
	shots = 0
	var frames := window_s * 60
	var hp0 := nb.hp
	var hp_prev := nb.hp
	var hits := 0
	var per_hit := {}
	var refills := 0
	var dive_frames := 0
	for _f in frames:
		await physics_frame
		if st.uw.oxygen < 12.0:
			st.uw.oxygen = 100.0
			refills += 1
		p.hp = p.max_hp
		st.hp = st.effective_max_hp()
		if p.diving:
			dive_frames += 1
		var d := hp_prev - nb.hp
		if d > 0.0:
			hits += 1
			var k := str(snappedf(d, 0.01))
			per_hit[k] = int(per_hit.get(k, 0)) + 1
		hp_prev = nb.hp
	Input.action_release("shoot")
	await _step(4)
	var total := hp0 - nb.hp
	var r := {"weapon": wid, "rep": rep + 1, "duration_s": snappedf(float(frames) / 60.0, 0.01), "total_damage": snappedf(total, 0.01), "shots_fired": shots, "hits": hits,
		"damage_per_hit_mean": snappedf(total / maxf(1.0, float(hits)), 0.001), "damage_per_hit_values": per_hit, "dot_total": nb.dot_damage_total,
		"dps": snappedf(total / (float(frames) / 60.0), 0.01), "hit_rate": snappedf(float(hits) / maxf(1.0, float(shots)), 0.001),
		"interval_s": st.s4s.weapon_interval_s(wid), "shots_per_s": snappedf(float(shots) / (float(frames) / 60.0), 0.001),
		"o2_refills": refills, "diving_frames": dive_frames, "frames": frames,
		"effective_damage_uw_5m": st.s4s.effective_damage(wid, dist, false, true), "effective_damage_land_5m": st.s4s.effective_damage(wid, dist, false, false)}
	print("  ", JSON.stringify(r))
	return r
