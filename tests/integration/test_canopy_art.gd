extends RefCounted
## Production render bindings. No read/write of a user profile.

func run(t) -> void:
	if SpriteManifest.review_id() != "":
		t.check(SpriteManifest.study_id() == SpriteManifest.review_id(), "explicit review selection")
		return
	t.check(SpriteManifest.study_id() == "B", "B is active with no review override")
	for id in SpriteManifest.FIELD_SHEETS:
		var sheets := SpriteManifest.field_sheet(id)
		var grid: Vector3i = SpriteManifest.FIELD_SHEETS[id]
		var valid := sheets.size() == grid.z
		for row in sheets:
			valid = valid and row.size() == grid.y
			for frame: AtlasTexture in row:
				valid = valid and frame.get_size() == Vector2(grid.x, grid.x)
				if id != "glint":
					valid = valid and frame.atlas.resource_path.contains("/studies/B/")
		t.check(valid, "sheet dimensions and source " + id)
	t.check(SpriteManifest.study_texture("../A/idle") == null, "no traversal outside the kit")
	var scene := preload("res://scenes/world/forest_landing.tscn").instantiate() as ForestLanding
	t.check(scene.save_path == SaveService.DEFAULT_PATH, "scene uses standard profile by default")
	scene.load_save_on_start = false
	scene.autosave = false
	scene.enemy_ai_enabled = false
	scene.save_path = "user://test_saves/canopy_b.json"
	t.root.add_child(scene)
	await t.physics_frames(5)
	t.check(scene.save_path == "user://test_saves/canopy_b.json", "art selection preserves the supplied test path")
	t.check(scene.pet._flight.size() == 56, "Lumen seven actions, eight headings")
	var layer = scene.hud.get_node("Root/FieldStudy")
	var weather := scene.hud._weather
	var bag := scene.hud.find_child("InventoryPanel", true, false) as Control
	var forecast := "Misty dawn · Spore season d1\nSpore wind · 1m 24s left · moths carry pollen to marsh pods"
	# Measure the real Label with a long forecast before the next planet tick.
	var original := weather.text
	weather.text = forecast
	t.check(weather.get_line_count() > 2 and weather.text == forecast, "long weather effects wrap without loss")
	weather.text = original
	for details in [false, true, false]:
		layer.detail = details
		layer._refresh()
		await t.physics_frames(4)
		t.check(weather.is_visible_in_tree() and weather.text.contains("d1") and bag.is_visible_in_tree(),
			"weather, day and bag stay visible with F7 detail %s" % details)
		for card in [weather, bag]:
			var area: Rect2 = card.get_global_rect()
			t.check(not area.intersects(scene.menu_ui._qb_panel.get_global_rect()) and
				not area.intersects(scene.menu_ui._tip_panel.get_global_rect()), "%s clears quickbar and field tips" % card.name)
	var v := scene.player.visual
	var camera := scene.player.camera.global_basis
	for i in 8:
		var dir := Vector3.UP.cross(camera.x).normalized().rotated(Vector3.UP, -float(i)*PI/4.0)
		v.face_travel(dir, camera)
		v.track_aim(-dir, camera, false)
		var ok := v.travel_heading == i and v.aim_heading == (i + 4) % 8
		for pose in ["idle","walk","dash","swim","climb","hit","down","revive","mine","shoot"]:
			ok = v._field_pose(pose) and ok
			ok = ok and v.shown_heading == ((i + 4) % 8 if pose == "shoot" else i)
			ok = ok and not v._combat_sprite.flip_h and v._combat_sprite.offset == Vector2(0,32)
		t.check(ok,"travel, action, opposing aim and anchor "+v.HEADINGS[i])
	var npcs := scene.settlement_ctl.npc_nodes
	var drawn := 0
	for npc in npcs.values():
		var sprite := npc.get_node_or_null("Visual/Sprite") as Sprite3D
		if sprite and sprite.hframes == 4 and sprite.vframes == 8: drawn += 1
	t.check(drawn == 16 and drawn == npcs.size(), "settlement sprites all directional", str(drawn))
	for gid in ["vespara", "kryolith", "neravoss"]:
		var boss := GuardianBoss.new()
		boss.guardian_id = gid
		boss._load_sprites()
		t.check(boss.canopy_art and boss._textures.size() == 6 and boss._glows.is_empty(), "complete pose set "+gid)
		boss.free()
	for species in ["wetland_moth", "moss_shellback", "shard_strider"]:
		var sheet := SpriteManifest.study_texture("fauna_" + species)
		t.check(sheet and sheet.get_size() == Vector2(320,1280), "wildlife motion + alert " + species)
	var count := 0
	for path in ResourceLoader.list_directory("res://assets/sprites/studies/B"):
		if path.begins_with("machine_") and path.ends_with(".png"):
			var tex := scene.industry_ctl.machine_sprite(path.get_basename().trim_prefix("machine_"))
			if tex and tex.resource_path.ends_with("/B/" + path): count += 1
	t.check(count == 20, "machine atlas paths resolve", str(count))
	scene.queue_free()
	await t.physics_frames(2)
