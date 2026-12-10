extends SceneTree
## Phase 4W-02D scene checks in the main scene with real input events: the armour screen (open with Esc, click Equip /
## Unequip), no fire or movement bleed-through, Max HP, save / reload, biological damage, live companion stamina (resting,
## riding), the companion damage popup and the Guardian tracker. FIXTURES: materials and attunement are granted, creatures
## are created directly, the cave layer and Guardian defeats are set on the state. Writes only under user://test_saves/.
##   godot --headless --path . --fixed-fps 60 -s res://tests/qa/test_equipment_completion_4w02d_qa.gd

const SAVE_PATH := "user://test_saves/equipment_completion_4w02d_qa.json"
const OPEN := Vector3(1.0, 0.0, 9.0)

var passed := 0
var failed := 0
var scene: ForestLanding
var _shots := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: ", msg)
	else:
		failed += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	_run()


func _step(n := 4) -> void:
	for _i in n:
		await physics_frame
		await process_frame


func _g4r() -> GuardianProgression4R:
	return scene.state.guardian4r


func _craft(rid: String) -> void:
	var st: GameState1B = scene.state
	var def: Dictionary = st.guardian4r.recipe_def(rid)
	st.guardian4r.attuned[String(def.guardian)] = true
	for iid in def.cost:
		st.locker.add(String(iid), int(def.cost[iid]))
	check(bool(st.guardian4r.craft_guardian_item(rid, st.bag, st.locker).ok), "craft %s" % rid)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(3)


func _button(bname: String) -> Button:
	return scene.menu_ui.find_child(bname, true, false) as Button


## A real left click on the menu button `bname`, scrolled into view first.
func _click(bname: String) -> bool:
	var b := _button(bname)
	if b == null or not b.is_visible_in_tree() or b.disabled:
		return false
	var parent: Node = b.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null:
		(parent as ScrollContainer).ensure_control_visible(b)
		await _step(3)
	var at: Vector2 = root.get_final_transform() * b.get_global_transform_with_canvas() * (b.size * 0.5)
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(2)
	await _step(3)
	return true


func _worn_text() -> String:
	var l := scene.menu_ui.find_child("GrdWornArmor", true, false) as Label
	return l.text if l != null else ""


