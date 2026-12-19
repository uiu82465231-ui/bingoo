extends "res://tests/integration/test_forest_landing.gd"
## Phase 4V V8 audio: 8 buses + sends, per-bus volumes applied and persisted, routing of every synth kind,
## per-bus voice limits / repeat guard, Music Director context precedence, crossfade without duplicate
## players, victory hold, seamless placeholder loops, and the Settings volume rows.

const T_SAVE := "user://test_saves/audio_4v.json"
const T_SET := "user://test_saves/settings_audio_4v.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_buses_and_settings()
	_voices()
	_pick()
	_loops()
	await _boot()
	scene.save_path = T_SAVE
	scene.saver = SaveService.new(T_SAVE)
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _director()
	await _settings_ui()
	SfxSynth.reset_voices()
	scene.queue_free()
	await t.process_frame


func _buses_and_settings() -> void:
	AudioBuses4V.ensure()
	AudioBuses4V.ensure()
	var names := []
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	var ok := true
	for b in AudioBuses4V.BUSES:
		ok = ok and names.count(b) == 1
	t.check(ok and AudioServer.bus_count == 8, "8 buses exist once each (ensure is idempotent)", str(names))
	t.check(AudioServer.get_bus_send(AudioServer.get_bus_index("Combat")) == &"SFX" and AudioServer.get_bus_send(AudioServer.get_bus_index("Music")) == &"Master", "Combat/Creature/Industrial send into SFX; Music into Master")
	var s := SettingsState.new(T_SET)
	s.set_volume("Music", 0)
	s.set_volume("Combat", 50)
	s.set_volume("Industrial", 130)
	s.apply_to_engine()
	t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Music at 0% mutes the Music bus")
	t.check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Combat")) - (-6.02)) < 0.05, "Combat at 50% = -6 dB")
	t.check(s.industrial_vol == 100, "volumes clamp to 0..100")
	t.check(s.save(), "settings save")
	var s2 := SettingsState.new(T_SET)
	t.check(s2.load_saved() and s2.music_vol == 0 and s2.combat_vol == 50, "per-bus volumes persist")
	var old := SettingsState.new(T_SET)
	old.load_dict({"version": 1, "master_vol": 60, "sfx_vol": 40})
	t.check(old.master_vol == 60 and old.combat_vol == 85 and old.creature_vol == 80, "a 4Q/4U settings file (no sub-bus fields) loads with defaults")
	var d := SettingsState.new(T_SET)
	d.apply_to_engine()
	var routes := {&"wpn_pulse": "Combat", &"gdn_vespara_warn": "Combat", &"hit_wood": "Combat", &"ui_click": "UI",
		&"ambient_rain": "Ambient", &"lumen_chime": "Creature", &"capture": "Creature", &"machine_hum": "Industrial",
		&"craft_done": "Industrial", &"discovery": "SFX", &"deposit": "SFX", &"raid_alarm": "Combat"}
	var bad := []
	for k in routes:
		if AudioBuses4V.bus_for_kind(k) != routes[k]:
			bad.append(k)
	t.check(bad.is_empty(), "synth kinds route to their buses", str(bad))


func _voices() -> void:
	SfxSynth.reset_voices()
	var d0 := SfxSynth.dropped
	var adm := 0
	for k in [&"wpn_pulse", &"wpn_arc", &"wpn_blade", &"wpn_lance", &"wpn_tidal", &"wpn_venom"]:
		if SfxSynth.admit(k, "Combat", 1000):
			adm += 1
	t.check(adm == 5 and SfxSynth.dropped == d0 + 1, "Combat bus holds 5 voices; the 6th is dropped")
	var full := SfxSynth.admit(&"ui_click", "UI", 1000) and SfxSynth.admit(&"ui_open", "UI", 1000)
	t.check(not SfxSynth.admit(&"ui_close", "UI", 1000), "UI bus holds 2 voices")
	full = full and SfxSynth.admit(&"discovery", "SFX", 1000)
	t.check(full and SfxSynth.active_voices() == 8 and not SfxSynth.admit(&"pod_open", "SFX", 1000), "8 voices in total across buses, then refused")
	SfxSynth.reset_voices()
	var g0 := SfxSynth.guarded
	SfxSynth.admit(&"wpn_shotgun", "Combat", 2000)
	t.check(not SfxSynth.admit(&"wpn_shotgun", "Combat", 2020) and SfxSynth.guarded == g0 + 1, "the same kind within 45 ms is not stacked (multi-ray shotgun)")
	t.check(SfxSynth.admit(&"wpn_shotgun", "Combat", 2100), "and plays again after the guard")
	SfxSynth.release("Combat")
	SfxSynth.release("Combat")
	SfxSynth.release("Combat")
	t.check(SfxSynth.active_voices() == 0, "voices never go negative")
	SfxSynth.reset_voices()


