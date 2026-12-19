extends "res://tests/integration/test_forest_landing.gd"
## Sprint 1 Integration Suite:
##   1. Minecraft-Style Title Screen (Continue, New World with Difficulty/Seed, Settings, Quit) + Random Safe Spawn
##   2. World-Wide Ore & Solid Prop Collisions (Landing, SporeMoon, Quarry, Highlands, Frontier, Cave, HarvestNodes)
##   3. Zero Floating Trees & Grounded Props (Landing + Frontier + Study B)
##   4. Universal Camera-to-Player Occlusion Fade (ForestProp, raw Sprite3D, MeshInstance3D, solid colliders preserved)


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	SaveService.new(SAVE).delete_save()
	await _boot()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	scene.state.exp4q.skip_opening()
	await _test_title_screen_and_safe_spawn()
	await _test_all_ores_and_props_collide()
	await _test_zero_floating_trees_and_props()
	await _test_universal_occlusion_fade()
	scene.get_viewport().size = Vector2i(1280, 720)
	scene.queue_free()
	await t.process_frame
	SaveService.new(SAVE).delete_save()


func _hit_layer1(pos: Vector3, r := 0.14) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	q.shape = sh
	q.collision_mask = 1
	q.collide_with_areas = false
	q.transform = Transform3D(Basis.IDENTITY, pos)
	return not scene.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _walk_into_point(target: Vector3, from_dir: Vector3, frames := 120) -> float:
	var start := Vector3(target.x, player.global_position.y, target.z) + from_dir.normalized() * 2.4
	var prev_sim := player.use_sim_input
	player.use_sim_input = true
	player.sim_move = Vector2.ZERO
	player.reset_to(start)
	scene.camera_rig.snap_to_target()
	await t.physics_frames(5)
	var best := 99.0
	var cam := scene.camera_rig.camera
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for _i in frames:
		var dir := target - player.global_position
		dir.y = 0.0
		var dist := dir.length()
		best = minf(best, dist)
		if dist < 0.05:
			break
		dir = dir / dist
		player.sim_move = Vector2(dir.dot(right), -dir.dot(fwd))
		await t.physics_frame
	player.sim_move = Vector2.ZERO
	player.use_sim_input = prev_sim
	return best


# --- 1. Title Screen & Random Safe Spawn ---------------------------------------------------------------

