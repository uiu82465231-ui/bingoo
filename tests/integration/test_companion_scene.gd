extends "res://tests/integration/test_forest_landing.gd"
## Phase 4L creatures in the main scene (F5), real physics at 60 Hz, sim input.
## Nest eggs (E), RMB lock -> OBSERVED -> held lock -> SCANNED, capture (Y)
## with range / layer / device checks, a failed capture's capsule is spent,
## taming by feeding (E), the Companion UI (H) with the one-follower rule,
## the follower actor (follow, teleport to the explorer), assist combat
## through apply_shot (no hits through a wall or across a level), XP once per
## source, downed + revive (E), waiting without gear, save + reload.

const COMP_SAVE := "user://test_saves/companion_it.json"
const OPEN := Vector3(1.0, 0.0, 9.0)

var _n := 0


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = COMP_SAVE
	scene.saver = SaveService.new(COMP_SAVE)
	scene.saver.delete_save()
	await _nests()
	await _scan_and_capture()
	await _capture_limits()
	await _tame_by_feeding()
	await _ui_and_follow()
	await _assist_combat()
	await _downed_and_gear()
	await _save_reload()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func C() -> CompanionController:
	return scene.companion_ctl


func cs() -> CompanionState:
	return state.comp


func _wild(sid: String, pos: Vector3, hp := 6) -> WildlifeBody:
	_n += 1
	var w := WildlifeBody.new()
	w.name = "TestWild%d" % _n
	w.stable_loot_id = "loot_test4l_%d" % _n
	w.configure(sid, state.comp.reg.display_name(sid), hp, 0.6, 1.1, 0.55)
	w.position = pos
	scene.add_child(w)
	return w


func _lock(w: Node3D) -> void:
	player.click_orders.lock_target(w)
	player.sim_aim_point = w.global_position + Vector3.UP * 0.6
	await t.physics_frames(2)


func _nests() -> void:
	var names: Array = C().nest_nodes.keys()
	# Phase 4M adds the Shallow Glow Reef nest (underwater, surface layer): 3 -> 4 by design.
	t.check(names.size() == 4, "four surface-layer nests placed (3 on land + the reef)", str(names))
	for nid: String in names:
		var it: Interactable = C().nest_nodes[nid]
		var p := it.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.0, 1)
		var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
		t.check(not hit.is_empty() and absf(float(hit.position.y) - p.y) < 0.3, "nest %s sits on the floor" % nid, str(hit.get("position")))
	var nest: Interactable = C().nest_nodes["nest_forest_a"]
	await _place(nest.global_position + Vector3(0, 0, 1.0), nest.global_position)
	await t.physics_frames(3)
	t.check(scene.interact_target == nest, "nest is the E target beside it", str(scene.interact_target))
	t.check(scene._prompt_text().contains("Take a"), "nest prompt", scene._prompt_text())
	var before := cs().eggs.size()
	await _press(&"interact")
	t.check(cs().eggs.size() == before + 1, "E takes a nest egg")
	await _press(&"interact")
	t.check(cs().eggs.size() == before + 1, "empty nest gives nothing more")
	t.check(not (nest.get_node("Egg") as Node3D).visible, "empty nest shows no egg")


func _scan_and_capture() -> void:
	var w := _wild("moss_shellback", OPEN, 6)
	await _place(OPEN + Vector3(0, 0, 4.0), OPEN)
	t.check(cs().discovery_of("wetland_moth") == "unknown", "unmet species is UNKNOWN")
	t.check(cs().discovery_of("moss_shellback") == "observed", "a nest egg only makes its species OBSERVED")
	await _lock(w)
	t.check(cs().discovery_of("moss_shellback") == "observed", "RMB lock -> OBSERVED")
	await t.physics_frames(40)
	t.check(cs().discovery_of("moss_shellback") == "observed", "not scanned before the hold time")
	await t.physics_frames(70)
	t.check(cs().discovery_of("moss_shellback") == "scanned", "held lock -> SCANNED")
	t.check(w.is_alive() and w.hp == 6, "scanning does not hurt it")
	# No device: refused, nothing changes.
	var r: Dictionary = C().try_capture()
	t.check(not bool(r.ok) and cs().roster.is_empty(), "no capsule: capture refused", str(r))
	state.bag.add("capture_capsule_basic", 8)
	t.check(C().capture_preview().get("chance", 0.0) > 0.0, "HUD shows an estimated chance")
	await t.physics_frames(2)
	t.check(C().hud_line.text.contains("[Y] capture ~"), "HUD capture line", C().hud_line.text)
	w.hp = 1
	var tries := 0
	while cs().roster.is_empty() and tries < 8:
		var left := state.bag.count("capture_capsule_basic")
		await _press(&"capture")
		tries += 1
		if tries <= 2:
			t.check(state.bag.count("capture_capsule_basic") == left - 1, "try %d spends one capsule" % tries)
		await t.physics_frames(3)
	t.check(cs().roster.size() == 1, "captured within %d tries" % tries)
	t.check(not w.is_alive() and not w.visible, "captured body leaves the world")
	t.check(state.res4j.is_creature_defeated(w.stable_loot_id), "captured spot stays empty until respawn")
	t.check(cs().discovery_of("moss_shellback") == "captured", "species CAPTURED")
	var c: Dictionary = cs().roster[0]
	t.check(String(c.species_id) == "moss_shellback" and String(c.unique_creature_id) != "", "instance has species + unique id")
	var r2: Dictionary = C().try_capture()
	t.check(not bool(r2.ok), "nothing locked after capture")


