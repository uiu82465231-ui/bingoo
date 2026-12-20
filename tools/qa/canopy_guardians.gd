extends "res://tests/qa/test_guardian_combat_4w1b_qa.gd"
## Use --fixed-fps 60. Optional: --disable-render-loop and -- /absolute/output.
## Real arenas and physics. Reuse controlled placement/gear from the combat QA;
## only the choice of attack and phase is forced. Captures at 12 fps.
var output := ""
var shot := 0

func _capture() -> void:
	if output.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path := output.path_join("frame%04d.png" % shot)
	if image.save_png(path) != OK:
		quit(3)
	shot += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		output = args[0]
		DirAccess.make_dir_recursive_absolute(output)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = preload("res://scenes/world/forest_landing.tscn").instantiate()
	scene.save_path = "user://test_saves/canopy_skills.json"
	scene.autosave = false
	scene.load_save_on_start = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.state.exp4q.skip_opening()
	scene.enemy.ai_enabled = false
	scene.phase2a.boss_ai = false
	scene.state.location = "planet"
	scene.state.frontier.ensure_seed(40291)
	scene.player.use_sim_aim = true
	for gid in SPOTS:
		var origin: Vector2 = SPOTS[gid].b
		var b := await _boss(gid, origin + Vector2.RIGHT * 3)
		if not is_instance_valid(b):
			check(false, "missing boss " + gid)
			continue
		for id in GuardianAttacks4W.attack_ids(gid):
			var dist := 2.8 if id == "sweeping_claw" else (3.6 if id == "crystal_quake" else 4.0)
			await _prep(b, origin, origin + Vector2.RIGHT * dist)
			var facing := PlayerVisual.heading(scene.player.global_position-b.global_position,scene.player.camera.global_basis,4)
			check(b._face_row==facing and not b._prop.sprite.flip_h, id+" faces the explorer without a second horizontal flip")
			b.phase = 2 if id == "crystal_quake" else 1
			scene.camera_rig.snap_to_target()
			scene.player.sim_aim_point = b.global_position
			b._make_attack(id)
			b._enter_state(BS.TELEGRAPH)
			var a := b.attack
			var before := scene.player.hp
			var count := 0
			var first := shot
			var frames := {}
			var shapes_ok: bool = not a.shapes.is_empty()
			var early := false
			var hit_frame := -1
			var recover_frame := -1
			var offsets := []
			for e in a.shapes:
				offsets.append(e.delay)
				shapes_ok = shapes_ok and is_instance_valid(e.node) and e.shape == e.node.get_meta("shape")
				shapes_ok = shapes_ok and e.node.has_node("SkillCue")
			while count < 300:
				await _step()
				count += 1
				if b.boss_state == BS.TELEGRAPH:
					early = early or scene.player.hp < before
				elif b.boss_state == BS.ATTACKING and hit_frame < 0:
					hit_frame = count
				elif b.boss_state == BS.RECOVERING and recover_frame < 0:
					recover_frame = count
				if b.boss_state in [BS.TELEGRAPH, BS.ATTACKING]:
					var tex := b._prop.custom_texture as AtlasTexture
					if tex and tex.atlas == SpriteManifest.study_texture("skill_" + id):
						frames[int(tex.region.position.x / 224)] = true
				if count % 5 == 1:
					_capture()
				if recover_frame >= 0 and count >= recover_frame + 15:
					break
			print("SKILL ",gid," ",id," warning=",hit_frame," execute=",recover_frame-hit_frame," damage=",before-scene.player.hp," offsets=",offsets," sheet=",frames.keys()," movie=",first,"..",shot-1)
			check(shapes_ok, id+" uses the hit-test shapes and a skill cue")
			check(frames.size() == 5, id+" draws three warning poses and two active poses")
			check(not early and absf(hit_frame / 60.0 - a.t_tel) <= .02, id+" warning time and safe wind-up")
			check(absf((recover_frame - hit_frame) / 60.0 - a.t_exec) <= .02, id+" execute time")
			if id == "current_surge":
				check(scene.player.hp == before and scene.player.global_position.x < origin.x + dist - .5, "inward pull without damage")
			if id == "crystal_quake":
				var spire := scene.find_child("CrystalSpireCenter", true, false) as ForestProp
				check(spire != null and spire.current_occlude_alpha() < .12, "cover fades in front of the explorer")
				check(offsets.size() == 2 and is_equal_approx(offsets[1], .6), "second wave timing")
		b._enter_state(BS.RESETTING)
		if gid == "kryolith":
			scene.player.reset_to(_v3(origin + Vector2(0, 2)))
			await _step(30)
			var cover := scene.find_child("CrystalSpireCenter", true, false) as ForestProp
			check(cover != null and cover.current_occlude_alpha() > .95, "cover returns outside the sightline")
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(int(failed != 0))
