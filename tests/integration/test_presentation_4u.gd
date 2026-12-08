extends "res://tests/integration/test_forest_landing.gd"
## Phase 4U presentation (U2 weapons, U4 telegraphs, U8 graphics presets, U9 audio triggers) in the main scene.
##   - the held weapon sprite follows the equipped primary weapon (7 families), shows in idle / walk / shoot,
##     hides while mining; muzzle flash + sparks take the family colour; firing requests the family sound;
##   - Guardian telegraphs: distinct shapes per Guardian (hexagon for Kryolith, claws for Vespara, wave ring for
##     Neravoss), the timing fill reaches full size at the attack moment, the node frees itself;
##   - Graphics Low / Medium / High change shadows / MSAA / particle count only (player speed, collision layers,
##     shot damage unchanged); the preset saves and loads; Guardian windups request their cue.

const P_SAVE := "user://test_saves/presentation_4u.json"
const SET_PATH := "user://test_saves/settings_4u.json"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	await _boot()
	scene.save_path = P_SAVE
	scene.saver = SaveService.new(P_SAVE)
	scene.saver.delete_save()
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _weapons()
	await _telegraphs()
	await _graphics()
	_settings_roundtrip()
	scene.saver.delete_save()
	scene.queue_free()
	await t.process_frame


func _weapons() -> void:
	var s4s: SandboxState4S = scene.state.s4s
	var vis: PlayerVisual = player.visual
	var all_ok := true
	var sound_ok := true
	var tint_ok := true
	for w in s4s.weapons():
		var wid := String(w.weapon_id)
		s4s.primary_weapon = wid
		await t.physics_frames(3)
		if vis.weapon_id != wid or vis._weapon_sprite.texture == null or vis._weapon_glow.texture == null:
			all_ok = false
		var kind: StringName = SfxSynth.WEAPON_KINDS[wid]
		var before := int(SfxSynth.requests.get(kind, 0))
		player.fire_cooldown.reset()
		player.fire_at(player.global_position + Vector3(0, 0.9, -4.0), true)
		await t.physics_frames(2)
		if int(SfxSynth.requests.get(kind, 0)) <= before:
			sound_ok = false
		var c: Array = w.get("color", [1, 1, 1])
		if absf(vis.weapon_color.r - float(c[0])) > 0.02 or absf(vis.weapon_color.g - float(c[1])) > 0.02:
			tint_ok = false
	t.check(all_ok, "held weapon sprite + glow follow the equipped primary weapon (7 families)")
	t.check(sound_ok, "each weapon family requests its own sound when fired")
	t.check(tint_ok, "muzzle flash / sparks take the weapon family colour")
	var kinds := {}
	for k in SfxSynth.WEAPON_KINDS.values():
		kinds[k] = true
	t.check(kinds.size() == 7, "7 distinct weapon sound kinds")
	s4s.primary_weapon = "pulse_rifle"
	await t.physics_frames(4)
	t.check(vis.weapon_visible and vis._weapon_sprite.visible, "weapon shown while standing / walking")
	vis.set_override(&"mine")
	await t.physics_frames(3)
	t.check(not vis._weapon_sprite.visible, "weapon hidden while mining (tool pose)")
	vis.set_override(&"")
	await t.physics_frames(3)
	t.check(vis._weapon_sprite.visible, "weapon back after mining")


func _telegraphs() -> void:
	var shapes := {}
	for gid in ["vespara", "kryolith", "neravoss"]:
		var root := ActionJuice.spawn_guardian_telegraph(scene, Vector3(0, 0, 18), 3.0, gid, Color(1, 0.3, 0.6), 0.5)
		await t.process_frame
		var fill := root.get_node("Fill") as MeshInstance3D
		var border := root.get_node("Border")
		shapes[gid] = "%d:%d:%s" % [(fill.mesh as CylinderMesh).radial_segments, border.get_child_count(), root.has_node("Wave")]
		var s0 := fill.scale.x
		await t.create_timer(0.45).timeout
		var s1 := fill.scale.x
		t.check(s0 < 0.3 and s1 > 0.85, "%s telegraph: timing fill grows to the border by the hit moment (%.2f -> %.2f)" % [gid, s0, s1])
		await t.create_timer(0.3).timeout
		t.check(not is_instance_valid(root), "%s telegraph frees itself after its time" % gid)
	t.check(shapes.vespara != shapes.kryolith and shapes.kryolith != shapes.neravoss and shapes.vespara != shapes.neravoss,
		"three Guardians, three different telegraph shapes (readable without colour)", str(shapes))
	t.check(String(shapes.kryolith).begins_with("6:"), "Kryolith telegraph is a hexagon")
	t.check(String(shapes.neravoss).ends_with("true"), "Neravoss telegraph has the outer wave ring")
	var cue_before := int(SfxSynth.requests.get(&"gdn_kryolith_warn", 0))
	SfxSynth.play_tone(scene, SfxSynth.GUARDIAN_CUES.kryolith)
	t.check(int(SfxSynth.requests.get(&"gdn_kryolith_warn", 0)) == cue_before + 1, "Guardian warning cue is a distinct sound kind")


func _graphics() -> void:
	var st: SettingsState = scene.menu_ui.settings
	var speed: float = player.move_speed if player.get("move_speed") != null else 0.0
	var layer: int = player.collision_layer
	var dmg: float = scene.state.s4s.effective_damage("pulse_rifle", 4.0)
	var results := {}
	for p in ["low", "medium", "high"]:
		st.set_graphics_preset(p)
		results[p] = st.apply_graphics(scene)
		await t.process_frame
	t.check(not bool(results.low.shadows) and bool(results.high.shadows) and float(results.low.particles) < float(results.high.particles),
		"Low turns sun shadows off and cuts particles; High has shadows and full particles", str(results))
	t.check(int(results.low.suns) > 0, "the preset reaches the scene's directional light(s)")
	st.set_graphics_preset("low")
	st.apply_graphics(scene)
	var scene_sun := scene.find_children("*", "DirectionalLight3D", true, false)
	t.check(not scene_sun.is_empty() and not (scene_sun[0] as DirectionalLight3D).shadow_enabled and is_equal_approx(ActionJuice.particle_scale, 0.4), "Low applied: shadows off, particle scale 0.4")
	t.check((player.get("move_speed") == null or is_equal_approx(player.move_speed, speed)) and player.collision_layer == layer
		and is_equal_approx(scene.state.s4s.effective_damage("pulse_rifle", 4.0), dmg), "presets never touch gameplay (speed, collision, damage)")
	st.set_graphics_preset("high")
	st.apply_graphics(scene)


func _settings_roundtrip() -> void:
	var a := SettingsState.new(SET_PATH)
	a.set_graphics_preset("medium")
	a.save()
	var b := SettingsState.new(SET_PATH)
	b.load_saved()
	t.check(b.graphics_preset == "medium" and b.particle_quality == "medium", "graphics preset saves and loads (sets particle quality)")
	b.load_dict({"graphics_preset": "ultra"})
	t.check(b.graphics_preset == "medium", "unknown preset ignored")
	DirAccess.remove_absolute(SET_PATH)
