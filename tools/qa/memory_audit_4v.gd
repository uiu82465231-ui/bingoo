extends SceneTree
## Phase 4V V0-02 memory audit: why does static RAM grow ~+2.6 MB over 100 reloads (4U soak)?
##   godot --headless --path . -s res://tools/qa/memory_audit_4v.gd [-- 300]
## Loads the 4U fixture (beacons, discoveries, cave wall) N times into the main scene. After a 10-load
## warm-up it samples every 25 loads: static RAM, nodes, orphan nodes, objects, resources, texture memory,
## AudioStreamPlayer count, SfxSynth cache size and how many replaced GameState1B objects are still alive
## (WeakRefs). Prints the growth per 100 loads for 10->100, 100->200 and 200->300 so a bounded cache
## (growth stops) is told apart from a leak (growth continues). Saves under user://test_saves/ only.

const SCENE := "res://scenes/world/forest_landing.tscn"
const SAVE := "user://test_saves/memory_audit_4v.json"
const FIX := "res://tests/fixtures/saves/save_v3_4u_start.json"

var scene: ForestLanding


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _sample(i: int, states: Array) -> Dictionary:
	var alive := 0
	for w in states:
		if (w as WeakRef).get_ref() != null:
			alive += 1
	var players := scene.find_children("*", "AudioStreamPlayer", true, false).size() + scene.find_children("*", "AudioStreamPlayer3D", true, false).size()
	return {
		"loads": i,
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"tex_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01),
		"audio_players": players,
		"sfx_cache": SfxSynth._cache.size(),
		"old_states_alive": alive,
	}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 300
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIX))
	f.close()
	scene = (load(SCENE) as PackedScene).instantiate() as ForestLanding
	scene.save_path = SAVE
	scene.load_save_on_start = false
	scene.autosave = false
	root.add_child(scene)
	current_scene = scene
	await _frames(10)
	scene.saver = SaveService.new(SAVE)
	var states: Array = []
	var samples: Array = []
	for i in range(1, n + 1):
		states.append(weakref(scene.state))
		scene.load_game()
		scene.save_locked = false
		await _frames(2)
		if i == 10 or i % 25 == 0:
			await _frames(4)
			var s := _sample(i, states)
			samples.append(s)
			print("sample ", JSON.stringify(s))
	var by := {}
	for s in samples:
		by[int(s.loads)] = s
	for pair in [[10, 100], [100, 200], [200, 300]]:
		if by.has(pair[0]) and by.has(pair[1]):
			var a: Dictionary = by[pair[0]]
			var b: Dictionary = by[pair[1]]
			var k := 100.0 / float(pair[1] - pair[0])
			print("growth %d->%d per100: static_mb %+.2f nodes %+d orphans %+d objects %+d resources %+d tex_mb %+.2f audio %+d sfx_cache %+d old_states_alive %d" % [
				pair[0], pair[1], (float(b.static_mb) - float(a.static_mb)) * k, int((int(b.nodes) - int(a.nodes)) * k),
				int((int(b.orphans) - int(a.orphans)) * k), int((int(b.objects) - int(a.objects)) * k), int((int(b.resources) - int(a.resources)) * k),
				(float(b.tex_mb) - float(a.tex_mb)) * k, int((int(b.audio_players) - int(a.audio_players)) * k), int((int(b.sfx_cache) - int(a.sfx_cache)) * k),
				int(b.old_states_alive)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0)
