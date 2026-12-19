extends "res://tests/integration/test_forest_landing.gd"
## Sprint 9 Integration Suite: Bioluminescent Night & Spore Rain.
##   1. WeatherS9 pure logic: clear default + long opening window, integer-ms timers, deterministic seeded cycle (step size does
##      not matter), both event kinds, force_weather override, multipliers (crop growth, glow, fog); SaveV3 "weather_s9" round
##      trip, strict validation, legacy saves without the block.
##   2. Farming: spore rain grows crops 1.5x (integer ms, also through GameState1B.tick), clear stays exactly 1.0x.
##   3. Scene: idle clear weather writes nothing; spore rain / starfall brighten the shared glow materials (megafauna more, night
##      more than dawn), spore mist fog, motes and the HUD badge; a change toast that waits for modals; fog / motes / glow off
##      aboard the ship and in L-1 and back on the surface; graphics preset "low" mote cap; no new light nodes; no occlusion
##      rescans.

const S9_SAVE := "user://test_saves/sprint9_weather.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_test_cycle_logic()
	_test_force_and_multipliers()
	_test_save_block()
	_test_crop_boost()
	await _boot()
	scene.autosave = false
	scene.save_path = S9_SAVE
	scene.saver = SaveService.new(S9_SAVE)
	scene.saver.delete_save()
	scene.state.exp4q.skip_opening()
	scene.state.frontier.ensure_seed()
	scene.state.set_location("planet")
	await _test_scene_clear_idle()
	await _test_scene_spore_rain()
	await _test_scene_starfall_and_preset()
	await _test_scene_ship_and_l1()
	scene.state.weather9.reset()
	await t.physics_frames(2)
	scene.queue_free()
	await t.process_frame
	SaveService.new(S9_SAVE).delete_save()


func _db() -> ContentDB:
	return ContentDB.load_default()


