extends RefCounted
const Camp := preload("res://experiments/phase_2c/camp.tscn")

func walk_north(t, frames: int) -> void:
	Input.action_press("move_up")
	await t.physics_frames(frames)
	Input.action_release("move_up")
	await t.physics_frames(1)

func press(t, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	t.root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	t.root.push_input(event, true)
	await t.physics_frames(2)

func run(t) -> void:
	var camp := Camp.instantiate()
	t.root.add_child(camp)
	await t.physics_frames(2)
	await press(t, KEY_R)
	t.check(camp.rules.inventory.cells == 0, "cache cannot be raided from spawn")
	camp.player.position = Vector3(6, 0, 3)
	await walk_north(t, 100)
	t.check(camp.player.position.z < -3 and not camp.rules.powered, "neutral visitor walks around camp")
	camp.player.position = Vector3(0, 0, 0)
	await walk_north(t, 60)
	t.check(camp.player.position.z > -2, "closed gate blocks direct crossing")
	camp.player.position = Vector3(-3, 0, 2.2)
	await press(t, KEY_E)
	t.check(camp.rules.powered and camp.get_node("Gate/Solid").disabled, "generator interaction opens physical shortcut")
	camp.player.position = Vector3(0, 0, 0)
	await walk_north(t, 60)
	t.check(camp.player.position.z < -3, "player crosses repaired gate")
	camp.player.position = Vector3(0, 0, 3.2)
	await press(t, KEY_E)
	await press(t, KEY_T)
	camp.player.position = Vector3(3, 0, 2.2)
	await press(t, KEY_R)
	t.check(camp.rules.inventory == {"scrap":1,"cells":6}, "station inputs grant reward, trade and loot")
	camp.free()
