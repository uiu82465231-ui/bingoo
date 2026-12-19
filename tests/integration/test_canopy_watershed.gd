extends RefCounted
## Check the F5 consumers, including live texture swaps, on a disposable profile.

func run(t) -> void:
	if SpriteManifest.study_id() != "B":
		t.check(true, "watershed art only in B")
		return
	var w := preload("res://scenes/world/forest_landing.tscn").instantiate() as ForestLanding
	w.save_path = "user://test_saves/watershed.json"
	w.load_save_on_start = false
	w.autosave = false
	w.enemy_ai_enabled = false
	t.root.add_child(w)
	await t.physics_frames(5)
	# A wrapped field tip covered the placement controls. Search can add another row.
	w.state.exp4q.skip_opening()
	w.player.reset_to(Vector3(0,.04,7))
	await t.physics_frames(8)
	w.outpost_ctl.toggle_build_mode()
	await t.physics_frames(4)
	var build := w.outpost_ctl._build_panel
	var bar := w.menu_ui._qb_panel
	var tip := w.menu_ui._tip_panel
	t.check(build.visible and not w.state.exp4q.active_tip().is_empty() and not tip.visible, "placement controls take priority over contextual tips")
	t.check(bar.visible and build.get_global_rect().end.y < bar.get_global_rect().position.y, "build controls clear of quickbar")
	w.outpost_ctl.begin_search()
	await t.physics_frames(4)
	t.check(w.outpost_ctl.search_active and build.get_global_rect().end.y < bar.get_global_rect().position.y, "build search expands away from quickbar")
	w.outpost_ctl.end_search(true)
	w.outpost_ctl.exit_build_mode()
	await t.physics_frames(4)
	t.check(not build.visible and tip.visible and tip.get_global_rect().end.y < bar.get_global_rect().position.y, "wrapped tip returns above quickbar after build")
	for card in [w.hud.find_child("StatusPanel", true, false), w.hud.find_child("InventoryPanel", true, false)]:
		var area: Rect2 = card.get_global_rect()
		t.check(card.is_visible_in_tree() and not area.intersects(tip.get_global_rect()) and
			not area.intersects(bar.get_global_rect()), "%s stays visible beside the active field tip" % card.name)
	for kind in ["pod", "beacon"]:
		var marker := FieldMarker.new()
		marker.kind = kind
		w.field_markers.add_child(marker)
		var id := "rescue_closed" if kind == "pod" else "rescue_beacon"
		t.check(marker.prop.sprite.texture != null and marker.prop.sprite.texture == SpriteManifest.study_texture(id),
			"rescue marker " + kind)
		marker.update_prompt(true, 0.1)
		t.check(not marker.label.visible and marker.interact_prompt.is_prompt_visible() and
			marker.interact_prompt.base_height == marker.label.position.y, "action replaces name above " + kind)
		marker.update_prompt(false, 0.1)
		t.check(marker.label.visible and not marker.interact_prompt.is_prompt_visible(), "restore name for " + kind)
		marker.queue_free()
	var shell := FieldMarker.make_open_pod_shell()
	w.field_markers.add_child(shell)
	t.check(shell.get_node("Prop/Sprite").texture == SpriteManifest.study_texture("rescue_open"), "released pod stays open")
	shell.queue_free()
	var kit := ResourceLoader.list_directory("res://assets/sprites/studies/B")
	var n_icons := 0
	for file in kit:
		if file.begins_with("icon_") and file.ends_with(".png"):
			var key := file.get_basename().trim_prefix("icon_")
			var tex := w.phase4j_ui._icon_for(key)
			if tex and tex == SpriteManifest.study_texture("icon_" + key) and w.hud._icons.get(key) == tex:
				n_icons += 1
	t.check(n_icons >= 90, "workbench and HUD share the field icons", str(n_icons))
	for key in EmberPet.EMBER_4D_COUNTS:
		var art := SpriteManifest.study_texture("ember_"+key)
		t.check(art and art.get_size()==Vector2(80*int(EmberPet.EMBER_4D_COUNTS[key]),640),"Emberling rows "+key)
	for key in Enemy4O.KINDS:
		var art := SpriteManifest.study_texture("patrol_"+key)
		t.check(art and art.get_size()==Vector2(384,1536),"eight walk and eight warning rows "+key)
	var ctl := w.companion_ctl
	var forms := 0
	for sid in ctl.reg.species_ids():
		var tree := ctl.comp().tree_of(sid)
		for role in tree:
			for index in tree[role].size():
				var c := {"species_id":sid,"evolution_branch":role,"evolution_stage":index+1}
				var icon := ctl.form_texture(c) as AtlasTexture
				var sheet := SpriteManifest.study_texture("form_" + String(tree[role][index].form_id))
				if icon and sheet and sheet.get_size()==Vector2(320,640) and icon.atlas == sheet and icon.region == Rect2(0,320,80,80):
					forms += 1
	t.check(forms == 36, "six species, three roles and two stages, eight headings per sheet", str(forms))
	t.check(w.drone_ctl.body.get_node("Visual/DroneSprite").custom_texture == SpriteManifest.study_texture("wild_drone_hd"), "survey drone binding")
	t.check(w.rover_ctl.body.has_node("Visual/Sunshade"), "rover trim follows body")
	for id in ["habitat_creature_medical_station","habitat_feeding_station","habitat_companion_rest_pad",
			"habitat_breeding_habitat","habitat_creature_habitat","habitat_advanced_incubator",
			"portable_light_beacon","underground_shelter","air_purifier","reinforced_support",
			"mining_elevator","emergency_supply_locker","underground_power_relay"]:
		var tile := w.outpost_ctl._tex(id+".png")
		t.check(tile and tile.resource_path.ends_with("/B/dock_"+id+".png") and w.outpost_ctl._tex(id+"_glow.png")==null, id+" and no legacy halo")
	var v := w.player.visual
	for sign_x in [-1,1]:
		var delta := v._combat_pivot.global_basis * v._grip(sign_x*.3,0)
		var right := w.player.camera.global_basis.x
		t.check(is_equal_approx(delta.dot(right),sign_x*.3) and delta.dot(right.cross(Vector3.UP))>.05,"grip on visible side "+str(sign_x))
	for level in range(1,6):
		var ok := w.ug_ctl.travel_to_layer("underground_l%d"%level)
		await t.physics_frames(3)
		var walls := w.ug_ctl.layer_root.get_node("UGBedrockWalls")
		var count := 0
		var collision_count := 0
		for obj in walls.get_children():
			if obj is MeshInstance3D and obj.material_override is ShaderMaterial:
				count += 1
			if obj is CollisionShape3D and is_equal_approx(obj.shape.size.y,3.2):
				collision_count += 1
		t.check(ok and count>0 and collision_count==count,"layer %d keeps full bedrock collision"%level)
		for wall in w.ug_ctl.wall_nodes.values():
			t.check(wall._intact_tex.resource_path.contains("/B/wild_wall_") and wall._cracked_tex!=wall._intact_tex,"distinct excavated face "+wall.wall_type)
	var boss := w.ug_ctl.aethron
	t.check(boss and boss._tex.size()==5 and boss._tex.telegraph.resource_path.ends_with("/B/wild_aethron_telegraph.png"),"Aethron windup and five poses")
	w.ug_ctl.travel_to_layer("surface")
	w.queue_free()
	await t.physics_frames(2)