func _stand(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


# --- 1. pure logic ----------------------------------------------------------------------------------------------------------

func _test_cycle_logic() -> void:
	var w := WeatherS9.new()
	t.check(w.is_default() and w.kind == WeatherS9.KIND_CLEAR and not w.is_active(), "S9 logic: a fresh state is clear and default")
	t.check(w.remaining_ms == WeatherS9.OPENING_CLEAR_MS and w.cycle_idx == 0, "S9 logic: a new game opens with the long clear window")
	t.check(w.crop_growth_pm() == 1000 and is_equal_approx(w.crop_growth_mult(), 1.0) and w.glow_intensity() == 0.0 and w.fog_density() == 0.0,
		"S9 logic: clear weather has 1.0x growth, no extra glow, no fog")
	w.tick(0, 4242)
	w.tick(-50, 4242)
	t.check(w.is_default(), "S9 logic: zero / negative steps change nothing")
	w.tick(WeatherS9.OPENING_CLEAR_MS - 1, 4242)
	t.check(w.kind == WeatherS9.KIND_CLEAR and w.remaining_ms == 1 and typeof(w.remaining_ms) == TYPE_INT, "S9 logic: integer-ms countdown (1 ms left)")
	var entered: Array = w.tick(1, 4242)
	t.check(w.cycle_idx == 1 and w.is_active() and entered.size() == 1 and String(entered[0]) == w.kind
		and w.remaining_ms == WeatherS9.duration_for(4242, 1), "S9 logic: the opening window ends exactly on time and an event starts", w.kind)
	t.check(w.remaining_ms >= int(WeatherS9.EVENT_MS[0]) and w.remaining_ms <= int(WeatherS9.EVENT_MS[1]), "S9 logic: an event lasts 2.5..4.5 min")
	# deterministic: the same seed gives the same weather, whatever the step size
	var a := WeatherS9.new()
	var b := WeatherS9.new()
	a.tick(5000000, 777)
	for i in 5000:
		b.tick(1000, 777)
	t.check(a.kind == b.kind and a.remaining_ms == b.remaining_ms and a.cycle_idx == b.cycle_idx and a.cycle_idx > 2,
		"S9 logic: one 5 000 000 ms step == 5000 steps of 1000 ms (deterministic cycle)", "%s/%d/%d" % [a.kind, a.cycle_idx, a.remaining_ms])
	var kinds := {}
	var alternates := true
	for idx in range(0, 60):
		var k := WeatherS9.kind_for(4242, idx)
		kinds[k] = true
		alternates = alternates and ((k == WeatherS9.KIND_CLEAR) == (idx % 2 == 0))
	t.check(kinds.has(WeatherS9.KIND_SPORE_RAIN) and kinds.has(WeatherS9.KIND_STARFALL) and alternates,
		"S9 logic: clear alternates with events; both spore rain and starfall occur")
	var differs := false
	for idx in range(1, 40, 2):
		differs = differs or WeatherS9.kind_for(1, idx) != WeatherS9.kind_for(2, idx) or WeatherS9.duration_for(1, idx) != WeatherS9.duration_for(2, idx)
	t.check(differs, "S9 logic: the cycle depends on the world seed")
	var pv: Array = w.preview(4242, 3)
	t.check(pv.size() == 3 and int(pv[0].idx) == w.cycle_idx + 1 and String(pv[0].kind) == WeatherS9.kind_for(4242, w.cycle_idx + 1),
		"S9 logic: preview lists the next segments")


func _test_force_and_multipliers() -> void:
	var w := WeatherS9.new()
	t.check(not w.force_weather("hail", 1000) and not w.force_weather(WeatherS9.KIND_SPORE_RAIN, 0)
		and not w.force_weather(WeatherS9.KIND_SPORE_RAIN, WeatherS9.MAX_SEGMENT_MS + 1) and w.is_default(),
		"S9 logic: force_weather refuses unknown kinds and bad lengths (nothing changes)")
	t.check(w.force_weather(WeatherS9.KIND_SPORE_RAIN, 60000) and w.kind == WeatherS9.KIND_SPORE_RAIN and w.forced and not w.is_default(),
		"S9 logic: force_weather sets spore rain")
	t.check(w.crop_growth_pm() == 1500 and is_equal_approx(w.crop_growth_mult(), 1.5), "S9 logic: spore rain = 1.5x crop growth")
	t.check(w.glow_intensity() > 0.5 and w.fog_density() > 0.9, "S9 logic: spore rain glows and brings the spore mist")
	w.tick(60000 - WeatherS9.RAMP_MS / 2, 4242)
	t.check(w.fog_density() > 0.4 and w.fog_density() < 0.6, "S9 logic: the mist eases out over the last seconds", str(w.fog_density()))
	w.tick(WeatherS9.RAMP_MS / 2, 4242)
	t.check(w.cycle_idx == 1 and not w.forced, "S9 logic: after a forced segment the regular cycle continues with the next index")
	var s := WeatherS9.new()
	s.force_weather(WeatherS9.KIND_STARFALL, 90000)
	t.check(s.crop_growth_pm() == 1000 and s.fog_density() == 0.0 and s.glow_intensity() > 0.8, "S9 logic: starfall = clear sky, brightest glow, 1.0x growth")
	var fresh := WeatherS9.new()
	fresh.force_weather(WeatherS9.KIND_STARFALL, 90000)
	fresh._elapsed_ms = 0
	t.check(fresh.glow_intensity() == 0.0, "S9 logic: a new event starts faded out (eases in)")


func _test_save_block() -> void:
	var w := WeatherS9.new()
	w.tick(WeatherS9.OPENING_CLEAR_MS, 4242)
	w.tick(1234, 4242)
	var d := w.to_dict()
	t.check(WeatherS9.validate_dict(d) == "" and d.keys().size() == 4 and int(d.version) == 1, "S9 save: block {version, kind, remaining_ms, cycle_idx} is valid")
	var w2 := WeatherS9.new()
	w2.load_dict(JSON.parse_string(JSON.stringify(d)))
	t.check(w2.kind == w.kind and w2.remaining_ms == w.remaining_ms and w2.cycle_idx == w.cycle_idx, "S9 save: block round trip")
	var bad_cases := {
		"unknown field": func(x: Dictionary) -> void: x["extra"] = 1,
		"missing kind": func(x: Dictionary) -> void: x.erase("kind"),
		"unknown kind": func(x: Dictionary) -> void: x.kind = "hail",
		"fractional timer": func(x: Dictionary) -> void: x.remaining_ms = 10.5,
		"zero timer": func(x: Dictionary) -> void: x.remaining_ms = 0,
		"timer over the cap": func(x: Dictionary) -> void: x.remaining_ms = WeatherS9.MAX_SEGMENT_MS + 1,
		"negative cycle": func(x: Dictionary) -> void: x.cycle_idx = -1,
		"bad version": func(x: Dictionary) -> void: x.version = 2,
		"string timer": func(x: Dictionary) -> void: x.remaining_ms = "100",
	}
	for label in bad_cases:
		var bad: Dictionary = JSON.parse_string(JSON.stringify(d))
		(bad_cases[label] as Callable).call(bad)
		t.check(WeatherS9.validate_dict(bad) != "", "S9 save: strict validation refuses %s" % label)
	t.check(WeatherS9.validate_dict([]) != "", "S9 save: a non-object block is refused")
	# through SaveService / GameState1B
	var path := "user://test_saves/s9_block.json"
	var svc := SaveService.new(path)
	svc.delete_save()
	var gs := GameState1B.new(_db())
	t.check(gs.weather9 != null and not svc.snapshot(gs).has("weather_s9"), "S9 save: a fresh game writes no weather_s9 block (legacy-identical save)")
	gs.weather9.force_weather(WeatherS9.KIND_SPORE_RAIN, 123456)
	gs.weather9.cycle_idx = 3
	var snap := svc.snapshot(gs)
	t.check(snap.has("weather_s9") and int(snap.save_version) == SaveService.SAVE_VERSION and svc.save(gs, false, false),
		"S9 save: SaveV3 carries weather_s9 while an event is active")
	var gs2 := GameState1B.new(_db())
	t.check(svc.load_into(gs2) == SaveService.Status.OK and gs2.weather9.kind == WeatherS9.KIND_SPORE_RAIN and gs2.weather9.remaining_ms == 123456
		and gs2.weather9.cycle_idx == 3, "S9 save: SaveV3 load restores kind, remaining ms and cycle index")
	# a strict refusal rejects the whole save (nothing half-loaded)
	var raw: Dictionary = svc.read().get("data", {})
	raw.weather_s9.remaining_ms = 1.5
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var gs_bad := GameState1B.new(_db())
	t.check(svc.load_into(gs_bad) != SaveService.Status.OK and gs_bad.weather9.is_default(), "S9 save: a malformed weather_s9 block is refused")
	# a save without the block (every pre-Sprint 9 build) loads as the fresh clear window
	var legacy_gs := GameState1B.new(_db())
	legacy_gs.weather9 = null
	svc.delete_save()
	var wrote := svc.save(legacy_gs, false, true)
	var raw2: Dictionary = svc.read().get("data", {})
	var gs3 := GameState1B.new(_db())
	gs3.weather9.force_weather(WeatherS9.KIND_STARFALL, 5000)
	t.check(wrote and not raw2.has("weather_s9") and svc.load_into(gs3) == SaveService.Status.OK and gs3.weather9 != null and gs3.weather9.is_default(),
		"S9 save: an older save without the block loads clear")
	for fx in ["res://tests/fixtures/saves/save_v1_from_1b.json", "res://tests/fixtures/saves/save_v2_from_2a.json"]:
		if FileAccess.file_exists(fx):
			var fsvc := SaveService.new(path)
			fsvc.delete_save()
			var fw := FileAccess.open(path, FileAccess.WRITE)
			fw.store_string(FileAccess.get_file_as_string(fx))
			fw.close()
			var gfx := GameState1B.new(_db())
			t.check(fsvc.load_into(gfx) == SaveService.Status.OK and gfx.weather9.is_default(), "S9 save: legacy fixture %s loads with clear weather" % fx.get_file())
	svc.delete_save()


# --- 2. farming --------------------------------------------------------------------------------------------------------------

func _plot(gs: GameState1B, crop_seed: String) -> String:
	for iid in ["alien_wood", "bio_filament", "crystal_fragment", "basalt_core"]:
		gs.locker.add(iid, 6)
	var r: Dictionary = gs.s4s.place_utility("farm_plot", Vector3(4, 0, 6), "surface", gs.bag, gs.locker)
	if not bool(r.ok):
		return ""
	var uid := String(gs.s4s.placed_utilities[gs.s4s.placed_utilities.size() - 1].uid)
	gs.bag.add(crop_seed, 1)
	gs.farm.plant(uid, crop_seed, gs.bag)
	gs.bag.add("water_raw", 1)
	gs.farm.water(uid, gs.bag)
	return uid


func _test_crop_boost() -> void:
	var gs := GameState1B.new(_db())
	var uid := _plot(gs, "seed_glowroot")
	t.check(uid != "" and gs.farm.is_watered(uid), "S9 farm: a watered glowroot plot")
	gs.farm.tick_ms(10000, false)
	t.check(int(gs.farm.plots[uid].elapsed_ms) == 10000, "S9 farm: default growth stays exactly 1.0x")
	gs.farm.tick_ms(10000, false, 1500)
	t.check(int(gs.farm.plots[uid].elapsed_ms) == 25000, "S9 farm: growth_pm 1500 = (dt * 3) / 2", str(gs.farm.plots[uid].elapsed_ms))
	var before := int(gs.farm.plots[uid].elapsed_ms)
	gs.farm.tick_ms(1, false, 1500)
	gs.farm.tick_ms(1, false, 1500)
	t.check(int(gs.farm.plots[uid].elapsed_ms) == before + 3, "S9 farm: sub-ms remainders carry over (2 x 1 ms at 1.5x = 3 ms)")
	t.check(int(gs.farm.plots[uid].water_ms) == 100000 - 20002, "S9 farm: watering time still runs at real time")
	# through the game tick: clear 1.0x, spore rain 1.5x
	var gc := GameState1B.new(_db())
	var u1 := _plot(gc, "seed_glowroot")
	gc.tick(10.0)
	t.check(gc.weather9.kind == WeatherS9.KIND_CLEAR and int(gc.farm.plots[u1].elapsed_ms) == 10000, "S9 farm: GameState1B.tick in clear weather grows 1.0x",
		str(gc.farm.plots[u1].elapsed_ms))
	var gr := GameState1B.new(_db())
	var u2 := _plot(gr, "seed_glowroot")
	gr.weather9.force_weather(WeatherS9.KIND_SPORE_RAIN, 60000)
	gr.tick(10.0)
	t.check(int(gr.farm.plots[u2].elapsed_ms) == 15000 and gr.weather9.remaining_ms == 50000, "S9 farm: GameState1B.tick in spore rain grows 1.5x",
		str(gr.farm.plots[u2].elapsed_ms))
	var gsf := GameState1B.new(_db())
	var u3 := _plot(gsf, "seed_glowroot")
	gsf.weather9.force_weather(WeatherS9.KIND_STARFALL, 60000)
	gsf.tick(10.0)
	t.check(int(gsf.farm.plots[u3].elapsed_ms) == 10000, "S9 farm: starfall leaves growth at 1.0x")
	# away from the home planet the S9 weather does not run
	var gm := GameState1B.new(_db())
	gm.planet_id = Phase2BState.MOON
	gm.weather9.force_weather(WeatherS9.KIND_SPORE_RAIN, 60000)
	gm.tick(5.0)
	t.check(gm.weather9.remaining_ms == 60000, "S9 logic: the weather clock only runs on the home planet")


# --- 3. scene ------------------------------------------------------------------------------------------------------------------

func _point_lights() -> int:
	var n := 0
	for l in scene.find_children("*", "OmniLight3D", true, false):
		n += 1
	for l in scene.find_children("*", "SpotLight3D", true, false):
		n += 1
	return n


func _env() -> Environment:
	return (scene.get_node("WorldEnvironment") as WorldEnvironment).environment


func _test_scene_clear_idle() -> void:
	var wc: WeatherControllerS9 = scene.weather_ctl
	t.check(wc != null and state.weather9 != null, "S9 scene: the weather controller is attached")
	await _stand(Vector3(-26.0, 0.0, 26.0))
	t.check(state.location == "planet" and wc.surface_visible, "S9 scene: the explorer is out on the surface", state.location)
	t.check(state.weather9.kind == WeatherS9.KIND_CLEAR and wc.world_glow == 1.0 and wc.mega_glow == 1.0
		and WorldMeshBuilderS5.glow_material().albedo_color == Color.WHITE and MegafaunaMeshS7.glow_material().albedo_color == Color.WHITE,
		"S9 scene: clear weather leaves the shared glow materials untouched")
	t.check(not wc.fog_on() and not _env().fog_enabled and not wc.motes.emitting and scene.hud.weather_badge_text() == "",
		"S9 scene: clear weather has no fog, no motes and no badge")
	var w0 := wc.glow_writes
	var f0 := wc.fog_writes
	await t.physics_frames(30)
	t.check(wc.glow_writes == w0 and wc.fog_writes == f0, "S9 scene: idle clear weather writes no material or fog (no per-frame cost)")
	var lights := 0
	for l in wc.find_children("*", "Light3D", true, false):
		lights += 1
	var visuals := 0
	for v in wc.find_children("*", "MeshInstance3D", true, false) + wc.find_children("*", "Sprite3D", true, false):
		visuals += 1
	t.check(lights == 0 and visuals == 0, "S9 scene: the weather controller owns no light and no occluder candidate (particles + HUD only)")
	t.check(WorldMeshBuilderS5.glow_material().disable_fog and MegafaunaMeshS7.glow_material().disable_fog,
		"S9 scene: glowing landmarks cut through the spore mist (glow materials ignore fog)")


func _test_scene_spore_rain() -> void:
	var wc: WeatherControllerS9 = scene.weather_ctl
	var occ: OcclusionFadeController = scene.occlusion_ctl
	var lights0 := _point_lights()
	occ.refresh_candidates()
	state.planet.world_ms = int(float(state.planet.day_ms()) * 0.8)   # deep night
	scene.acquire_modal(&"s9_test_modal")
	state.weather9.force_weather(WeatherS9.KIND_SPORE_RAIN, 240000)
	await t.physics_frames(3)
	t.check(not occ._dirty, "S9 scene: spore rain (motes, fog, glow) triggers no occlusion rescan")
	t.check(wc.pending_toast().contains("Spore rain") and not wc.last_toast.contains("Spore rain"), "S9 scene: the change toast waits while a modal is open")
	scene.release_modal(&"s9_test_modal")
	var shown := false
	for i in 600:
		player.hp = player.max_hp   # (night wildlife may wander by while the test waits for a free toast slot)
		await t.physics_frame
		if wc.last_toast.contains("Spore rain"):
			shown = true
			break
	t.check(shown, "S9 scene: once the modal closes, a toast announces the spore rain")
	t.check(wc.world_glow > 1.2 and wc.mega_glow > wc.world_glow, "S9 scene: spore rain brightens the bioluminescence (giants most)",
		"%.3f / %.3f" % [wc.world_glow, wc.mega_glow])
	t.check(WorldMeshBuilderS5.glow_material().albedo_color.r > 1.2 and MegafaunaMeshS7.glow_material().albedo_color.r > 1.3,
		"S9 scene: the boost is on the two shared glow materials (crystals / ores / bushes and megafauna)")
	var night_glow := wc.mega_glow
	state.planet.world_ms = int(float(state.planet.day_ms()) * 1.1)   # misty dawn of the next day (the clock only moves forward)
	await t.physics_frames(2)
	t.check(wc.mega_glow < night_glow - 0.05, "S9 scene: the glow is stronger at night than at dawn", "%.3f < %.3f" % [wc.mega_glow, night_glow])
	var env := _env()
	t.check(wc.fog_on() and env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_density > 0.3,
		"S9 scene: the spore mist narrows distant sight (soft depth fog)", str(env.fog_density))
	t.check(wc.motes.emitting and scene.hud.weather_badge_text().contains("Spore Rain"), "S9 scene: falling spores and the cozy HUD badge", scene.hud.weather_badge_text())
	t.check(_point_lights() == lights0, "S9 scene: no OmniLight3D / SpotLight3D added by the weather")
	var writes := wc.glow_writes
	await t.physics_frames(20)
	t.check(wc.glow_writes == writes, "S9 scene: a steady event writes the materials only when the level moves")


func _test_scene_starfall_and_preset() -> void:
	var wc: WeatherControllerS9 = scene.weather_ctl
	var occ: OcclusionFadeController = scene.occlusion_ctl
	occ.refresh_candidates()
	state.planet.world_ms = int(float(state.planet.day_ms()) * 1.8)   # deep night again
	state.weather9.force_weather(WeatherS9.KIND_STARFALL, 240000)
	await t.physics_frames(3)
	t.check(not occ._dirty, "S9 scene: starfall triggers no occlusion rescan")
	t.check(not wc.fog_on() and not _env().fog_enabled, "S9 scene: starfall is a clear sky (the mist lifts)")
	t.check(wc.mega_glow > 1.6 and wc.motes.emitting and scene.hud.weather_badge_text().contains("Starfall"), "S9 scene: starfall glows brightest, with starlit motes",
		"%.3f" % wc.mega_glow)
	var settings: SettingsState = scene.menu_ui.settings
	var was := settings.graphics_preset
	settings.set_graphics_preset("low")
	await t.physics_frames(2)
	t.check(wc.motes.amount == int(WeatherControllerS9.MOTES_BY_PRESET.low) and wc.motes.amount <= 16, "S9 scene: graphics preset low caps the motes", str(wc.motes.amount))
	settings.set_graphics_preset("high")
	await t.physics_frames(2)
	t.check(wc.motes.amount == int(WeatherControllerS9.MOTES_BY_PRESET.high) and wc.motes.amount <= 96, "S9 scene: preset high uses the full (still light) count")
	settings.set_graphics_preset(was)
	await t.physics_frames(2)


func _test_scene_ship_and_l1() -> void:
	var wc: WeatherControllerS9 = scene.weather_ctl
	state.weather9.force_weather(WeatherS9.KIND_SPORE_RAIN, 600000)
	await t.physics_frames(2)
	t.check(wc.fog_on() and wc.motes.emitting, "S9 scene: spore mist on the surface before boarding")
	await _stand(scene.spawn.global_position)
	t.check(state.location == "ship", "S9 scene: the explorer is aboard", state.location)
	t.check(not wc.fog_on() and not _env().fog_enabled and not wc.motes.emitting and not wc.motes.visible,
		"S9 scene: aboard the ship the fog and the motes are off")
	t.check(wc.world_glow == 1.0 and wc.mega_glow == 1.0 and WorldMeshBuilderS5.glow_material().albedo_color == Color.WHITE,
		"S9 scene: aboard the ship the shared glow is back to normal")
	t.check(scene.hud.weather_badge_text().contains("Spore Rain"), "S9 scene: the HUD badge still reports the weather outside")
	await _stand(Vector3(-26.0, 0.0, 26.0))
	t.check(wc.fog_on() and wc.motes.emitting and wc.world_glow > 1.0, "S9 scene: back outside the weather returns")
	var ok: bool = scene.ug_ctl.travel_to_layer("underground_l1")
	await t.physics_frames(4)
	t.check(ok and state.ug.current_layer == "underground_l1", "S9 scene: down to L-1")
	t.check(not wc.surface_visible and not wc.fog_on() and not _env().fog_enabled and not wc.motes.emitting and wc.world_glow == 1.0,
		"S9 scene: in L-1 there is no spore mist, no falling motes and no weather glow")
	scene.ug_ctl.travel_to_layer("surface", Vector3(-26.0, 0.1, 26.0))
	await t.physics_frames(4)
	t.check(state.ug.current_layer == "surface" and wc.surface_visible and wc.fog_on() and wc.motes.emitting, "S9 scene: back on the surface the weather is restored")
	state.weather9.force_weather(WeatherS9.KIND_CLEAR, 60000)
	await t.physics_frames(3)
	t.check(not wc.fog_on() and not _env().fog_enabled and wc.world_glow == 1.0 and wc.mega_glow == 1.0 and not wc.motes.emitting
		and scene.hud.weather_badge_text() == "", "S9 scene: when the sky clears everything returns to the clear-night look")
