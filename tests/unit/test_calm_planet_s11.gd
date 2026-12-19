extends RefCounted
## Sprint 11 "Calm Planet" rules in the main suite (no scene): zero keybinding collisions for the new keys, the calm tuning
## (S3 fauna, ambient wildlife, megafauna), the life_density multiplier, S3 drop caps, the camera / HUD settings fields.
## The scene checks (zoom / rotate / canopy fade / Explore HUD / density in the world / walk-in home) live in
## tests/qa/test_calm_planet_s11_qa.gd.

const LEGACY_SHARED := {"R": ["eat_ration", "reset_test"]}

var t


func run(runner) -> void:
	t = runner
	InputSetup.ensure_actions()
	var by_key := {}
	for a in InputMap.get_actions():
		if String(a).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				var k := OS.get_keycode_string((ev as InputEventKey).physical_keycode)
				var arr: Array = by_key.get(k, [])
				if not arr.has(String(a)):
					arr.append(String(a))
				by_key[k] = arr
			elif ev is InputEventMouseButton:
				t.check(not ((ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]), "S11 keys: %s is not on the mouse wheel" % String(a))
	var clashes := PackedStringArray()
	for k in by_key:
		var acts: Array = by_key[k]
		acts.sort()
		if acts.size() > 1 and not (LEGACY_SHARED.has(k) and acts == LEGACY_SHARED[k]):
			clashes.append("%s: %s" % [k, ", ".join(acts)])
	t.check(clashes.is_empty(), "S11 keys: no two actions share a key (only the documented 1A R pair)", ", ".join(clashes))
	for a in ["camera_rotate_left", "camera_rotate_right", "camera_zoom_in", "camera_zoom_out", "toggle_explore_hud"]:
		t.check(InputMap.has_action(a), "S11 keys: %s exists" % a)
	var sd := SurvivalS3Data.load_default()
	var ft: Dictionary = sd.data.fauna_tuning
	t.check(int(ft.spawn_chunk_permille) == 120 and int(ft.max_total) == 3 and int(ft.respawn_ms) == 900000 and int(ft.safe_chunk_radius) == 2,
		"S11 tuning: S3 fauna 120 permille, max 3, respawn 15 min, safe radius 2")
	t.check(FrontierController.MAX_WILDLIFE_TOTAL == 3 and MegafaunaS7.MAX_ACTIVE == 1 and is_equal_approx(LifeDensityS11.mult(), 1.0),
		"S11 tuning: ambient wildlife 3, megafauna 1, life_density 1.0")
	for sid in sd.fauna_ids():
		var g := 0
		var extra_ok := true
		for dr in sd.fauna(String(sid)).get("drops", []):
			var c := float((dr as Dictionary).chance)
			if c >= 1.0:
				g += int((dr as Dictionary).count)
			elif c > 0.25:
				extra_ok = false
		t.check(g <= 1 and extra_ok, "S11 drops: %s gives at most 1 guaranteed item, extras <= 25%%" % String(sid))
	LifeDensityS11.set_override(0.5)
	t.check(LifeDensityS11.scale_permille(120) == 60 and FrontierController.wildlife_cap() == 2, "S11 life_density scales chances and caps")
	LifeDensityS11.set_override(-1.0)
	var s := SettingsState.new("user://test_saves/s11_unit_settings.json")
	t.check(is_equal_approx(s.camera_zoom, 10.8) and not s.explore_hud and not s.quest_tracker_collapsed, "S11 settings: shipped defaults")
	s.load_dict({"camera_zoom": 3.0})
	t.check(is_equal_approx(s.camera_zoom, SettingsState.ZOOM_MIN), "S11 settings: zoom clamps to 10..26")
	s.load_dict({"camera_zoom": "x"})
	t.check(is_equal_approx(s.camera_zoom, SettingsState.ZOOM_MIN), "S11 settings: a non-number zoom is ignored")
	t.check(s.to_dict().has("camera_zoom") and s.to_dict().has("explore_hud") and s.to_dict().has("quest_tracker_collapsed"), "S11 settings: the new fields are saved")
