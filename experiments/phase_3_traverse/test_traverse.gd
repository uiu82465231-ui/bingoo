extends SceneTree

const Scene = preload("res://experiments/phase_3_traverse/traverse.tscn")
var lab
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	lab = Scene.instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	await _move(Vector2.ZERO, 8)
	_check(lab.player.is_on_floor(), "spawn lands on west bank")
	_check(not lab.interact(), "fruit outside interaction range")
	await _move(Vector2.RIGHT, 28)
	_check(lab.interact() and lab.supplies.ingredients[&"fruit"] == 1, "gather fruit")
	_check(not lab.interact(), "fruit cannot be gathered again")
	_check(not lab.craft_at_camp(), "cannot craft away from camp")
	await _move(Vector2.RIGHT, 85)
	_check(lab.swimming, "enter swim mode on river")
	var river_x: float = lab.player.position.x
	await _move(Vector2.RIGHT, 30)
	_check(lab.player.position.x > river_x + 0.7 and lab.player.position.y > -0.25,
		"swim advances at the surface")
	await _move(Vector2.RIGHT, 150)
	_check(not lab.swimming and lab.player.is_on_floor() and lab.player.position.x > 3.5,
		"exit river onto east bank")
	_check(lab.interact() and lab.supplies.ingredients[&"water"] == 1, "gather spring water")
	await _move(Vector2.RIGHT, 28)
	await _move(Vector2.UP, 100)
	_check(lab.interact() and lab.climbing, "reach and use lower ladder")
	await _move(Vector2.RIGHT, 91)
	_check(not lab.climbing and lab.player.position.y > 2.35 and lab.player.is_on_floor(),
		"climb overrides input and reaches upper deck")
	await _move(Vector2.UP, 15)
	_check(lab.craft_at_camp() and lab.supplies.rations == 1, "craft trail ration at lookout")
	_check(lab.supplies.ingredients[&"fruit"] == 0 and lab.supplies.ingredients[&"water"] == 0,
		"craft consumes both inputs")
	_check(not lab.craft_at_camp(), "cannot craft again with empty supplies")
	var food_before: float = lab.supplies.hunger
	var water_before: float = lab.supplies.thirst
	_check(lab.eat_ration() and lab.supplies.rations == 0 and lab.supplies.hunger > food_before
		and lab.supplies.thirst > water_before, "ration replenishes both needs")
	_check(not lab.eat_ration(), "cannot consume a missing ration")
	await _move(Vector2.DOWN, 10)
	_check(lab.interact() and lab.climbing, "start descent on upper ladder")
	await _move(Vector2.ZERO, 97)
	_check(not lab.climbing and lab.player.position.y < 0.10 and lab.player.is_on_floor(),
		"descend and reach east bank")
	lab.supplies.tick(1000.0)
	_check(lab.supplies.hunger == 0.0 and lab.supplies.thirst == 0.0,
		"needs decay and clamp to zero")
	var east_z: float = lab.player.position.z
	await _move(Vector2.DOWN, 30)
	_check(lab.player.position.z - east_z < 1.60 and lab.player.position.z - east_z > 1.3,
		"depleted needs reduce speed")
	await _move(Vector2.LEFT, 400)
	_check(lab.player.position.x < -4.0 and lab.player.is_on_floor(),
		"return across river to the west bank")
	print("PHASE 3 TRAVERSE PASSED %d FAILED %d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _move(direction: Vector2, frames: int) -> void:
	for frame in range(frames):
		await physics_frame
		lab.step_player(direction, 1.0 / 60.0)


func _check(result: bool, label: String) -> void:
	if result:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label, " at ", lab.player.position)
