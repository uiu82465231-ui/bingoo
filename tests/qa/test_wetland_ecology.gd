extends SceneTree

var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1

func run() -> void:
	var packed := preload("res://scenes/world/biolum_wetlands.tscn")
	var pond = packed.instantiate()
	root.add_child(pond)
	pond.set_physics_process(false)
	check(pond.moths.size() == 3 and pond.lilies.size() == 4, "three moths find four lilies")
	pond._physics_process(0.1)
	check(pond.nectar[0] > 0 and pond.goals[0] != 0, "feeding consumes nectar and changes destination")
	var explorer := Node3D.new()
	root.add_child(explorer)
	explorer.add_to_group("player")
	explorer.position = pond.moths[0].position - Vector3(0.3, 0.2, 0)
	var before := explorer.position.distance_to(pond.moths[0].position)
	pond._physics_process(0.1)
	check(explorer.position.distance_to(pond.moths[0].position) > before, "approach makes moth flee")
	pond.moths.clear() # Isolate nectar regrowth without another visitor.
	pond._physics_process(9.1)
	check(pond.nectar[0] == 0, "spent lily replenishes")
	var old_moth = weakref(pond.get_child(-1))
	pond.free()
	check(old_moth.get_ref() == null, "unload frees wildlife")
	pond = packed.instantiate()
	root.add_child(pond)
	check(pond.moths.size() == 3, "return loads a single colony")
	quit(failed)