func _test_title_screen_and_safe_spawn() -> void:
	t.check(scene.title_screen != null and not scene.title_screen.is_open, "T1: headless boot does not block gameplay with Title Screen")

	# Open Title Screen explicitly and verify Canopy B styling, pause, focus, and responsive fit
	scene.title_screen.open("main")
	await t.process_frame
	t.check(scene.title_screen.is_open and scene.explicit_pause(), "T1: Title Screen opens and pauses simulation")
	t.check(scene.title_screen.focus_root() != null and UiFocus.count_focusable(scene.title_screen.focus_root()) >= 3, "T1: Title Screen has keyboard-focusable buttons")
	var btn_cont := scene.title_screen._card.find_child("Btn_title_continue", true, false) as Button
	var btn_quit := scene.title_screen._card.find_child("Btn_title_quit", true, false) as Button
	t.check(btn_cont != null and btn_cont.disabled, "T1: Continue button is disabled when no SaveV3 exists")
	t.check(btn_quit != null, "T1: Quit button present on desktop")

	for res in [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		scene.get_viewport().size = res
		await t.process_frame
		var vr := scene.get_viewport().get_visible_rect()
		t.check(vr.grow(1.0).encloses(scene.title_screen._card.get_global_rect()), "T1: Title Screen fits %dx%d" % [res.x, res.y])
	scene.get_viewport().size = Vector2i(1280, 720)
	await t.process_frame

	# Settings directly from Title Screen (Graphics + 8-bus Audio + Difficulty)
	scene.title_screen.open("settings")
	await t.process_frame
	var bgfx := scene.title_screen._card.find_child("Title_set_gfx", true, false) as Button
	t.check(bgfx != null, "T1: Settings screen reachable from Title Screen")
	var pre_before := scene.title_screen.settings.graphics_preset
	bgfx.pressed.emit()
	await t.process_frame
	t.check(scene.title_screen.settings.graphics_preset != pre_before, "T1: Graphics preset cycles from Title Screen Settings")
	var bus_btns := 0
	for bus in AudioBuses4V.BUSES:
		var bu := scene.title_screen._card.find_child("Title_vol_%s_up" % bus.to_lower(), true, false) as Button
		if bu != null:
			bus_btns += 1
	t.check(bus_btns == 8, "T1: all 8 audio buses exposed in Title Screen Settings (%d)" % bus_btns)
	t.check(scene.title_screen.escape_layer() and scene.title_screen.screen == "main", "T1: Esc from Title Settings steps back to main")
	t.check(not scene.title_screen.escape_layer() and scene.title_screen.is_open, "T1: Esc on Title main does not drop into unstarted world")

	# Quit hook test
	var quit_flag := [false]
	scene.title_screen.quit_handler = func() -> void: quit_flag[0] = true
	scene.title_screen.quit_game()
	t.check(quit_flag[0] and scene.title_screen.quit_requested, "T1: Quit button triggers clean quit handler")
	scene.title_screen.quit_handler = Callable()

	# New World with seed + difficulty & Random Safe Spawn checks
	scene.title_screen.open("new_world")
	await t.process_frame
	scene.title_screen.ng_difficulty = "explorer"
	scene.title_screen.ng_seed_text = "STARLIT-99"
	scene.title_screen.ng_world_name = "Canopy Alpha"
	var p_a := scene.title_screen.start_new_world()
	await t.physics_frames(4)
	t.check(not scene.title_screen.is_open and not scene.explicit_pause(), "T1: Launching New World closes Title Screen and unpauses")
	t.check(scene.state.p2.difficulty == "explorer" and scene.state.exp4q.world_seed == SafeSpawn.parse_seed("STARLIT-99"), "T1: Difficulty and seed stored in SaveV3 state")

	# Reproducible by seed
	var p_b := scene.start_new_world("standard", "STARLIT-99", "Canopy Alpha", true)
	t.check(p_a.distance_to(p_b) < 0.01, "T1: Same seed reproduces exact same safe spawn (%s == %s)" % [str(p_a), str(p_b)])

	# Blank seed generates valid random seed and spawn
	var p_rand := scene.start_new_world("hardcore", "", "Randomia", true)
	t.check(scene.state.exp4q.world_seed > 0 and scene.state.p2.difficulty == "hardcore", "T1: Blank seed generates positive random seed and applies Hardcore mode")
	t.check(SafeSpawn.is_geometrically_safe(Vector2(p_rand.x, p_rand.z)), "T1: Random spawn %s is in geometrically safe clearing" % str(p_rand))

	# Verify 15 diverse seeds all produce dry, unobstructed >= 2.0 m clearance spawns
	var distinct := {}
	var bad_spawns := 0
	var thorns := scene.get_tree().get_nodes_in_group("thorns")
	var space := scene.get_world_3d().direct_space_state
	for s_in in ["101", "202", "303", "404", "505", "606", "707", "808", "909", "1010", "ALPHA", "BETA", "GAMMA", "OMEGA", "4201"]:
		var sv := SafeSpawn.parse_seed(s_in)
		var sp := SafeSpawn.pick_safe_spawn(sv, scene.get_world_3d(), thorns, [])
		distinct["%.1f,%.1f" % [sp.x, sp.z]] = true
		var ray := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 3.0, 0), sp + Vector3(0, -1.5, 0), 1)
		var hit := space.intersect_ray(ray)
		var q := PhysicsShapeQueryParameters3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.98
		cyl.height = 1.5
		q.shape = cyl
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, sp + Vector3(0, 0.9, 0))
		var clear := space.intersect_shape(q, 1).is_empty()
		var wet := not is_nan(player.water_float_y(sp))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.8 or absf(sp.y) > 0.15 or not clear or wet:
			bad_spawns += 1
	t.check(bad_spawns == 0 and distinct.size() >= 6, "T1: 15 seeded spawns all on dry solid ground with >=2m clearance (%d distinct, %d bad)" % [distinct.size(), bad_spawns])

	# Save & Continue from Title Screen restores exact saved coordinate + seed
	var saved_pos := Vector3(1.5, 0.0, 9.2)
	player.reset_to(saved_pos)
	scene.last_safe_position = saved_pos
	scene.save_game("manual", true)
	var expected_seed := scene.state.exp4q.world_seed
	scene.title_screen.open("main")
	await t.process_frame
	var btn_cont2 := scene.title_screen._card.find_child("Btn_title_continue", true, false) as Button
	t.check(btn_cont2 != null and not btn_cont2.disabled, "T1: Continue button enabled once SaveV3 exists")
	t.check(scene.title_screen.continue_save() and not scene.title_screen.is_open, "T1: Continue loads SaveV3 and closes Title Screen")
	t.check(player.global_position.distance_to(saved_pos) < 0.25 and scene.state.exp4q.world_seed == expected_seed, "T1: Continue restored exact saved position and world seed")
	state = scene.state


