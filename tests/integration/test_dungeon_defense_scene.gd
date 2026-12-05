extends "res://tests/integration/test_forest_landing.gd"
## Phase 4O dungeons, enemies and base defense in the main scene (F5), real physics, sim input:
## gates discovered by walking up, E enters the instanced zone (surface systems off), closed
## doors block, mirrors turn with E until the beam passes, fight-room enemy telegraphs and is
## shot down, pressure plates by walking on them, reward chest once, save + reload inside,
## leave through the portal, death inside, Silent Archive sealed; defense buildings drawn from
## outpost modules, a raid spawns raiders that turrets shoot (power + ammo + LOS), raid won,
## mid-raid reload, Ashen patrol streaming, Build Mode "defense" category.

const DG_SAVE := "user://test_saves/dungeon_it.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = DG_SAVE
	scene.saver = SaveService.new(DG_SAVE)
	scene.saver.delete_save()
	scene.enemy.ai_enabled = false
	await _gates()
	await _enter_and_doors()
	await _light_puzzle()
	await _fight_room()
	await _pressure_and_reward()
	await _save_reload_inside()
	await _leave_and_death()
	await _archive_sealed()
	await _defense_buildings()
	await _raid()
	await _patrols()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func D() -> DungeonController:
	return scene.dungeon_ctl


func _tp(p: Vector3, frames := 8) -> void:
	player.reset_to(p)
	if p.y > -10.0:
		scene.frontier_ctl.ensure_floor_for(p)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(frames)


func _use_at(p: Vector3) -> void:
	await _tp(p, 4)
	scene._update_interaction()
	await _press(&"interact")
	await t.physics_frames(2)


func _gates() -> void:
	var root := scene.get_node_or_null("Level/DungeonGates")
	t.check(root != null and root.get_child_count() == 4, "Level/DungeonGates holds 4 gates")
	t.check(not (root.get_node("Gate_sanctuary_lost_roots") as Node3D).visible, "gates far from the ship are not shown")
	await _tp(Vector3(40.0, 0.0, 21.0), 6)
	t.check((root.get_node("Gate_sanctuary_lost_roots") as Node3D).visible, "the Sanctuary gate shows nearby")
	t.check(state.dungeons.is_discovered("sanctuary_lost_roots"), "walking up to the gate discovers the site")
	await _tp(Vector3(40.0, 0.0, 27.4), 4)
	scene._update_interaction()
	t.check(scene._prompt_text().contains("Enter Sanctuary of Lost Roots"), "gate prompt (%s)" % scene._prompt_text())


func _enter_and_doors() -> void:
	await _press(&"interact")
	await t.physics_frames(6)
	t.check(state.in_dungeon() and state.dungeons.inside == "sanctuary_lost_roots", "E at the gate enters the dungeon")
	var o := state.dungeons.origin("sanctuary_lost_roots")
	await t.physics_frames(10)
	t.check(absf(player.global_position.y - o.y) < 0.4 and player.is_on_floor(), "explorer stands on the zone floor (y %.2f)" % player.global_position.y)
	t.check(scene.get_node_or_null("DungeonCtl/Dungeon_sanctuary_lost_roots") != null, "zone built")
	t.check(not scene.frontier_ctl.chunks_root.visible and not scene.settlement_ctl.is_active("verdari_grove"), "surface chunks and settlements off inside")
	t.check(player.layer_base_y == o.y, "floor base follows the zone (no fall reset)")
	await t.physics_frames(30)
	t.check(state.in_dungeon() and absf(player.global_position.y - o.y) < 0.4, "still inside after half a second (no void reset)")
	# Door after the light room is shut: walking east stalls at it.
	var c1 := D().room_center("sanctuary_lost_roots", 1)
	await _tp(c1 + Vector3(-3.0, 0.0, 0.0), 4)
	await _walk([c1 + Vector3(9.0, 0.0, 0.0)], 240)
	t.check(player.global_position.x < c1.x + 6.6, "a closed door blocks the way (x %.1f)" % (player.global_position.x - c1.x))
	# Room 0 -> room 1 is open (entry room solved).
	var c0 := D().room_center("sanctuary_lost_roots", 0)
	await _tp(c0 + Vector3(3.0, 0.0, 0.0), 4)
	var ok := await _walk([c1 + Vector3(-3.0, 0.0, 0.0)], 300)
	t.check(ok, "the entry room's door is open")


