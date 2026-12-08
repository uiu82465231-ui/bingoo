extends SceneTree
## Phase 4V V9 UI resolution QA. For each window size: HUD at the landing (Guardian tracker, bag, minimap,
## objective, prompt), the Esc menu Settings screen (8 volume rows) and the Guardian tracker after one defeat.
## Checks that the HUD blocks lie inside the visible rect and do not overlap each other, and that the menu
## card fits. Writes PNGs + report.txt.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       -s res://tools/qa/ui_resolution_4v.gd -- <out_dir>

const SCENE := "res://scenes/world/forest_landing.tscn"
const SIZES := [Vector2i(800, 600), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]
const BLOCKS := ["LeftStack", "RightStack", "Objective", "Prompt"]

var scene: ForestLanding
var out_dir := "docs/screenshots/4v/ui"
var report: Array[String] = []
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = String(args[0])
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	InputSetup.ensure_actions()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = "user://test_saves/ui_res_4v.json"
	scene.load_save_on_start = false
	scene.autosave = false
	scene.hide_os_cursor = false
	root.add_child(scene)
	current_scene = scene
	await _frames(20)
	scene.player.reset_to(Vector3(4.0, 0.05, 4.8))
	scene.camera_rig.snap_to_target()
	for sz in SIZES:
		await _at_size(sz)
	report.append("RESULT: %s (%d issue(s))" % ["PASS" if fails == 0 else "FAIL", fails])
	var f := FileAccess.open(out_dir + "/report.txt", FileAccess.WRITE)
	f.store_string("\n".join(report) + "\n")
	f.close()
	print("\n".join(report))
	quit(0 if fails == 0 else 1)


func _at_size(sz: Vector2i) -> void:
	DisplayServer.window_set_size(sz)
	root.size = sz
	await _frames(8)
	var vis := scene.get_viewport().get_visible_rect()
	var tag := "%dx%d" % [sz.x, sz.y]
	report.append("== %s (logical %dx%d)" % [tag, int(vis.size.x), int(vis.size.y)])
	scene.state.guardians.reset()
	scene.hud.show_toast("Explorer Bag Expanded! Carrying capacity is now 8 slots (5 -> 8)", 4.0)
	scene.state.bag.slots = 8
	for i in 8:
		scene.state.bag.add(["ore_cyan", "ore_violet", "fruit_forest", "alien_wood", "water_clean", "survey_part", "egg_shard", "trail_ration"][i], 2)
	await _frames(6)
	_check_hud(tag, vis)
	await _shot("%s_hud" % tag)
	scene.state.guardians.records.vespara.discovered = true
	scene.state.guardians.records.vespara.defeated = true
	scene.state.guardians.records.vespara.reward_claimed = true
	scene.state.guardians.records.kryolith.discovered = true
	await _frames(4)
	var gs: Dictionary = scene.hud.guardian_summary
	_expect(int(gs.get("defeated", -1)) == 1 and String(gs.get("goal", "")).contains("Kryolith"), tag, "tracker shows 1/3 and next = Kryolith", str(gs.get("goal", "")))
	_check_hud(tag + " (1/3)", vis)
	await _shot("%s_guardians_1of3" % tag)
	scene.menu_ui.open("settings")
	await _frames(4)
	var card: Control = scene.menu_ui._card
	var r := card.get_global_rect()
	_expect(vis.grow(1.0).encloses(r), tag, "menu card inside the screen", str(r))
	var last: Control = scene.menu_ui.find_child("Menu_vol_industrial_up", true, false)
	_expect(last != null and last.is_visible_in_tree(), tag, "Settings: all 8 volume rows reachable", "")
	await _shot("%s_settings" % tag)
	scene.menu_ui.close()
	scene.state.bag.stacks.clear()
	await _frames(2)


func _check_hud(tag: String, vis: Rect2) -> void:
	var rects := {}
	for n in BLOCKS:
		var c := scene.hud.find_child(n, true, false) as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var r := _content_rect(c)
		rects[n] = r
		_expect(vis.grow(1.0).encloses(r), tag, "%s inside the screen" % n, str(r))
	var mb: Control = scene.menu_ui._menu_btn
	if mb != null and mb.is_visible_in_tree():
		rects["MenuButton"] = mb.get_global_rect()
	var blanks: Array = scene.hud.missing_icons.keys()
	_expect(blanks.is_empty(), tag, "every early-route bag item has icon art", str(blanks))
	for a in rects:
		for b in rects:
			if String(a) < String(b) and (rects[a] as Rect2).intersects(rects[b]):
				_expect(false, tag, "%s does not overlap %s" % [a, b], "%s vs %s" % [rects[a], rects[b]])


## Labels report their full box; use the text's real size so centred labels are judged by what is drawn.
func _content_rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label:
		var l := c as Label
		if l.text.strip_edges() == "":
			return Rect2(r.position, Vector2.ZERO)
		var font := l.get_theme_font("font")
		var fs := l.get_theme_font_size("font_size")
		var w := minf(r.size.x, font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, fs).x)
		var h := float(l.get_line_count()) * font.get_height(fs)
		return Rect2(r.position.x + (r.size.x - w) * 0.5, r.position.y, w, h)
	return r


func _expect(ok: bool, tag: String, what: String, detail: String) -> void:
	report.append("  %s %s%s" % ["ok  " if ok else "FAIL", what, "" if ok or detail == "" else " — " + detail])
	if not ok:
		fails += 1


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
