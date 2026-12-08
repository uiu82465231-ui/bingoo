extends SceneTree
## Phase 4U screenshot set (Section 09: shots 01-48 except 02 "before" and 45 live Web) from the real main scene:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       -s res://tools/qa/capture_4u_screens.gd -- <out_dir> [1280x720|1920x1080]
## 02 "Ship Landing Before" is the Phase 4T capture of the same spot / camera (docs/screenshots/4t/01_ship_landing,
## build b4f0987); 45 "Live Web F3 SHA" comes from tools/qa/capture_4o_live.mjs. Every shot carries a caption
## (shot, scenario, seed, coordinates, resolution, renderer, SHA). States are staged directly (placement, weather,
## boss state); gameplay QA with real input lives in the 4U suites. Throwaway save in user://test_saves.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SEED := 40291
const L := preload("res://tools/qa/industry_layouts_4m.gd")

var scene: ForestLanding
var g: GameState1B
var out_dir := "docs/screenshots/4u"
var sha := ""
var cap: Label
var captions := {}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _at(pos: Vector3, settle := 24) -> void:
	if scene.frontier_ctl:
		scene.frontier_ctl.ensure_floor_for(pos)
	await _frames(2)
	scene.player.reset_to(pos + Vector3(0, 0.05, 0))
	scene.camera_rig.snap_to_target()
	await _frames(settle)


func _shot(name: String, scenario: String, note := "") -> void:
	var p: Vector3 = scene.player.global_position
	var text := "%s · %s · seed %d · pos (%.1f, %.1f, %.1f) · %dx%d · %s · SHA %s%s" % [name, scenario, SEED, p.x, p.y, p.z,
		root.size.x, root.size.y, String(ProjectSettings.get_setting("rendering/renderer/rendering_method")), sha, (" · " + note) if note != "" else ""]
	cap.text = text
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	captions["%s.png" % name] = text
	print("captured ", text)


## Saves a 240x170 crop around the explorer (for the weapon montage).
func _crop(name: String) -> void:
	var cam: Camera3D = scene.camera_rig.camera
	var sp := cam.unproject_position(scene.player.global_position + Vector3(0, 0.8, 0))
	var img := root.get_texture().get_image()
	var r := Rect2i(int(sp.x) - 120, int(sp.y) - 95, 240, 170)
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png("%s/%s.png" % [out_dir, name])


func _feature(variants: Array) -> Dictionary:
	for cx in range(-2, 9):
		for cz in range(-5, 6):
			var f := g.exp4t.feature_at(cx, cz)
			if not f.is_empty() and String(f.variant) in variants:
				return f
	return {}


func _fc(f: Dictionary, dz := 3.2) -> Vector3:
	var c: Vector2 = (f.rect as Rect2).get_center()
	return Vector3(c.x, 0, c.y + dz)