func _pick() -> void:
	var P := MusicDirector4V
	t.check(P.pick({"menu": true, "guardian": true, "underwater": true}) == "main_menu", "menu wins over everything")
	t.check(P.pick({"victory_left": 2.0, "guardian": true}) == "victory", "victory hold wins over a (new) fight")
	t.check(P.pick({"guardian": true, "underwater": true}) == "guardian_combat", "Guardian fight wins over location")
	t.check(P.pick({"underwater": true, "underground": true}) == "underwater" and P.pick({"underground": true, "ship": true}) == "underground", "underwater > underground > ship")
	t.check(P.pick({"ship": true, "biome": "crystal_highlands"}) == "ship_hub", "ship hub over biome")
	t.check(P.pick({"biome": "biolum_wetlands"}) == "wetlands" and P.pick({"biome": "spore_moon"}) == "wetlands" and P.pick({"biome": "crystal_highlands"}) == "crystal_highlands" and P.pick({}) == "forest", "biome contexts")
	t.check(P.ambience_for({"menu": true, "guardian": true, "biome": "crystal_highlands"}) == "crystal_highlands", "ambience follows the location even under menu / fight music")
	var fs := FrontierState.new(null)
	t.check(P.biome_at(fs, Vector3(10, 0, 5)) == "giant_root_forest" and P.biome_at(fs, Vector3(44, 0, 5)) == "giant_root_forest"
		and P.biome_at(fs, Vector3(60, 0, 5)) == "biolum_wetlands" and P.biome_at(fs, Vector3(76, 0, 5)) == "crystal_highlands", "Frontier band: forest / wetlands / highlands chunks")
	t.check(P.CONTEXTS.size() == 9 and P.RECIPES.size() == 9 and P.AMB_RECIPES.size() == 6, "9 music contexts, 6 ambiences")


func _loops() -> void:
	var md := MusicDirector4V.new()
	var t0 := Time.get_ticks_msec()
	var w := md.build_now("m:forest")
	var ms := Time.get_ticks_msec() - t0
	var n := int(MusicDirector4V.LOOP_S * MusicDirector4V.RATE)
	t.check(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_end == n and w.data.size() == n * 2, "placeholder loop: %d samples, loops forward" % n)
	var first := w.data.decode_s16(0)
	var last := w.data.decode_s16((n - 1) * 2)
	var jump := absi(first - last)
	t.check(jump < 3000, "loop seam is continuous (|last-first| = %d of 32767)" % jump)
	var peak := 0
	for i in range(0, n * 2, 64):
		peak = maxi(peak, absi(w.data.decode_s16(i)))
	t.check(peak > 15000 and peak <= 26500, "normalised to ~0.7 peak (%d)" % peak)
	var a := md.build_now("a:underwater")
	t.check(a.loop_end == n and absi(a.data.decode_s16(0) - a.data.decode_s16((n - 1) * 2)) < 3000, "ambience loop seam continuous")
	t.check(true, "one 8 s loop builds in %d ms (spread over ~%d frames in game)" % [ms, ceili(float(n) / MusicDirector4V.GEN_CHUNK)])
	md.free()