func _light_puzzle() -> void:
	var did := "sanctuary_lost_roots"
	var n := (state.dungeons.room(did, "r2").p as Array).size()
	var presses := 0
	for k in n:
		var m: Node3D = D().puzzle_nodes["r2|%d" % k]
		var spot := m.global_position + Vector3(0.0, 0.0, 0.8)
		var guard := 0
		while int(state.dungeons.room(did, "r2").p[k]) != state.dungeons.light_target(did, "r2", k) and guard < 4:
			await _use_at(spot)
			presses += 1
			guard += 1
	t.check(state.dungeons.is_solved(did, "r2"), "E on the mirrors solves the Hall of Light (%d presses)" % presses)
	var door: StaticBody3D = D().doors[1]
	t.check(not door.visible and (door.get_node("Shape") as CollisionShape3D).disabled, "the light room's door opens")
	t.check((D().beam_nodes.get("r2", []) as Array).size() == n + 1, "the beam runs emitter -> mirrors -> receiver")


func _fight_room() -> void:
	var did := "sanctuary_lost_roots"
	t.check(D().enemies.size() == 1, "one Ancient Defender in the Thorn Court")
	var e: Enemy4O = D().enemies[0].node
	player.hp = player.max_hp
	await _tp(e.global_position + Vector3(-1.2, 0.0, 0.0), 2)
	var saw_tele := false
	for i in 120:
		await t.physics_frame
		if e.state == Enemy4O.S.TELEGRAPH:
			saw_tele = true
			t.check(e.get_node("Telegraph").visible, "the attack is telegraphed on the floor")
			break
	t.check(saw_tele, "the defender winds up when the explorer is close")
	var hp0 := player.hp
	for i in 60:
		await t.physics_frame
	t.check(player.hp < hp0, "standing in the telegraph gets hit (%d -> %d)" % [hp0, player.hp])
	player.hp = player.max_hp
	e.paused = true
	# A real shot through the shot resolver.
	await _tp(e.global_position + Vector3(-4.0, 0.0, 0.0), 2)
	var ehp := e.hp
	player.sim_aim_point = e.aim_center()
	player.sim_shoot = true
	for i in 30:
		await t.physics_frame
		if e.hp < ehp:
			break
	player.sim_shoot = false
	t.check(e.hp < ehp, "a real shot damages the defender (%d -> %d)" % [ehp, e.hp])
	var credits0 := state.market.credits
	var guard := 0
	while e.is_alive() and guard < 200:
		e.apply_shot(3)
		await t.physics_frames(8)
		guard += 1
	await t.physics_frames(2)
	t.check(not e.is_alive() and state.dungeons.is_solved(did, "r3"), "defeating it solves the fight room")
	t.check(state.market.credits > credits0 and int(state.civ.kills.get("ancient_defender", 0)) == 1, "the kill pays credits and is counted")
	t.check(not (D().doors[2] as StaticBody3D).visible, "the fight door opens")


func _pressure_and_reward() -> void:
	var did := "sanctuary_lost_roots"
	var order: Array = state.dungeons.pressure_order(did, "r4")
	# A wrong first plate does nothing useful; then the glyph order.
	var wrong := int(order[1])
	var pw: Node3D = D().puzzle_nodes["r4|%d" % wrong]
	await _tp(Vector3(pw.global_position.x, player.global_position.y, pw.global_position.z) + Vector3(0, 0.0, 0), 4)
	t.check(int(state.dungeons.room(did, "r4").p[0]) == 0, "stepping on a plate out of order counts nothing")
	for k in order:
		var pl: Node3D = D().puzzle_nodes["r4|%d" % int(k)]
		var c3 := D().room_center(did, 3)
		await _tp(c3 + Vector3(0.0, 0.0, 3.8), 3)   # step off between plates
		await _tp(Vector3(pl.global_position.x, c3.y, pl.global_position.z), 4)
	t.check(state.dungeons.is_solved(did, "r4"), "walking the plates in glyph order solves the Seed Vault")
	var credits0 := state.market.credits
	var c4 := D().room_center(did, 4)
	await _use_at(c4 + Vector3(1.4, 0.0, 0.0))
	t.check(state.dungeons.is_cleared(did) and state.bag.count("sanctuary_seed") == 1 and state.market.credits >= credits0 + 60, "the chest pays out once and clears the dungeon")
	await _use_at(c4 + Vector3(1.4, 0.0, 0.0))
	t.check(state.bag.count("sanctuary_seed") == 1, "the empty chest gives nothing more")