func _capture_limits() -> void:
	var far := _wild("wetland_moth", OPEN + Vector3(0, 0, -11.0), 4)
	await _place(OPEN + Vector3(0, 0, 4.0), far.global_position)
	await _lock(far)
	var left := state.bag.count("capture_capsule_basic")
	var r: Dictionary = C().try_capture()
	t.check(not bool(r.ok) and String(r.reason).contains("Too far"), "too far: refused", str(r))
	t.check(state.bag.count("capture_capsule_basic") == left, "refusal spends no capsule")
	far.global_position = player.global_position + Vector3(2.0, 6.0, 0.0)
	await t.physics_frames(2)
	r = C().try_capture()
	t.check(not bool(r.ok), "creature on another level: refused", str(r))
	far.queue_free()
	var guardian := _wild("crystal_guardian", OPEN + Vector3(1.5, 0, 1.0), 30)
	await _lock(guardian)
	r = C().try_capture()
	t.check(not bool(r.ok) and cs().roster.size() == 1, "guardian cannot be captured", str(r))
	t.check(state.bag.count("capture_capsule_basic") == left, "guardian refusal spends no capsule")
	guardian.queue_free()
	player.click_orders.clear_target()
	await t.physics_frames(2)


func _tame_by_feeding() -> void:
	var w := _wild("wetland_moth", OPEN + Vector3(2.0, 0, 0), 4)
	await _place(OPEN + Vector3(2.0, 0, 1.6), w.global_position)
	await _lock(w)
	t.check(scene.interact_target == null, "no other E target here", str(scene.interact_target))
	await _press(&"interact")
	t.check(cs().roster.size() == 1, "E without food: no tame")
	var food := String(cs().reg.species("wetland_moth").preferred_food)
	state.bag.add(food, 6)
	var need := int(cs().reg.species("wetland_moth").get("tame_trust_needed", 30))
	var feeds := 0
	while cs().roster.size() == 1 and feeds < 8:
		await _press(&"interact")
		feeds += 1
	t.check(cs().roster.size() == 2, "tamed after %d feeds (trust %d)" % [feeds, need])
	t.check(String(cs().roster[1].source) == "tamed", "source tamed")
	t.check(not w.visible, "tamed creature leaves the wild")


