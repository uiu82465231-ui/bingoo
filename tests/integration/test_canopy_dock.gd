extends RefCounted
## Check live render bindings on a disposable scene and stand-alone outpost records.

func run(t) -> void:
	if SpriteManifest.study_id() != "B":
		t.check(true, "dock kit is only installed for B")
		return
	var w := preload("res://scenes/world/forest_landing.tscn").instantiate() as ForestLanding
	w.save_path = "user://test_saves/dock_b.json"
	w.load_save_on_start = false
	w.autosave = false
	w.enemy_ai_enabled = false
	t.root.add_child(w)
	await t.physics_frames(4)
	w.state.exp4q.skip_opening()
	w.state.exp4q.trigger_tip("companion_optional")
	await t.physics_frames(3)
	t.check(w.menu_ui._tip_panel.visible, "Lumen help visible in the cabin")
	w.sim_press(&"toggle_crafting")
	await t.physics_frames(4)
	t.check(w.phase4j_ui.is_open() and not w.menu_ui._tip_panel.visible, "no field tip over Workbench recipes")
	w.sim_press(&"toggle_crafting")
	await t.physics_frames(4)
	t.check(not w.phase4j_ui.is_open() and w.menu_ui._tip_panel.visible, "still-active help returns after Workbench closes")
	var layer = w.hud.get_node("Root/FieldStudy")
	var ship := w.get_node("Level/Ship")
	var anchors := {"pet_pad":Vector3(1.9,.46,16.3), "battery_station":Vector3(-2.2,.45,14.5), "cargo_locker":Vector3(2.2,.45,14.5)}
	t.check(layer.berths.size()==3, "three projected labels")
	for use: Interactable in layer.berths:
		t.check(use.global_position.is_equal_approx(anchors[use.target_id]),"original E marker "+use.target_id)
		t.check(is_equal_approx(use.range_m,1.4 if use.target_id=="pet_pad" else 1.5),"original radius "+use.target_id)
	w.interior.update_roof(Vector3(0,.22,12.23),true)
	var parts := [ship.get_node("Roof/CanopyCrest"), ship.get_node("Walls/CanopyPlating")]
	for mount in parts:
		var clear := true
		for part: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
			clear = clear and (part.material_override as StandardMaterial3D).albedo_color.a < .25
		t.check(clear and not mount.get_children().is_empty(),"all livery fades on ramp "+mount.name)
		t.check(mount.find_children("*","CollisionObject3D",true,false).is_empty(),"no livery bodies")
	w.interior.update_roof(Vector3(0,.45,15.3),true)
	t.check(not w.interior.roof.visible, "open roof inside")
	var battery := w.state.station
	for phase in ["IDLE","RUN","FULL"]:
		battery.running = phase != "IDLE"
		battery.stored = battery.capacity if phase=="FULL" else 0
		layer._sync_instruments()
		var slot := "dock_" + String({"IDLE":"outpost_power_idle","RUN":"power","FULL":"power_full"}[phase])
		t.check(layer.battery_mode==phase and layer.battery_sprite.texture==SpriteManifest.study_texture(slot),"battery "+phase)
	w.state.locker.add("ore_cyan",1)
	layer._sync_instruments()
	t.check(layer.cargo_sprite.texture==SpriteManifest.study_texture("dock_outpost_storage_ready"),"visible stored cargo")
	var ctl := w.outpost_ctl
	for mid in ["material_processor","alloy_furnace","bio_reactor"]:
		var s := w.state.outpost._make_structure("example",mid,Vector3(6,0,17),0)
		var rec := ctl._spawn_structure_node(s)
		for mode in ["idle","working","no_power","ready"]:
			s.status = mode
			s.output_units = int(mode=="ready")
			ctl._update_structure_visual(s,rec)
			var name := "dock_"+String(mid)+("" if mode=="idle" else "_"+String(mode))
			t.check(rec.spr.texture!=null and rec.spr.texture==SpriteManifest.study_texture(name) and rec.glow.texture==null,name)
		rec.root.queue_free()
	for id in ["storage_idle","storage_ready","power_idle","power_active","condenser_idle","condenser_active","condenser_ready","grow_empty","grow_seeded","grow_sprout","grow_growing","grow_ready"]:
		var art := ctl._tex("outpost_"+id+".png")
		t.check(art!=null and art.get_size()==Vector2(96,96) and art.resource_path.contains("/B/dock_"),"outpost "+id)
	w.queue_free()
	await t.physics_frames(2)