func _save_reload_inside() -> void:
	var did := "sanctuary_lost_roots"
	var c2 := D().room_center(did, 2)
	await _tp(c2 + Vector3(1.0, 0.0, 1.0), 6)
	var at := player.global_position
	await _press(&"save_game")
	await t.physics_frames(4)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(DG_SAVE))
	t.check(saved is Dictionary and saved.has("dungeons_4o") and String(saved.dungeons_4o.inside) == did and saved.has("defense_4o"), "K writes dungeons_4o (inside) and defense_4o")
	scene.load_game()
	await t.physics_frames(10)
	state = scene.state
	t.check(state.in_dungeon() and D().zone_id == did, "reload inside rebuilds the zone")
	t.check(player.global_position.distance_to(at) < 0.6, "reload keeps the explorer's spot in the dungeon")
	t.check(state.dungeons.is_cleared(did) and D().enemies.is_empty(), "reload keeps rooms solved and kills dead (no respawn)", "cleared %s enemies %d" % [state.dungeons.is_cleared(did), D().enemies.size()])
	t.check(scene.get_node("DungeonCtl").get_child_count() == 1, "no duplicate zones after reload")


func _leave_and_death() -> void:
	var did := "sanctuary_lost_roots"
	var c0 := D().room_center(did, 0)
	await _use_at(c0 + Vector3(-6.0 + 1.4, 0.0, 0.0))
	await t.physics_frames(4)
	t.check(not state.in_dungeon() and player.global_position.y > -1.0 and absf(player.global_position.z - 28.2) < 0.6, "the portal returns the explorer to the gate")
	t.check(scene.frontier_ctl.chunks_root.visible and player.layer_base_y == 0.0, "surface systems back on outside")
	# Death inside the Broken Foundry: revive at the Clone Bay, Beacon at the gate.
	await _tp(Vector3(74.0, 0.0, -15.6), 6)
	await _use_at(Vector3(74.0, 0.0, -17.1))
	t.check(state.dungeons.inside == "broken_foundry", "entered the Broken Foundry")
	state.bag.add("ore_cyan", 2)
	player.take_hit(999, player.global_position)
	await t.physics_frames(120)
	t.check(not state.in_dungeon() and D().zone_id == "", "death inside leaves the dungeon")
	t.check(player.global_position.y > -1.0, "revived on the surface (y %.1f)" % player.global_position.y)
	t.check(state.beacon != null and Vector2((state.beacon.position as Vector3).x - 74.0, (state.beacon.position as Vector3).z + 15.8).length() < 1.0,
		"the Beacon falls at the Foundry gate", str(state.beacon.position if state.beacon != null else null))
	player.hp = player.max_hp
	scene.dying = false
	player.movement_locked = false


func _archive_sealed() -> void:
	await _tp(Vector3(98.5, 0.0, 9.5), 6)
	await _use_at(Vector3(98.5, 0.0, 12.9))
	t.check(not state.in_dungeon() and scene.hud.toast_text().contains("Sealed"), "Silent Archive refuses entry before its quest (%s)" % scene.hud.toast_text())


