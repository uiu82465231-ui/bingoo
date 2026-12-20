extends SceneTree
## Phase 4W-05B AETHRON legitimate-fight attempt (diagnostic tool, not a suite). Run:
##   godot --headless --path . --fixed-fps 60 -s res://tools/qa/aethron_fight_4w05b.gd -- [weapon=<id>] [armor=<rid>]
## Production input only during the fight: WASD (world axes) and Dash through Input.action_press, RMB lock through
## click_orders.lock_target, held `shoot`. No HP edit, no boss HP edit, no debug kill, no cooldown reset, no teleport mid-fight.
## FIXTURES (before the fight, labelled): weapons owned / Guardian weapons crafted through the state; optional Guardian armour
## owned and selected; Advanced Air Filter granted (the L5 air hazard is not what is measured); travel to underground_l5
## through UndergroundController.travel_to_layer (skips the descent); explorer placed at the arena's south edge.
## The agent reacts in one physics frame (telegraph state read directly): a win shows the fight is possible, not that it is fair.

var scene: ForestLanding
var st: GameState1B
var out := {}
var weapon := "crystal_resonance_weapon"
var armor := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("weapon="):
			weapon = String(a).substr(7)
		if String(a).begins_with("armor="):
			armor = String(a).substr(6)
	create_timer(1200.0).timeout.connect(func() -> void:
		print("WATCHDOG")
		print("AETHRON_JSON ", JSON.stringify(out))
		quit(2))
	_run()


func _step(n := 1) -> void:
	for _i in n:
		await physics_frame


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "dash", "shoot"]:
		Input.action_release(a)


func _run() -> void:
	InputSetup.ensure_actions()
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/aethron_fight_4w05b.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	await _step(20)
	st = scene.state
	scene.enemy.ai_enabled = false
	for gid in ["vespara", "kryolith", "neravoss"]:
		st.guardian4r.attuned[gid] = true
	for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		st.s4s.owned_weapons[wid] = true
	for wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		st.guardian4r.crafted_tech[wid] = true
	st.s4s.equip_primary(weapon)
	if armor != "":
		st.guardian4r.crafted_tech[armor] = true
		st.guardian4r.select_guardian_equipment(armor)
	st.ug.grant_gear("advanced_air_filter")
	var tracker0 := _tracker()
	out = {"weapon": weapon, "armor": armor, "fixture": "weapons owned/crafted via state; armour selected; air filter; travel_to_layer(underground_l5); placed at arena south edge", "attempts": []}
	for attempt in 3:
		var r := await _attempt(attempt)
		out.attempts.append(r)
		print("  attempt ", attempt + 1, ": ", JSON.stringify(r))
		if bool(r.get("won", false)):
			break
	await _after(tracker0)
	print("AETHRON_JSON ", JSON.stringify(out))
	quit(0)


func _attempt(idx: int) -> Dictionary:
	var ok: bool = scene.ug_ctl.travel_to_layer("underground_l5")
	await _step(30)
	var b: AethronBoss = scene.ug_ctl.aethron
	if not ok or b == null or not is_instance_valid(b):
		return {"error": "travel or boss missing", "travel_ok": ok, "layer": st.ug.current_layer}
	var p := scene.player
	var rect: Rect2 = b.arena_rect
	var start := Vector3(rect.get_center().x, p.global_position.y, rect.end.y - 1.0)
	p.teleport_to(start)   # FIXTURE placement before the fight (south edge of the arena)
	await _step(20)
	var hp0 := p.hp
	var boss_hp0 := b.hp
	var frames := 0
	var side := 1.0
	var dashes := 0
	var tele_seen := 0
	var last_state := -1
	var hits_taken := 0
	var php := p.hp
	var tele_s := float(b.def.get("telegraph_s", 0.95))
	Input.action_press("shoot")
	while frames < 60 * 150 and not p.is_down and b.hp > 0.0:
		if not p.click_orders.has_locked_target() or p.click_orders.target != b:
			p.click_orders.lock_target(b)
		var bp := b.global_position
		var pp := p.global_position
		# stand off: 3.2 m to the side (outside the 2.2 m beam lane), 6 m south (outside the 4.8 m shockwave)
		if pp.x > rect.end.x - 1.2:
			side = -1.0
		elif pp.x < rect.position.x + 1.2:
			side = 1.0
		var goal := Vector3(clampf(bp.x + side * 3.2, rect.position.x + 0.8, rect.end.x - 0.8), pp.y, clampf(bp.z + 6.0, rect.position.y + 0.8, rect.end.y - 0.8))
		var dx := goal.x - pp.x
		var dz := goal.z - pp.z
		_hold("move_right", dx > 0.3)
		_hold("move_left", dx < -0.3)
		_hold("move_down", dz > 0.3)
		_hold("move_up", dz < -0.3)
		var bs := int(b._state)
		if bs != last_state and b.boss_state == GuardianBoss.BossState.TELEGRAPH:
			tele_seen += 1
		last_state = bs
		var dash_now: bool = b.boss_state == GuardianBoss.BossState.TELEGRAPH and b._state_t >= tele_s * (0.85 if b.phase == 3 else 1.0) - 0.10 and not p.dash.is_active()
		_hold("dash", dash_now)
		if dash_now:
			dashes += 1
		await physics_frame
		frames += 1
		if p.hp < php:
			hits_taken += php - p.hp
		php = p.hp
	_release_all()
	await _step(10)
	return {"attempt": idx + 1, "won": b.hp <= 0.0 or st.ug.aethron_defeated, "fight_s": snappedf(float(frames) / 60.0, 0.1), "player_hp": [hp0, p.hp],
		"died": p.is_down or scene.dying, "boss_hp": [boss_hp0, b.hp], "telegraphs": tele_seen, "dash_presses": dashes, "damage_taken": hits_taken,
		"phase_reached": b.phase, "layer_after": st.ug.current_layer}


func _after(tracker0: int) -> void:
	for _i in 300:
		if not scene.dying:
			break
		await _step(1)
	if not st.ug.aethron_defeated:
		out["claim"] = "not reached (AETHRON not defeated)"
		return
	await _step(20)
	var ped: Interactable = scene.ug_ctl.core_pedestal
	var c1: bool = ped != null and is_instance_valid(ped) and scene.ug_ctl.interact(ped)
	await _step(5)
	var cores := st.bag.count("ancient_technology_core")
	var second: Dictionary = st.ug.claim_aethron_core(st.bag, st.res4j)
	var saved := scene.save_game()
	scene.load_game()
	await _step(20)
	st = scene.state
	var tracker1 := _tracker()
	out["claim"] = {"claimed": c1, "cores_after_claim": cores, "second_claim_ok": bool(second.ok), "saved": saved,
		"after_reload": {"defeated": st.ug.aethron_defeated, "claimed": st.ug.aethron_core_claimed, "cores": st.bag.count("ancient_technology_core")},
		"planetary_guardian_tracker": [tracker0, tracker1]}


func _tracker() -> int:
	var n := 0
	for gid in GuardianState.GUARDIAN_IDS:
		if st.guardians.is_defeated(gid):
			n += 1
	return n
