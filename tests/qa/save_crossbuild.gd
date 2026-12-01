extends SceneTree
## Cross-build save check (headless):
##   STARLIT_QA_MODE=write godot --headless --path <old build checkout> --script res://tests/qa/save_crossbuild.gd
##   STARLIT_QA_MODE=read  godot --headless --path <new build checkout> --script res://tests/qa/save_crossbuild.gd
## write: loads the lookout fixture (Emberling following, Lumen on Work), walks to the River Glade bank, picks the east fruit, saves to
##   user://test_saves/crossbuild_old.json and records the expected state.
## read: loads that save, compares position, bag, locker, pet/Emberling
##   status and route/survey progress; then saves again from this build
##   (crossbuild_new.json), reloads it in a fresh scene and compares again.
## The script lives outside both builds' test lists; copy it into the old
## checkout to run the write step. Prints PASS/FAIL lines.

const SCENE := "res://scenes/world/forest_landing.tscn"
const FIXTURE := "res://tests/fixtures/saves/save_v3_lookout_presurvey.json"
const OLD := "user://test_saves/crossbuild_old.json"
const NEW := "user://test_saves/crossbuild_new.json"
const EXPECT := "user://test_saves/crossbuild_expect.json"

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String, detail := "") -> void:
	if not ok:
		failed += 1
	print("%s %s%s" % ["PASS" if ok else "FAIL", what, (" — " + detail) if detail != "" else ""])


func _boot(path: String, load_it: bool) -> ForestLanding:
	var scene := (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = path
	scene.load_save_on_start = load_it
	scene.autosave = false
	scene.enemy_ai_enabled = false
	root.add_child(scene)
	current_scene = scene
	for i in 30:
		await physics_frame
	return scene


func _stacks(arr: Array) -> String:
	var out: Array = []
	for st in arr:
		out.append("%s:%d" % [st.item_id, int(st.count)])
	out.sort()
	return ",".join(out)


func _snapshot(scene: ForestLanding) -> Dictionary:
	var d := scene.debug_state()
	var pos: Array = d.pos
	return {
		"pos": "%.1f,%.1f,%.1f" % [pos[0], pos[1], pos[2]],
		"bag": _stacks(d.bag), "locker": _stacks(d.locker), "pet": d.pet,
		"ember": scene.state.p2.ember_status(), "ember_level": int(scene.state.p2.ember().get("level", 0)),
		"route": ",".join(d.route.gathered), "food": float(d.route.hunger), "water": float(d.route.thirst),
		"survey": d.survey.stage, "planet": d.p2b.planet,
	}


## Food and water keep draining on gameplay time while a scene boots, so
## they match within 1 point; everything else must be identical.
func _same(a: Dictionary, b: Dictionary, label: String) -> void:
	for k in a:
		var ok := absf(float(a[k]) - float(b.get(k, -99))) <= 1.0 if k in ["food", "water"] else (int(a[k]) == int(b.get(k, -1)) if k == "ember_level" else str(a[k]) == str(b.get(k)))
		_check(ok, "%s: %s" % [label, k], "%s vs %s" % [str(a[k]), str(b.get(k))])


func _run() -> void:
	InputSetup.ensure_actions()
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var mode := OS.get_environment("STARLIT_QA_MODE")
	if mode == "write":
		DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURE), ProjectSettings.globalize_path(OLD))
		var scene := await _boot(OLD, true)
		# Companions stay as in the fixture (Lumen on Work, Emberling
		# following): only one companion may follow, the loader rejects two.
		var p := scene.player
		p.use_sim_input = true
		p.use_sim_aim = true
		p.reset_to(Vector3(-8.8, 0.05, 10.7))
		p.sim_aim_point = Vector3(-9.6, 0, 10.7)
		for i in 30:
			await physics_frame
		scene.interact()   # pick the east fruit (route_fruit_a)
		for i in 30:
			await physics_frame
		_check(scene.save_game("qa"), "old build saved")
		var snap := _snapshot(scene)
		var f := FileAccess.open(EXPECT, FileAccess.WRITE)
		f.store_string(JSON.stringify(snap))
		f.close()
		print("expected: ", JSON.stringify(snap))
		scene.free()
	else:
		var expect: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPECT))
		var scene := await _boot(OLD, true)
		var got := _snapshot(scene)
		print("loaded old save: ", JSON.stringify(got))
		_same(expect, got, "old save in new build")
		# Write from this build, reload in a fresh scene.
		scene.save_path = NEW
		scene.saver = SaveService.new(NEW)
		_check(scene.save_game("qa"), "new build saved")
		scene.free()
		for i in 5:
			await physics_frame
		var again := await _boot(NEW, true)
		var got2 := _snapshot(again)
		print("reloaded new save: ", JSON.stringify(got2))
		_same(expect, got2, "new save reloaded")
		again.free()
	print("CROSSBUILD %s FAILED %d" % [mode, failed])
	quit(0 if failed == 0 else 1)