func _director() -> void:
	var m: MusicDirector4V = scene.music
	t.check(m != null and m.get_child_count() == 4, "the scene has one director with 4 players")
	await _frames(3)
	var home := "ship_hub" if state.location == "ship" else "forest"
	t.check(m.context == home and m.ambience == home, "start (%s): %s music + ambience" % [state.location, home], str(m.report()))
	_place(Vector3(4.0, 0, 4.8), Vector3(5.0, 0, 4.8))
	await t.physics_frames(4)
	await _frames(2)
	t.check(state.location == "planet" and m.context == "forest" and m.ambience == "forest", "out on the landing: forest music + forest ambience", str(m.report()))
	var sw := m.switches
	await _frames(30)
	t.check(m.switches == sw, "no switching while nothing changes")
	scene.menu_ui.open("main")
	await _frames(2)
	t.check(m.context == "main_menu" and m.ambience == "forest", "menu open: Main Menu music, ambience stays")
	scene.menu_ui.close()
	await _frames(2)
	t.check(m.context == "forest", "menu closed: back to forest")
	state.uw.diving = true
	await _frames(2)
	t.check(m.context == "underwater" and m.ambience == "underwater", "diving: underwater music + ambience")
	state.uw.diving = false
	await _frames(2)
	m.on_victory("vespara")
	await _frames(2)
	t.check(m.context == "victory", "a Guardian defeat holds the victory cue")
	m.victory_left = 0.01
	await _frames(3)
	t.check(m.context == "forest", "then the location music returns")
	# Many switches: still exactly 4 players, gains settle to one front player per layer.
	for i in 12:
		m.request_music(["forest", "wetlands", "guardian_combat"][i % 3])
		m.tick(0.05)
	for i in 40:
		m.tick(0.25)
	var r := m.report()
	t.check(m.get_child_count() == 4 and int(r.players) == 4, "12 rapid switches: still 4 players (no duplicate instances)")
	var mg: Array = r.music_gain
	t.check((float(mg[0]) == 1.0 and float(mg[1]) == 0.0) or (float(mg[0]) == 0.0 and float(mg[1]) == 1.0), "crossfade settles: one music player up, the other silent", str(mg))
	t.check(String(r.music_source).begins_with("silent") or String(r.music_source) in ["synth placeholder", "track"], "source reported (%s)" % r.music_source)
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var paused := bool(m.report().focus_paused)
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.check(paused and not bool(m.report().focus_paused), "focus loss pauses music + ambience; focus back resumes")
	# A real boss: engaged -> combat music; its defeated signal -> victory.
	var b := GuardianBoss.new()
	b.guardian_id = "vespara"
	scene.add_child(b)
	b.boss_state = GuardianBoss.BossState.COMBAT
	scene.guardian_ctl.active_boss = b
	# 4W-01A: tick the director right after the assignment. GuardianController.tick (physics) re-picks
	# active_boss from its own registered bosses every step, and this hand-made boss is not registered, so
	# waiting frames raced the physics step (flaky at 95243c2 too: ~1 in 8 runs). Same assertion, no race.
	m.tick(1.0 / 60.0)
	t.check(m.context == "guardian_combat", "an engaged Guardian switches to Guardian Combat", "%s state=%d menu=%s" % [str(m.report()), int(b.boss_state) if is_instance_valid(b) else -1, str(scene.menu_ui.is_open)])
	b.defeated.emit("vespara")
	b.boss_state = GuardianBoss.BossState.DEFEATED
	await _frames(2)
	t.check(m.context == "victory" and m.victory_left > 6.0, "its defeated signal starts the victory hold")
	scene.guardian_ctl.active_boss = null
	b.queue_free()
	m.victory_left = 0.0
	await _frames(2)


func _settings_ui() -> void:
	var mu: MainMenuOverlay = scene.menu_ui
	mu.settings.path = T_SET
	mu.open("settings")
	await _frames(1)
	var found := 0
	for b in AudioBuses4V.BUSES:
		for dir in ["down", "up"]:
			var nm := "Menu_vol_%s" % dir if b == "Master" else "Menu_vol_%s_%s" % [b.to_lower(), dir]
			if mu.find_child(nm, true, false) != null:
				found += 1
	t.check(found == 16, "Settings shows -/+ for all 8 buses (Master keeps Menu_vol_down/up)", "%d" % found)
	var before := mu.settings.ambient_vol
	(mu.find_child("Menu_vol_ambient_down", true, false) as Button).pressed.emit()
	await _frames(1)
	var amb_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambient"))
	t.check(mu.settings.ambient_vol == before - 10 and absf(amb_db - linear_to_db(float(before - 10) / 100.0)) < 0.05, "Ambient -10% applies to the bus at once")
	var s2 := SettingsState.new(T_SET)
	t.check(s2.load_saved() and s2.ambient_vol == before - 10, "and is saved")
	mu.close()
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await t.process_frame