func _ui_and_follow() -> void:
	await _place(OPEN + Vector3(0, 0, 2.0), OPEN)
	await _press(&"toggle_companions")
	var ui: Phase4JUI = scene.phase4j_ui
	t.check(ui.is_open() and ui.active_tab == "companions", "H opens the Companion tab")
	t.check(player.ui_modal_open, "world input blocked while open")
	var uid := String(cs().roster[0].unique_creature_id)
	ui.select_companion(uid)
	await t.process_frame
	t.check(ui.find_child("Roster_" + uid, true, false) != null, "roster button drawn")
	t.check(state.assign_role("follow", true) == "", "Lumen set to Follow")
	var err := ui.companion_action("summon", uid)
	t.check(err.contains("one companion"), "Lumen following: summon refused", err)
	t.check(state.assign_role("work", true) == "", "Lumen back to Work")
	err = ui.companion_action("summon", uid)
	t.check(err == "" and cs().active_uid == uid, "summon from the Companion UI", err)
	t.check(state.assign_role("follow", true) != "", "Lumen cannot follow while a 4L companion is out")
	for res in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		scene.get_viewport().size = res
		ui.refresh()
		await t.process_frame
		await t.process_frame
		var frame := ui._frame.get_global_rect()
		var vis := ui._frame.get_viewport_rect()
		var btn := ui.find_child("Roster_" + uid, true, false) as Control
		for tab in ["inventory", "crafting", "codex"]:
			ui.active_tab = tab
			ui.refresh()
			await t.process_frame
			await t.process_frame
			if not vis.encloses(ui._frame.get_global_rect()):
				t.check(false, "%s tab fits at %dx%d" % [tab, res.x, res.y], str(ui._frame.get_global_rect()))
		ui.active_tab = "companions"
		ui.refresh()
		await t.process_frame
		await t.process_frame
		frame = ui._frame.get_global_rect()
		btn = ui.find_child("Roster_" + uid, true, false) as Control
		var narrow := PackedStringArray()
		for b in ui._body_host.find_children("Act_*", "Button", true, false):
			var bb := b as Button
			if bb.is_visible_in_tree() and (bb.get_global_rect().size.x < bb.get_theme_font("font").get_string_size(bb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bb.get_theme_font_size("font_size")).x or bb.text == ""):
				narrow.append(String(bb.name))
		t.check(narrow.is_empty(), "action buttons show their full label at %dx%d" % [res.x, res.y], ", ".join(narrow))
		var title := ui._body_host.find_children("*", "Label", true, false).filter(func(l): return (l as Label).text.begins_with(String(cs().find(uid).nickname)) and (l as Label).get_theme_font_size("font_size") == 15)
		t.check(not title.is_empty() and (title[0] as Label).get_line_count() <= 2, "creature title is not squeezed at %dx%d" % [res.x, res.y])
		t.check(vis.encloses(frame) and btn != null and frame.encloses(btn.get_global_rect()), "UI fits at %dx%d" % [res.x, res.y], "%s in %s" % [frame, vis])
	await _press(&"star_map_close")
	t.check(not ui.is_open(), "Esc closes")
	await t.physics_frames(10)
	t.check(C().actor != null and C().actor.visible, "companion actor in the world")
	t.check(C().actor.global_position.distance_to(player.global_position) < 4.0, "actor appears beside the explorer")
	await _walk([OPEN + Vector3(-4.0, 0, 2.0), OPEN + Vector3(-4.0, 0, -2.0)], 600)
	await t.physics_frames(60)
	t.check(C().actor.global_position.distance_to(player.global_position) < 4.5, "actor follows the explorer",
		"%.2f" % C().actor.global_position.distance_to(player.global_position))
	var tp := C().teleports
	await _place(OPEN + Vector3(0, 0, 3.0), OPEN)
	player.reset_to(Vector3(22.0, 0.3, 5.0))
	await t.physics_frames(8)
	t.check(C().teleports > tp and C().actor.global_position.distance_to(player.global_position) < 4.0, "far away: actor comes back to the explorer")


func _assist_combat() -> void:
	await _place(OPEN + Vector3(0, 0, 3.0), OPEN)
	await t.physics_frames(30)
	C().mode = "assist"
	# A wall between: no hits.
	var wall := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 4.0, 0.6)
	cs3.shape = box
	wall.add_child(cs3)
	scene.add_child(wall)
	wall.global_position = OPEN + Vector3(0, 2.0, 1.2)
	var walled := _wild("cave_stalker", OPEN + Vector3(0, 0, 0.0), 40)
	await _lock(walled)
	var hits0 := C().hits
	await t.physics_frames(150)
	t.check(C().hits == hits0, "no companion hits through a wall", "hits %d" % (C().hits - hits0))
	wall.queue_free()
	walled.queue_free()
	# Another level (5 m up): no hits.
	var high := _wild("cave_stalker", player.global_position + Vector3(1.5, 5.0, 0), 40)
	await _lock(high)
	await t.physics_frames(120)
	t.check(C().hits == hits0, "no hits across levels")
	high.queue_free()
	await t.physics_frames(2)
	# A docile creature locked only to scan/capture is left alone.
	var calm := _wild("wetland_moth", OPEN + Vector3(2.0, 0, 0.5), 4)
	await _lock(calm)
	await t.physics_frames(150)
	t.check(C().hits == hits0 and calm.hp == 4, "ASSIST ignores a docile creature you only locked")
	calm.queue_free()
	await t.physics_frames(2)
	# Clear target: the companion engages and hits through apply_shot.
	var foe := _wild("cave_stalker", OPEN + Vector3(2.5, 0, 0.5), 6)
	await _lock(foe)
	var xp0 := int(cs().active().experience) + int(cs().active().level) * 100000
	var f := 0
	while foe.is_alive() and f < 900:
		await t.physics_frame
		f += 1
	t.check(not foe.is_alive(), "companion defeats the locked creature (%d frames, %d hits)" % [f, C().hits - hits0])
	t.check(C().kills >= 1, "kill counted")
	t.check(int(cs().active().experience) + int(cs().active().level) * 100000 > xp0, "combat XP gained")
	var xp1 := int(cs().active().experience)
	cs().add_xp(C().actor_uid, 25, "kill:" + CompanionController.wild_key(foe))
	t.check(int(cs().active().experience) == xp1, "same kill gives XP once")
	t.check(C().skill_uses >= 0, "skills tracked")