# --- 2. All Ores & Solid Props Collide -----------------------------------------------------------------

func _test_all_ores_and_props_collide() -> void:
	if scene.title_screen.is_open:
		scene.title_screen.close()
	# Audit all landing + SporeMoon OreNodes
	var ore_nodes := scene.get_tree().get_nodes_in_group("ore_nodes")
	t.check(ore_nodes.size() >= 8, "T2: scene has >= 8 OreNodes (%d)" % ore_nodes.size())
	var ore_missing := 0
	for n in ore_nodes:
		var ore := n as OreNode
		var b := ore.get_node_or_null("Body") as StaticBody3D
		if b == null or b.collision_layer != 1 or b.get_child_count() == 0:
			ore_missing += 1
	t.check(ore_missing == 0, "T2: every OreNode has an active Layer-1 Body (%d missing)" % ore_missing)

	# Physically walk into cyan and violet OreNodes
	for oid in ["cyan_landing_a", "violet_field_a"]:
		var ore := scene.get_node("Level/Ores/" + oid) as OreNode
		var best := await _walk_into_point(ore.global_position + Vector3(0, 0, -0.1), Vector3(1, 0, 0))
		t.check(best >= 0.65 and best < 1.8, "T2: explorer cannot walk through %s (closest %.2f m)" % [oid, best])

	# Verify [E] interact reach still works on cyan_landing_a
	var cyan := scene.get_node("Level/Ores/cyan_landing_a") as OreNode
	player.reset_to(cyan.global_position + Vector3(0.95, 0.0, 0.0))
	player.use_sim_aim = true
	player.sim_aim_point = cyan.global_position + Vector3(0, 0.5, 0)
	await t.physics_frames(4)
	t.check(cyan.can_use_from(player.global_position, player.aim_dir), "T2: [E] interact reach & LOS preserved on cyan_landing_a")
	player.use_sim_aim = false

	# Check streamed chunk scenes: quarry_pit, quarry_hollow, crystal_highlands
	for cf in ["quarry_pit", "quarry_hollow"]:
		var ch := (load("res://scenes/world/%s.tscn" % cf) as PackedScene).instantiate()
		scene.add_child(ch)
		await t.physics_frames(2)
		for o in ch.find_children("*", "OreNode", true, false):
			var b := o.get_node_or_null("Body") as StaticBody3D
			t.check(b != null and b.collision_layer == 1, "T2: %s/%s has Layer-1 collider" % [cf, o.name])
		ch.free()
	var ch_hi := (load("res://scenes/world/crystal_highlands.tscn") as PackedScene).instantiate()
	scene.add_child(ch_hi)
	await t.physics_frames(2)
	var hi_ores := 0
	for fp in ch_hi.find_children("*", "ForestProp", true, false):
		var fn: String = fp.custom_texture.resource_path.get_file() if fp.custom_texture else ""
		if fn.begins_with("ore_cyan"):
			hi_ores += 1
			t.check(_hit_layer1(fp.global_position + Vector3(0, 0.5, 0)), "T2: crystal_highlands ore prop %s has Layer-1 body" % fp.name)
	t.check(hi_ores >= 2, "T2: crystal_highlands ore props audited (%d)" % hi_ores)
	ch_hi.free()

	# Check Frontier chunks ores + walk into a Frontier ore (stand in Frontier so tick() keeps chunks loaded!)
	player.reset_to(Vector3(72.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(Vector3(40.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(Vector3(72.0, 0.0, 5.0))
	await t.physics_frames(4)
	var f_ores := 0
	var f_ore_node: Node3D = null
	for k: String in scene.frontier_ctl.resident.keys():
		var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
		if rec.is_empty():
			continue
		var rnode := rec.root as Node3D
		for nd in (rec.spec.nodes as Array):
			if String(nd.kind) == "frontier_ore":
				f_ores += 1
				var nroot := rnode.get_node_or_null(String(nd.id)) as Node3D
				var ob := nroot.get_node_or_null("OreSolid") as StaticBody3D if nroot != null else null
				t.check(ob != null and ob.collision_layer == 1, "T2: Frontier ore %s (%s) has Layer-1 OreSolid" % [nd.id, k])
				if f_ore_node == null and nroot != null:
					f_ore_node = nroot
	t.check(f_ores >= 2 and f_ore_node != null, "T2: Frontier ore nodes audited (%d)" % f_ores)
	if f_ore_node != null:
		var best_f := await _walk_into_point(f_ore_node.global_position, Vector3(0, 0, 1))
		t.check(best_f >= 0.62 and best_f < 1.8, "T2: explorer cannot walk through Frontier ore (closest %.2f m)" % best_f)
	scene.frontier_ctl.clear_all_chunks()

	# Check Cave veins + walk into cave_vein_violet_a
	scene.cave_ctl.enter_cave()
	await t.physics_frames(4)
	var c_veins := 0
	for vid in ["cave_vein_violet_a", "cave_vein_cyan_a", "cave_vein_alloy_a"]:
		var vn := scene.cave_ctl.cavern_root.get_node_or_null(vid) as Node3D
		var vb := vn.get_node_or_null("VeinSolid") as StaticBody3D if vn != null else null
		if vb != null and vb.collision_layer == 1:
			c_veins += 1
	t.check(c_veins == 3, "T2: all 3 Cave veins have Layer-1 VeinSolid (%d/3)" % c_veins)
	var cv := scene.cave_ctl.cavern_root.get_node("cave_vein_violet_a") as Node3D
	var best_c := await _walk_into_point(cv.global_position, Vector3(0, 0, 1))
	t.check(best_c >= 0.62 and best_c < 1.8, "T2: explorer cannot walk through Cave vein (closest %.2f m)" % best_c)

	# Check L2 HarvestNode veins/rocks
	scene.ug_ctl.travel_to_layer("underground_l2")
	await t.physics_frames(4)
	var ug_solid := 0
	var ug_checked := 0
	for ch in scene.ug_ctl.layer_root.get_children():
		if ch is HarvestNode:
			var hn := ch as HarvestNode
			if hn.node_type in ["tree", "rock", "vein"]:
				ug_checked += 1
				if hn._body != null and hn._body.collision_layer == 1:
					ug_solid += 1
	t.check(ug_checked >= 1 and ug_solid == ug_checked, "T2: all underground L2 rock/vein HarvestNodes have Layer-1 bodies (%d/%d)" % [ug_solid, ug_checked])
	scene.ug_ctl.travel_to_layer("surface")
	await t.physics_frames(4)


# --- 3. Zero Floating Trees & Grounded Props ------------------------------------------------------------

func _test_zero_floating_trees_and_props() -> void:
	var space := scene.get_world_3d().direct_space_state
	var floating_trees := 0
	var audited_trees := 0
	for p in scene.get_node("Level/Decor").find_children("*", "ForestProp", true, false):
		var fp := p as ForestProp
		var fn: String = (fp.custom_texture.resource_path.get_file() if fp.custom_texture else fp.asset_key).to_lower()
		var is_tree := fn.contains("tree_") or fn.contains("canopy_tree") or fn.contains("gnarled_tree")
		if not is_tree:
			continue
		audited_trees += 1
		var excl: Array[RID] = []
		for ch in fp.get_children():
			if ch is CollisionObject3D:
				excl.append((ch as CollisionObject3D).get_rid())
		var gp := fp.global_position
		var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 0.5, 0), gp + Vector3(0, -4.0, 0), 1, excl)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			floating_trees += 1
		else:
			var surf_y := float((hit.position as Vector3).y)
			if gp.y > surf_y + 0.05 or gp.y < surf_y - 0.30:
				floating_trees += 1
	t.check(audited_trees >= 30 and floating_trees == 0, "T3: all %d Landing trees grounded flush to terrain (%d floating)" % [audited_trees, floating_trees])

	# Frontier chunks: verify trees/props are NOT double-lifted above ground (bottom-anchored at y <= 0.02)
	scene.frontier_ctl.ensure_floor_for(Vector3(44.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(Vector3(58.0, 0.0, 5.0))
	scene.frontier_ctl.ensure_floor_for(Vector3(74.0, 0.0, 5.0))
	await t.physics_frames(4)
	var f_sprites := 0
	var f_floating := 0
	for k in ["0,0", "1,0", "2,0"]:
		var rec: Dictionary = scene.frontier_ctl.resident.get(k, {})
		if rec.is_empty():
			continue
		for ch in (rec.root as Node3D).get_children():
			if ch is Sprite3D:
				var spr := ch as Sprite3D
				if spr.texture == null or spr.texture.resource_path.to_lower().contains("lily"):
					continue
				f_sprites += 1
				if spr.global_position.y > 0.05 or spr.offset.y <= 0.0:
					f_floating += 1
	t.check(f_sprites >= 10 and f_floating == 0, "T3: all %d Frontier chunk props bottom-anchored & grounded (%d floating)" % [f_sprites, f_floating])
	scene.frontier_ctl.clear_all_chunks()


# --- 4. Universal Camera-to-Player Occlusion Fade ------------------------------------------------------

func _test_universal_occlusion_fade() -> void:
	var ctl := scene.occlusion_ctl
	t.check(ctl != null, "T4: OcclusionFadeController attached to ForestLanding")
	var cam := scene.camera_rig.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()

	var spot := Vector3(1.5, 0.0, 9.2)
	var behind_pos := spot + fwd * 1.4
	var front_pos := spot - fwd * 1.6
	var open_pos := spot + Vector3(4.2, 0.0, 0.0)

	# A. ForestProp WITHOUT pre-set occlude_fade (e.g. rock_basalt_tall)
	var fp := ForestProp.new()
	var tex: Texture2D = load("res://assets/sprites/starlit_night/rock_basalt_tall.png")
	fp.custom_texture = tex
	fp.smooth_alpha = true
	fp.pixel_size = 1.5 / float(tex.get_height())
	fp.position = spot
	scene.get_node("Level/Decor").add_child(fp)
	ctl.refresh_candidates()
	await t.physics_frames(3)
	t.check(not fp.occlude_fade, "T4-A: test ForestProp starts with occlude_fade=false")

	player.reset_to(behind_pos)
	scene.camera_rig.snap_to_target()
	for _i in 20:
		ctl.force_step(0.025)
		fp._process(0.025)
	var a_fp := fp.current_occlude_alpha()
	t.check(a_fp >= 0.24 and a_fp <= 0.34, "T4-A: tall ForestProp without occlude_fade fades behind player (alpha %.2f)" % a_fp)
	var fp_body := fp.get_node_or_null("SolidFootprint") as StaticBody3D
	t.check(fp_body != null and fp_body.collision_layer == 1, "T4-A: faded ForestProp collider stays Layer-1 solid")
	var best_fp := await _walk_into_point(fp.global_position, Vector3(1, 0, 0))
	t.check(best_fp >= 0.70 and best_fp < 1.8, "T4-A: explorer still collides with faded ForestProp (closest %.2f m)" % best_fp)

	player.reset_to(open_pos)
	scene.camera_rig.snap_to_target()
	for _i in 35:
		ctl.force_step(0.025)
		fp._process(0.025)
	t.check(fp.current_occlude_alpha() > 0.98, "T4-A: stepping clear restores ForestProp alpha to 1.0 (%.2f)" % fp.current_occlude_alpha())
	fp.free()

	# B. Raw tall Sprite3D (like Frontier/HarvestNode trees)
	var raw_holder := Node3D.new()
	raw_holder.position = spot
	scene.get_node("Level/Decor").add_child(raw_holder)
	var raw_spr := Sprite3D.new()
	var ttex: Texture2D = load("res://assets/sprites/starlit_night/tree_crescent_a.png")
	raw_spr.texture = ttex
	raw_spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	raw_spr.pixel_size = 2.4 / float(ttex.get_height())
	raw_spr.offset = Vector2(0.0, float(ttex.get_height()) * 0.46)
	raw_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	raw_holder.add_child(raw_spr)
	ctl.refresh_candidates()

	player.reset_to(behind_pos)
	scene.camera_rig.snap_to_target()
	for _i in 20:
		ctl.force_step(0.025)
	t.check(raw_spr.modulate.a >= 0.24 and raw_spr.modulate.a <= 0.34, "T4-B: raw Sprite3D fades smoothly behind player (alpha %.2f)" % raw_spr.modulate.a)
	t.check(raw_spr.alpha_cut != SpriteBase3D.ALPHA_CUT_DISCARD, "T4-B: faded Sprite3D switches off ALPHA_CUT_DISCARD")

	player.reset_to(front_pos)
	scene.camera_rig.snap_to_target()
	for _i in 35:
		ctl.force_step(0.025)
	t.check(raw_spr.modulate.a > 0.98 and raw_spr.alpha_cut == SpriteBase3D.ALPHA_CUT_DISCARD, "T4-B: standing in front restores Sprite3D alpha 1.0 and ALPHA_CUT_DISCARD")
	raw_holder.free()

	# C. Tall MeshInstance3D + solid collider preserved
	var mbody := StaticBody3D.new()
	mbody.name = "TestPillar"
	mbody.collision_layer = 1
	mbody.position = spot
	var mcs := CollisionShape3D.new()
	var mbx := BoxShape3D.new()
	mbx.size = Vector3(1.6, 2.4, 1.0)
	mcs.shape = mbx
	mcs.position.y = 1.2
	mbody.add_child(mcs)
	var mvis := MeshInstance3D.new()
	mvis.name = "PillarMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 2.4, 1.0)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.3, 0.35, 0.5)
	bm.material = mmat
	mvis.mesh = bm
	mvis.position.y = 1.2
	mbody.add_child(mvis)
	scene.get_node("Level/Decor").add_child(mbody)
	ctl.refresh_candidates()

	player.reset_to(behind_pos)
	scene.camera_rig.snap_to_target()
	for _i in 20:
		ctl.force_step(0.025)
	var a_mesh := ctl.current_alpha_for(mvis)
	t.check(a_mesh >= 0.24 and a_mesh <= 0.34, "T4-C: tall MeshInstance3D fades smoothly behind player (alpha %.2f)" % a_mesh)
	var best_m := await _walk_into_point(mbody.global_position, Vector3(0, 0, -1))
	t.check(best_m >= 0.75 and best_m < 1.8, "T4-C: faded MeshInstance3D keeps Layer-1 collider solid (closest %.2f m)" % best_m)

	player.reset_to(open_pos)
	scene.camera_rig.snap_to_target()
	for _i in 35:
		ctl.force_step(0.025)
	t.check(ctl.current_alpha_for(mvis) > 0.98, "T4-C: stepping clear restores MeshInstance3D alpha 1.0 (%.2f)" % ctl.current_alpha_for(mvis))
	mbody.free()

	# D. ShipInterior P1-B ship wall/roof fade stays intact
	player.reset_to(Vector3(0.0, 0.45, 15.5))
	scene.interior.update_roof(player.global_position, true)
	t.check(scene.interior.roof_alpha <= 0.05, "T4-D: ShipInterior roof cutaway inside ship stays intact")
	player.reset_to(Vector3(0.0, 0.0, 11.2))
	scene.interior.update_roof(player.global_position, true)
	t.check(scene.interior.wall_alpha < 0.5, "T4-D: ShipInterior P1-B ramp wall fade stays intact")
	ctl.refresh_candidates()
