extends RefCounted
## asset_manifest.json loads, references real PNGs, and SpriteFrames follow the
## manifest frame order and timing.

const EXPECTED_ORDER := {
	"player_idle": ["player/idle_01", "player/idle_02"],
	"player_walk": ["player/walk_01", "player/walk_02", "player/walk_03", "player/walk_04"],
	"player_dash": ["player/dash_01", "player/dash_02", "player/dash_03"],
	"player_shoot": ["player/shoot_01", "player/shoot_02", "player/shoot_03"],
	"player_hit": ["player/hit_01", "player/hit_02", "player/hit_03"],
	"enemy_walk": ["enemy/walk_01", "enemy/walk_02", "enemy/walk_03", "enemy/walk_02"],
	"vfx_muzzle": ["fx/muzzle_01", "fx/muzzle_02"],
	"vfx_impact": ["fx/impact_01", "fx/impact_02"],
	"vfx_dash": ["fx/dash_01", "fx/dash_02"],
}


func run(t) -> void:
	var m := SpriteManifest.load_from(SpriteManifest.DEFAULT_PATH, false)
	t.check(m.is_valid(), "manifest parses and validates", ", ".join(m.errors))
	if not m.is_valid():
		return
	t.check(m.asset_keys().size() == 32, "manifest lists 32 frames", "got %d" % m.asset_keys().size())

	var missing := PackedStringArray()
	var bad_size := PackedStringArray()
	for key: String in m.asset_keys():
		var tex := m.texture(key)
		if tex == null:
			missing.append(key)
		elif Vector2(tex.get_size()) != m.canvas_px(key):
			bad_size.append("%s %s" % [key, tex.get_size()])
	t.check(missing.is_empty(), "every manifest PNG loads as Texture2D", ", ".join(missing))
	t.check(bad_size.is_empty(), "every PNG matches canvas_px 256x256", ", ".join(bad_size))

	for anim: String in EXPECTED_ORDER:
		t.check(Array(m.frame_keys(anim)) == EXPECTED_ORDER[anim], "frame order %s" % anim,
			str(m.frame_keys(anim)))

	for anim in ["enemy_idle", "enemy_windup", "enemy_lunge", "enemy_hit", "enemy_down"]:
		t.check(m.frame_keys(anim).size() == 1, "%s is a single held pose" % anim)

	# SpriteFrames: 10 FPS, relative duration = ms / 100.
	var frames := m.build_sprite_frames(["player_walk", "player_dash", "player_idle"], "player_")
	t.check(frames.has_animation(&"walk") and frames.has_animation(&"dash"), "SpriteFrames animations named without prefix")
	t.check(not frames.has_animation(&"default"), "no stray 'default' animation")
	t.near(frames.get_animation_speed(&"walk"), 10.0, 1e-6, "animation FPS = 10")
	t.near(frames.get_frame_duration(&"walk", 0), 1.1, 1e-5, "walk frame 110 ms -> 1.1")
	t.near(frames.get_frame_duration(&"dash", 1), 0.8, 1e-5, "dash_02 80 ms -> 0.8")
	t.check(frames.get_animation_loop(&"walk") and not frames.get_animation_loop(&"dash"), "loop flags from manifest")
	t.check(frames.get_frame_texture(&"walk", 2).resource_path.ends_with("walk_03.png"), "frame texture order matches file order")
	t.near(m.total_duration_sec("player_dash"), 0.18, 1e-6, "dash anim length matches 0.18 s dash")

	# Pivot -> centred-sprite offset.
	t.check(m.sprite_offset("player/idle_01") == Vector2(0, 104), "feet pivot [128,232] -> offset (0,104)")
	t.check(m.sprite_offset("fx/muzzle_01") == Vector2(94, 0), "muzzle pivot [34,128] -> offset (94,0)")
	t.check(m.sprite_offset("fx/dash_01") == Vector2(-94, 0), "dash streak pivot [222,128] -> offset (-94,0)")
	t.check(m.sprite_offset("fx/reticle_clear") == Vector2.ZERO, "reticle pivot centred")
	t.check(m.hud_texture("clear") != null and m.hud_texture("blocked") != null, "HUD reticle textures resolve")

	# Broken manifest fixture is rejected with readable errors.
	var bad_text := FileAccess.get_file_as_string("res://tests/fixtures/manifest_broken.json")
	var bad := SpriteManifest.from_dictionary(JSON.parse_string(bad_text))
	t.check(not bad.is_valid(), "broken manifest fixture rejected")
	t.check(bad.errors.size() >= 3, "broken manifest reports each problem", ", ".join(bad.errors))