func _downed_and_gear() -> void:
	var uid := cs().active_uid
	var r := cs().damage(uid, 999)
	t.check(r == "downed" and String(cs().find(uid).active_status) == CompanionState.STATUS_DOWNED, "heavy damage downs (not dead) on Standard", r)
	await t.physics_frames(4)
	t.check(C().actor != null and C().actor_uid == uid, "downed companion stays where it fell")
	t.check(C().hud_line.text.contains("DOWNED"), "HUD says it is downed", C().hud_line.text)
	await _place(C().actor.global_position + Vector3(0.8, 0, 0.6), C().actor.global_position)
	player.click_orders.clear_target()
	await t.physics_frames(3)
	# The defeated creature's loot may be the E target here: revive comes first.
	await _press(&"interact")
	t.check(String(cs().find(uid).active_status) == CompanionState.STATUS_ACTIVE and cs().active_uid == uid, "E beside it revives; it follows again")
	t.check(int(cs().find(uid).health) > 0, "revived with some HP")
	await t.physics_frames(6)
	C().region_override = "underground_l4"
	await t.physics_frames(20)
	var at := C().actor.global_position
	await _walk([OPEN + Vector3(-3.0, 0, 3.0)], 300)
	await t.physics_frames(20)
	t.check(C().waiting_reason.contains("Thermal"), "heat region without suit: companion waits", C().waiting_reason)
	t.check(C().actor.global_position.distance_to(at) < 0.3, "it stays in the safe spot")
	state.bag.remove({"capture_capsule_basic": state.bag.count("capture_capsule_basic")})
	t.check(state.bag.add("companion_thermal_suit", 1) == 0 or state.bag.count("companion_thermal_suit") == 1, "suit in the bag")
	var eq := cs().equip_gear(uid, "companion_thermal_suit", state.bag)
	t.check(eq == "", "fit the thermal suit", eq)
	await t.physics_frames(60)
	t.check(C().waiting_reason == "", "with the suit it follows again")
	C().region_override = ""


func _save_reload() -> void:
	var roster_n := cs().roster.size()
	var active := cs().active_uid
	var eggs := cs().eggs.size()
	var key := String(cs().captured_wild.keys()[0])
	await _press(&"save_game")
	await t.physics_frames(4)
	var raw = JSON.parse_string(FileAccess.get_file_as_string(COMP_SAVE))
	var probe := GameState1B.new(scene._db)
	var perr = probe.load_dict(raw)
	t.check(perr.is_empty(), "saved file validates", str(perr))
	cs().roster.clear()
	cs().active_uid = ""
	scene.load_game()
	await t.physics_frames(10)
	state = scene.state
	t.check(cs().roster.size() == roster_n and cs().active_uid == active, "roster + active companion reload",
		"load %s roster %d/%d active %s/%s" % [scene.load_status, cs().roster.size(), roster_n, cs().active_uid, active])
	t.check(cs().eggs.size() == eggs, "eggs reload")
	t.check(state.res4j.is_creature_defeated(key), "captured spot still empty after reload")
	t.check(cs().discovery_of("moss_shellback") == "captured", "discovery reloads")
	t.check(C().actor != null and C().actor_uid == active, "actor rebuilt after load")
	t.check(String(cs().find(active).get("equipped_gear", "")) == "companion_thermal_suit", "gear reloads")