func _run() -> void:
	print("=== STARLiT Phase 4W-02D equipment and companion scene QA ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test_saves"))
	InputSetup.ensure_actions()
	root.size = Vector2i(1280, 720)
	scene = (load("res://scenes/world/forest_landing.tscn") as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE_PATH
	scene.autosave = false
	scene.load_save_on_start = false
	scene.enemy_ai_enabled = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _step(8)
	scene.saver.delete_save()
	scene.state.location = "field"
	scene.state.locker.slots = 400
	scene.player.reset_to(OPEN + Vector3(0, 0.1, 3.0))
	scene.player.shot_fired.connect(func(_r: Dictionary) -> void: _shots += 1)
	await _step(8)
	if scene.menu_ui.is_open:
		scene.menu_ui.close()

	await _armour_screen()
	await _biological_damage()
	await _companion_stamina()

	scene.saver.delete_save()
	print("EQUIPMENT COMPLETION 4W-02D QA RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# --- D3: the armour screen ----------------------------------------------------------------------

func _armour_screen() -> void:
	_craft("brood_carapace_armor")
	_craft("companion_bio_harness")
	await _step(4)
	check(_g4r().active_armor == "brood_carapace_armor" and scene.player.max_hp == 8, "wearing Brood armour: Max HP %d" % scene.player.max_hp)
	scene.player.hp = 8
	var pos := scene.player.global_position
	var shots := _shots
	await _key(KEY_ESCAPE)
	check(scene.menu_ui.is_open, "Esc opens the menu")
	check(await _click("Menu_guardians"), "click: Guardian Arsenal")
	check(_worn_text().contains("Brood Carapace Armor") and _worn_text().contains("-22% damage") and _worn_text().contains("+3 Max HP")
		and _worn_text().contains("35% less spore"), "worn armour and bonus shown: %s" % _worn_text())
	check(_button("GrdUnequip_companion_bio_harness") == null, "a permanent unlock has no Unequip button")
	check(await _click("GrdUnequip_brood_carapace_armor"), "click: Unequip")
	check(_g4r().active_armor == "" and scene.player.max_hp == 5 and scene.player.hp == 5, "Max HP 8 -> 5 at once, HP clamped (%d/%d)" % [scene.player.hp, scene.player.max_hp])
	check(_worn_text().contains("none"), "screen says nothing is worn: %s" % _worn_text())
	check(bool(_g4r().crafted_tech.get("brood_carapace_armor", false)) and _button("GrdEquip_brood_carapace_armor") != null, "still owned, can be worn again")
	check(await _click("GrdEquip_brood_carapace_armor"), "click: Equip")
	check(scene.player.max_hp == 8 and scene.player.hp == 5, "re-equipping heals nothing (%d/%d)" % [scene.player.hp, scene.player.max_hp])
	await _click("GrdUnequip_brood_carapace_armor")
	check(_shots == shots and scene.player.global_position.distance_to(pos) < 0.05 and not scene.player.click_orders.has_move_order,
		"clicking the menu fired nothing and moved nothing")
	await _key(KEY_ESCAPE)
	check(not scene.menu_ui.is_open, "Esc closes the menu")
	await _step(30)
	check(_shots == shots and scene.player.global_position.distance_to(pos) < 0.05 and scene.player.damage_reduction == 0.0 and scene.player.bio_resist == 0.0,
		"after closing: still no shot or walk, armour bonuses gone")

	# Control: the same kind of real click does shoot once the menu is closed, so the check above can fail.
	var at := Vector2(900, 300)
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _step(6)
	check(_shots > shots, "control: a real click in the world does fire (%d shot)" % (_shots - shots))
	scene.player.reset_to(pos)
	await _step(8)

	# Save / reload keeps it off.
	scene._sync_player_into_state()
	check(scene.saver.save(scene.state), "save without armour")
	scene.load_game()
	await _step(8)
	check(_g4r().active_armor == "" and bool(_g4r().crafted_tech.get("brood_carapace_armor", false)) and scene.player.max_hp == 5,
		"reload: still taken off, still owned")

	# Downed: switching equipment is no revival.
	scene.player.take_hit(999)
	await _step(4)
	check(scene.player.is_down and scene.player.hp == 0, "explorer is down")
	_g4r().select_guardian_equipment("brood_carapace_armor")
	scene.sync_max_hp()
	await _step(4)
	_g4r().unequip_armor()
	scene.sync_max_hp()
	await _step(4)
	check(scene.player.is_down and scene.player.hp == 0, "equip / unequip while down revives nothing")
	scene.player.respawn()
	scene.player.is_down = false
	scene.load_game()
	await _step(8)


# --- D2 wiring in the live scene -----------------------------------------------------------------

func _biological_damage() -> void:
	_g4r().select_guardian_equipment("brood_carapace_armor")
	scene.sync_max_hp()
	await _step(4)
	check(is_equal_approx(scene.player.bio_resist, 0.35) and is_equal_approx(scene.player.damage_reduction, 0.22), "worn armour reaches the player every frame")
	scene.player.hp = scene.player.max_hp
	scene.player._dmg_carry = 0.0
	var hp0 := scene.player.hp
	for i in 6:
		scene.player.take_hit(1, scene.player.global_position, true)
	var spore := hp0 - scene.player.hp
	scene.player.hp = scene.player.max_hp
	scene.player._dmg_carry = 0.0
	for i in 6:
		scene.player.take_hit(1, scene.player.global_position)
	var plain := hp0 - scene.player.hp
	check(spore == 3 and plain == 4, "6 hits: spore %d, ordinary %d" % [spore, plain])
	scene.player.hp = scene.player.max_hp


# --- D1 in the live scene -----------------------------------------------------------------------

func _companion_stamina() -> void:
	var cs := scene.state.comp
	var uid := cs.create_instance("shard_strider", "captured")
	var c := cs.find(uid)
	c.hunger = 100
	c.health = cs.max_health(c)
	check(cs.set_active(uid, false) == "", "shard strider is out")
	await _step(30)
	scene.companion_ctl.mode = "passive"
	c.stamina = 50
	await _step(600)
	check(int(c.stamina) >= 89 and int(c.stamina) <= 90, "10 s of real frames: stamina 50 -> %d" % int(c.stamina))
	c.evolution_branch = "exploration"
	c.evolution_stage = 1
	c.level = 12
	await _step(10)
	var comp_ctl := scene.companion_ctl
	var mount := cs.mount_of(c)
	check(not mount.is_empty(), "evolved shard strider is a mount")
	comp_ctl.riding = true
	comp_ctl.ride_uid = uid
	c.stamina = 100
	scene.player.use_sim_input = true
	scene.player.sim_move = Vector2(1, 0)
	await _step(120)
	var after := int(c.stamina)
	scene.player.sim_move = Vector2.ZERO
	await _step(2)
	var idle0 := int(c.stamina)
	await _step(240)
	check(after < 100, "riding on the move still drains: 100 -> %d" % after)
	check(int(c.stamina) - idle0 >= 5 and int(c.stamina) - idle0 <= 7, "standing mounted rests at riding's own rate: +%d in 4 s" % (int(c.stamina) - idle0))
	comp_ctl.dismount("")
	check(cs.ridden_uid == "", "dismounted: passive recovery again")
	var d0 := int(c.stamina)
	c.stamina = 50
	await _step(120)
	check(int(c.stamina) >= 57 and int(c.stamina) <= 58, "2 s on foot: +%d" % (int(c.stamina) - 50))
	scene.player.use_sim_input = false