func _defense_buildings() -> void:
	var cats: Array = scene.outpost_ctl.categories()
	t.check(cats.has("defense"), "Build Mode has a Defense category")
	var order: Array = scene.outpost_ctl.full_module_order()
	t.check(order.has("defense_turret") and order.has("defense_beacon"), "defense buildings are in the surface Build Mode order")
	var op: OutpostState = state.outpost
	for row in [["defense_turret", Vector3(6.0, 0.0, 12.0)], ["power_unit", Vector3(7.5, 0.0, 13.0)], ["defense_wall", Vector3(4.0, 0.0, 10.5)], ["defense_spike_trap", Vector3(9.0, 0.0, 12.0)]]:
		var sid := "s%d" % op.next_id
		op.next_id += 1
		op.structures[sid] = op._make_structure(sid, String(row[0]), row[1], 0.0)
	state.defense.sync_structures()
	for sid in op.structures:
		if String(op.structures[sid].module_id) == "power_unit":
			op.structures[sid].power_ms = 170000
	await t.physics_frames(4)
	t.check(scene.defense_ctl.nodes.size() == 3, "DefenseController draws the 3 defense buildings (%d)" % scene.defense_ctl.nodes.size())
	var tur_sid := ""
	for sid in state.defense.defense_sids():
		if String(op.structures[sid].module_id) == "defense_turret":
			tur_sid = sid
	var tn: Node3D = scene.defense_ctl.nodes[tur_sid].root
	t.check((tn.get_node("Body") as StaticBody3D).collision_layer == 1, "defense buildings have world colliders")
	await _tp(tn.global_position + Vector3(-1.3, 0.0, 0.0), 4)
	scene._update_interaction()
	t.check(scene._prompt_text().contains("Pulse Turret"), "E prompt on the turret (%s)" % scene._prompt_text())
	state.bag.add("turret_ammo", 3)
	await _press(&"interact")
	t.check(state.defense.ammo_of(tur_sid) == 40, "E loads ammo packs into the turret (%d)" % state.defense.ammo_of(tur_sid))


func _raid() -> void:
	var dfs: DefenseState = state.defense
	t.check(dfs.start_raid() and dfs.phase() == "WARNING", "raid warning")
	await t.physics_frames(2)
	t.check(scene.hud.toast_text().contains("RAID"), "warning toast (%s)" % scene.hud.toast_text())
	dfs.raid.ms = 1
	await t.physics_frames(4)
	t.check(dfs.phase() == "APPROACH" and scene.defense_ctl.raiders.size() == 2, "approach: 2 raiders spawned (%d)" % scene.defense_ctl.raiders.size())
	await _tp(Vector3(-2.0, 0.0, 14.0), 2)
	var shots0: int = scene.defense_ctl.shots_fired
	for i in 900:
		await t.physics_frame
		if scene.defense_ctl.shots_fired > shots0 + 1:
			break
	t.check(scene.defense_ctl.shots_fired > shots0, "the powered turret fires at raiders in sight (%d shots)" % (scene.defense_ctl.shots_fired - shots0))
	# Mid-raid save + reload restores the raid.
	await _press(&"save_game")
	await t.physics_frames(2)
	var phase0 := dfs.phase()
	var alive0 := dfs.raiders_alive()
	scene.load_game()
	await t.physics_frames(6)
	state = scene.state
	dfs = state.defense
	t.check(dfs.phase() == phase0 and dfs.raiders_alive() == alive0, "reload mid-raid keeps phase and raiders (%s/%d)" % [dfs.phase(), dfs.raiders_alive()])
	t.check(scene.defense_ctl.raiders.size() == alive0, "raiders respawn once after reload (%d)" % scene.defense_ctl.raiders.size())
	for e in scene.defense_ctl.raiders.values():
		var guard := 0
		while is_instance_valid(e) and (e as Enemy4O).is_alive() and guard < 60:
			(e as Enemy4O).apply_shot(5)
			guard += 1
	await t.physics_frames(30)
	t.check(dfs.history.size() == 1 and String(dfs.history[0].result) == "won", "every raider down: raid won", str(dfs.history))
	t.check(dfs.phase() == "RETREAT" or dfs.phase() == "RECOVERY", "won -> retreat (%s)" % dfs.phase())


func _patrols() -> void:
	var dc: DefenseController = scene.defense_ctl
	state.civ.settlements.erase("ashen_outpost")
	await _tp(Vector3(62.0, 0.0, 14.0), 6)
	t.check(dc.patrol_nodes.is_empty(), "no Ashen patrol before the Ashen outpost is found")
	state.civ.discover("ashen_outpost")
	await _tp(Vector3(62.0, 0.0, 15.0), 6)
	t.check(dc.patrol_nodes.has("burnt_road|0") and dc.patrol_nodes.has("burnt_road|1"), "the Burnt Road patrol streams in nearby")
	await _tp(Vector3(8.0, 0.0, 8.0), 6)
	t.check(not dc.patrol_nodes.has("burnt_road|0"), "and streams out when far")