func _boss(gid: String) -> GuardianBoss:
	scene.guardian_ctl.apply_world()
	var b = scene.guardian_ctl.bosses.get(gid)
	return b as GuardianBoss if b != null and is_instance_valid(b) else null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = String(args[0])
	var res := Vector2i(1280, 720)
	if args.size() > 1 and String(args[1]).contains("x"):
		var parts := String(args[1]).split("x")
		res = Vector2i(int(parts[0]), int(parts[1]))
	sha = OS.get_environment("QA_SHA")
	if sha == "":
		var o: Array = []
		OS.execute("git", ["rev-parse", "--short", "HEAD"], o)
		sha = String(o[0]).strip_edges() if not o.is_empty() else "local"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = res
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/capture_4u.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(12)
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	cap = Label.new()
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", Color(0.8, 0.95, 0.9))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.03, 0.08, 0.8)
	bg.content_margin_left = 8
	cap.add_theme_stylebox_override("normal", bg)
	cap.anchor_right = 1.0
	cap.anchor_top = 1.0
	cap.anchor_bottom = 1.0
	cap.offset_top = -20
	layer.add_child(cap)
	g = scene.state
	g.location = "planet"
	g.frontier.ensure_seed(SEED)
	g.ug.ensure_seed(SEED)
	scene.player.use_sim_input = true
	scene.enemy_ai_enabled = false
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)

	# 01 Main menu.
	await _at(Vector3(0.0, 0.0, 9.0))
	scene.menu_ui.open("main")
	await _frames(6)
	await _shot("01_main_menu", "Main Menu over the Ship Landing")
	scene.menu_ui.close()
	await _frames(4)
	# 03 Ship landing after (same spot / camera as the 4T "before").
	await _at(Vector3(0.0, 0.0, 9.0))
	await _shot("03_ship_landing_after", "Ship landing clearing (4U: held weapon, defringed lanterns / markers)")
	# 04-07 Explorer.
	await _at(Vector3(3.0, 0.0, 5.0))
	await _shot("04_explorer_idle", "Explorer idle with the Pulse Rifle", "weapon=%s" % scene.player.visual.weapon_id)
	await _at(Vector3(6.4, 0.0, 10.5))
	scene.player.visual.set_override(&"mine")
	await _frames(10)
	await _shot("05_explorer_mining", "Explorer mining pose at the landing cyan ore (weapon hidden)")
	scene.player.visual.set_override(&"")
	await _frames(4)
	await _at(Vector3(3.0, 0.0, 5.0))
	for i in 3:
		scene.player.fire_at(scene.player.global_position + Vector3(4.0, 0.9, -1.0), true)
		await _frames(4)
	await _shot("06_explorer_combat", "Explorer firing (weapon-coloured muzzle flash)")
	_crop("07_crop_pulse_rifle")
	for w in ["plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		g.s4s.primary_weapon = w
		await _frames(4)
		scene.player.fire_at(scene.player.global_position + Vector3(4.0, 0.9, -1.0), true)
		await _frames(3)
		await _shot("07_weapon_%s" % w, "Weapon diversity: %s held + fired" % w)
		_crop("07_crop_%s" % w)
	g.s4s.primary_weapon = "pulse_rifle"
	# 08 Armor (Guardian Arsenal screen; armour visual layers are PENDING ART).
	scene.menu_ui.open("guardians")
	await _frames(6)
	await _shot("08_armor_visuals", "Guardian Arsenal (armour + suit modules); on-body armour layers PENDING ART")
	scene.menu_ui.close()
	await _frames(4)
	# 09-11 Companions.
	g.pet_status = GameState1B.STATUS_FOLLOWING
	scene.pet.set_status(g.pet_status, true)
	await _at(Vector3(3.0, 0.0, 10.0), 40)
	await _shot("09_lumen", "Lumen following the explorer")
	scene.phase4j_ui.open_panel("companions")
	await _frames(8)
	await _shot("10_creature_evolution", "Companions window (evolution branches); evolved-form art PENDING ART")
	scene.phase4j_ui.close()
	await _frames(4)
	await _shot("11_companion_mount", "Companion riding uses E on a saddled companion (4L-II); mount sprites PENDING ART", "no tamed mount on this fresh save")
	# 12-17 Surface environments.
	await _at(Vector3(36.0, 0.0, -23.0))
	await _shot("12_giant_root_forest", "Giant Root Forest")
	var rc := _feature(["root_corridor"])
	if not rc.is_empty():
		await _at(_fc(rc, 1.6))
		await _shot("13_root_bridge", "Root bridge (%s)" % String(rc.id))
	await _at(Vector3(50.5, 0.0, -19.5))
	await _shot("14_wetlands", "Bioluminescent Wetlands")
	await _at(Vector3(60.0, 0.0, 11.0))
	await _shot("15_shoreline", "Frontier wetland pond shoreline")
	await _at(Vector3(52.0, 0.0, -9.0))
	await _shot("16_crystal_highlands", "Crystal Highlands")
	await _at(Vector3(44.0, 0.0, 4.0))
	await _shot("17_frontier", "Frontier past the gate")
	# 18-21 Caves.
	await _at(Vector3(46.0, 0.0, 2.5))
	await _shot("18_cave_entrance", "Luminous Cavern entrance")
	g.ug.destroyed_walls["w_l1_east_sed"] = true
	if scene.cave_ctl.enter_cave():
		await _frames(14)
		var wf: Dictionary = g.ug.current_spec().get("waterfall", {})
		if not wf.is_empty():
			var fp: Vector3 = wf.fall_pos
			await _at(Vector3(fp.x, -40.0, fp.z + 7.0), 20)
			await _shot("19_waterfall_chamber", "Mistfall Grotto waterfall chamber (L-1, 4U)")
		scene.cave_ctl.exit_cave()
		await _frames(10)
	if scene.ug_ctl.travel_to_layer("underground_l3"):
		await _frames(14)
		await _shot("20_underground_lake", "Underground L-3 Subterranean Wetlands lake")
		scene.ug_ctl.travel_to_layer("underground_l5")
		await _frames(14)
		await _shot("21_ancient_ruins", "Underground L-5 Forgotten Civilization")
		var ab = scene.ug_ctl.get("aethron")
		if ab != null and is_instance_valid(ab):
			await _at((ab as Node3D).global_position + Vector3(0, 0, 5.0), 16)
			await _shot("34_aethron", "AETHRON - The Forgotten Sentinel (optional miniboss, L-5)")
		scene.ug_ctl.travel_to_layer("surface", Vector3(46.0, 0.0, 1.0))
		await _frames(14)
	# 22-23 Underwater.
	await _at(Vector3(52.0, 0.0, -40.0))
	g.uw.enter_dive(scene.player.global_position)
	scene.player.diving = true
	await _at(Vector3(52.0, 0.0, -44.5), 16)
	await _shot("22_underwater_reef", "Shallow Glow Reef + oxygen vent clue (bubbles, light)")
	await _at(Vector3(50.5, 0.0, -73.5), 16)
	await _shot("23_crystal_abyss", "Crystal Abyss + Leviathan scale marks clue")
	# 32-33 Neravoss while diving.
	var nb := _boss("neravoss")
	await _at(GuardianController.ARENAS.neravoss.home + Vector3(-3.0, 0.0, 4.0), 30)
	nb = _boss("neravoss")
	await _shot("32_neravoss", "Neravoss - The Abyssal Leviathan")
	if nb != null:
		nb._enter_state(GuardianBoss.BossState.TELEGRAPH)
		await _frames(12)
		await _shot("33_neravoss_combat", "Neravoss telegraph: double wave ring + cue")
	g.uw.surface()
	scene.player.diving = false
	await _frames(6)
	# 24-27 Settlements.
	for st in [["24_verdari_grove", "Verdari Grove", Vector3(44.0, 0.0, 24.5)], ["25_kharuun_forgehold", "Kharuun Forgehold", Vector3(76.0, 0.0, -7.5)],
			["26_nymari_haven", "Nymari Haven", Vector3(70.6, 0.0, 23.5)]]:
		await _at(st[2], 30)
		await _shot(st[0], st[1])
	await _at(Vector3(14.0, 0.0, 12.0), 20)
	await _shot("27_nomad_camp", "Forest relay camp (2C) - the first-planet nomad camp")
	# 28-31 Vespara / Kryolith.
	await _at(GuardianController.ARENAS.vespara.home + Vector3(0.0, 0.0, 4.5), 20)
	var vb := _boss("vespara")
	await _shot("28_vespara", "Vespara - The Brood Sovereign")
	if vb != null:
		vb._enter_state(GuardianBoss.BossState.TELEGRAPH)
		await _frames(14)
		await _shot("29_vespara_telegraph", "Vespara telegraph: ring + claw chevrons, timing fill")
	await _at(GuardianController.ARENAS.kryolith.home + Vector3(0.0, 0.0, 4.5), 30)
	var kb := _boss("kryolith")
	await _shot("30_kryolith", "Kryolith - The Crystal Titan")
	if kb != null:
		kb._enter_state(GuardianBoss.BossState.RECOVERING)
		await _frames(10)
		await _shot("31_kryolith_weak_point", "Kryolith recovering: weak point open")
		kb._enter_state(GuardianBoss.BossState.TELEGRAPH)
		await _frames(14)
	# 35 Guardian reward (pedestal after a staged defeat of Vespara on this throwaway save).
	await _at(GuardianController.ARENAS.vespara.home + Vector3(0.0, 0.0, 4.5), 10)
	vb = _boss("vespara")
	if vb != null and is_instance_valid(vb):
		vb.hp = 0.0
		vb._on_defeated()
		await _frames(30)
		await _shot("35_guardian_reward", "Guardian defeated: reward pedestal + Core")
	# 36-37 Ship.
	g.location = "ship"
	await _at(Vector3(0.0, 0.45, 13.0), 20)
	await _shot("36_ship_cutaway", "Ship cutaway interior")
	await _at(Vector3(1.2, 0.45, 14.6), 20)
	await _shot("37_energy_capsule", "Guardian Energy Capsule (tri-chamber) on the Ship Hub deck", "state=%s" % g.guardian4r.capsule_state)
	g.location = "planet"
	# 38-40 Industry + construction.
	var lines: Array = L.build(g, 4)
	for ln in lines:
		L.feed(g, ln, 12, 4)
	scene.industry_ctl.sync_all()
	await _frames(30)
	var fpos := Vector3(10.0, 0.0, -20.0)
	for sid in g.outpost.structures:
		fpos = (g.outpost.structures[sid].position as Vector3) + Vector3(0.0, 0.0, 3.0)
		break
	await _at(fpos, 30)
	await _shot("38_industrial_machines", "Factory lines with status lights", "buildings=%d" % g.outpost.structures.size())
	await _at(fpos + Vector3(4.0, 0.0, -2.0), 20)
	await _shot("39_vertical_factory", "Factory decks (construction elevations from 4P)")
	scene.outpost_ctl.toggle_build_mode()
	await _frames(8)
	await _shot("40_construction", "Build Mode")
	scene.outpost_ctl.toggle_build_mode()
	await _frames(4)
	# 41 Weather.
	g.planet.qa_seek(PlanetState.KIND_RAIN, PlanetState.PHASE_ACTIVE, 2000)
	await _at(Vector3(50.5, 0.0, -19.5), 60)
	await _shot("41_weather", "Alien rain over the Wetlands")
	g.planet.qa_seek(PlanetState.KIND_CALM, PlanetState.PHASE_CALM, 2000)
	# 46-48 Beacons, then 42 map with beacons, 43 inventory, 44 settings.
	for pos in [Vector3(6.0, 0.0, 17.0), Vector3(48.0, 0.0, -6.0)]:
		g.locker.add("ore_violet", 1)
		g.locker.add("crystal_fragment", 1)
		var r: Dictionary = g.s4s.place_utility("exploration_beacon", pos, "surface", g.bag, g.locker)
		g.beacons4u.activate(String(r.get("uid", "")))
	scene.beacon_ctl.sync_visuals()
	await _at(Vector3(6.0, 0.0, 19.0), 20)
	await _shot("46_exploration_beacon", "Exploration Beacon (active, mint)")
	var ua := String(g.beacons4u.activated[0])
	var ub := String(g.beacons4u.activated[1])
	scene.beacon_ctl.open_panel(ua)
	await _frames(6)
	await _shot("47_beacon_destination_ui", "Beacon destination panel")
	scene.beacon_ctl.panel.close()
	await _frames(3)
	scene.beacon_ctl.from_uid = ua
	var tr: Dictionary = await scene.beacon_ctl.travel(ub)
	scene.camera_rig.snap_to_target()
	await _frames(20)
	await _shot("48_beacon_travel", "Arrived at Beacon 2 after fast travel", "ok=%s" % str(tr.get("ok", false)))
	scene.phase4j_ui.map_selected_layer = "surface"
	scene.phase4j_ui.open_panel("ug_map")
	await _frames(8)
	await _shot("42_world_map", "World Map: beacons, waypoints, discoveries")
	scene.phase4j_ui.close()
	await _frames(3)
	scene.phase4j_ui.open_panel("inventory")
	await _frames(6)
	await _shot("43_inventory", "Inventory window")
	scene.phase4j_ui.close()
	await _frames(3)
	scene.menu_ui.open("settings")
	await _frames(6)
	await _shot("44_settings", "Settings: graphics preset, accessibility, raid frequency")
	scene.menu_ui.close()
	var f := FileAccess.open("%s/captions.json" % out_dir, FileAccess.WRITE)
	f.store_string(JSON.stringify(captions, "\t"))
	f.close()
	if scene.saver:
		scene.saver.delete_save()
	quit(0)
