extends Node3D

const Supplies = preload("res://experiments/phase_3_traverse/supplies.gd")
const PLAYER_START := Vector3(-9.0, 0.06, 2.0)
const LOWER_LADDER := Vector3(8.0, 0.04, -5.3)
const UPPER_LADDER := Vector3(8.0, 2.44, -7.35)
const FRUIT := Vector3(-7.0, 0.0, 2.0)
const SPRING := Vector3(5.7, 0.0, 2.0)
const CAMP := Vector3(8.0, 2.4, -9.05)
const CAMERA_OFFSET := Vector3(0.0, 13.0, 13.0)
const USE_DISTANCE := 1.65

var supplies := Supplies.new()
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var fruit_mesh: Node3D
var spring_mesh: Node3D
var movement_input := Vector2.ZERO
var swimming := false
var climbing := false
var climb_progress := 0.0
var climb_up := true
var message := "Gather fruit, swim to the spring, then climb to the camp."


func _ready() -> void:
	_build_world()
	_build_player()
	_build_hud()


func _physics_process(delta: float) -> void:
	movement_input = Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) -
			float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) -
			float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	step_player(movement_input, delta)
	supplies.tick(delta)
	camera.global_position = player.global_position + CAMERA_OFFSET
	_update_hud()


func step_player(move_input: Vector2, delta: float) -> void:
	if climbing:
		_step_climb(delta)
		return
	var p := player.global_position
	swimming = absf(p.x) < 3.0 and absf(p.z) < 8.0 and p.y < 0.8
	var speed := 2.35 if swimming else 4.3
	if supplies.hunger <= 0.0 or supplies.thirst <= 0.0:
		speed *= 0.68
	var move := move_input.limit_length() * speed
	player.velocity.x = move.x
	player.velocity.z = move.y
	if swimming:
		player.velocity.y = clampf((0.035 - p.y) * 9.0, -2.0, 3.0)
	else:
		player.velocity.y = maxf(-22.0, player.velocity.y - 14.0 * delta)
	player.move_and_slide()
	if player.global_position.y < -5.0:
		player.global_position = PLAYER_START
		player.velocity = Vector3.ZERO
		message = "Returned to the trailhead."


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_E:
			interact()
		KEY_C:
			craft_at_camp()
		KEY_R:
			eat_ration()


func interact() -> bool:
	if climbing:
		return false
	if _near(FRUIT) and supplies.collect(&"fruit_west"):
		fruit_mesh.hide()
		message = "Gathered a forest fruit."
		return true
	if _near(SPRING) and supplies.collect(&"spring_east"):
		spring_mesh.hide()
		message = "Collected clean spring water."
		return true
	if _near(LOWER_LADDER, 1.05) or _near(UPPER_LADDER, 1.05):
		climb_up = _near(LOWER_LADDER, 1.05)
		climbing = true
		climb_progress = 0.0
		player.velocity = Vector3.ZERO
		message = "Climbing the lookout ladder."
		return true
	return false


func craft_at_camp() -> bool:
	if climbing or not _near(CAMP):
		message = "Craft at the lookout camp."
		return false
	if not supplies.craft():
		message = "A ration needs one fruit and one clean water."
		return false
	message = "Crafted a trail ration. Press R to eat."
	return true


func eat_ration() -> bool:
	if climbing or not supplies.consume():
		return false
	message = "Trail ration restored food and water."
	return true


func _step_climb(delta: float) -> void:
	climb_progress = minf(1.0, climb_progress + delta / 1.45)
	var t := climb_progress if climb_up else 1.0 - climb_progress
	# Lift beside the deck before moving through the mouth of the ladder.
	if t < 0.65:
		player.global_position = LOWER_LADDER.lerp(
			Vector3(LOWER_LADDER.x, UPPER_LADDER.y, LOWER_LADDER.z), t / 0.65
		)
	else:
		player.global_position = Vector3(LOWER_LADDER.x, UPPER_LADDER.y, LOWER_LADDER.z).lerp(
			UPPER_LADDER, (t - 0.65) / 0.35
		)
	if climb_progress >= 1.0:
		climbing = false
		message = "Reached the lookout camp." if climb_up else "Back on the east bank."


func _near(point: Vector3, distance := USE_DISTANCE) -> bool:
	return player.global_position.distance_to(point) <= distance


func _update_hud() -> void:
	var hint := ""
	if not climbing:
		var can_gather_fruit := _near(FRUIT) and not supplies.harvested.has(&"fruit_west")
		var can_gather_water := _near(SPRING) and not supplies.harvested.has(&"spring_east")
		if can_gather_fruit or can_gather_water:
			hint = "   [E] Gather"
		elif _near(LOWER_LADDER, 1.05) or _near(UPPER_LADDER, 1.05):
			hint = "   [E] Climb"
		elif _near(CAMP):
			hint = "   [C] Craft"
	var activity := "CLIMB" if climbing else ("SWIM" if swimming else "WALK")
	var status := "%s%s    Food %d    Water %d    Fruit %d    Spring water %d    Rations %d" % [
			activity, hint, ceili(supplies.hunger), ceili(supplies.thirst),
			supplies.ingredients[&"fruit"], supplies.ingredients[&"water"], supplies.rations
	]
	hud.text = "\n".join([
		"STARLiT   /   First planet traversal lab", status, message,
		"WASD / arrows move    E use    C craft    R eat"
	])


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color("#0b1624e8")
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_bottom = 112.0
	hud = Label.new()
	hud.position = Vector2(18, 10)
	hud.add_theme_font_size_override("font_size", 18)
	panel.add_child(hud)
	_update_hud()


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Explorer"
	player.collision_layer = 2
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	add_child(player)
	player.position = PLAYER_START
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.18
	collision.shape = capsule
	collision.position.y = 0.59
	player.add_child(collision)
	_box(player, Vector3(0.0, 0.65, 0.0), Vector3(0.50, 0.72, 0.50), Color("#e6a45c"))
	_box(player, Vector3(0.0, 1.14, 0.0), Vector3(0.58, 0.42, 0.56), Color("#f0e6d0"))
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 19.0
	add_child(camera)
	camera.position = PLAYER_START + CAMERA_OFFSET
	camera.look_at(PLAYER_START)
	camera.current = true


func _build_world() -> void:
	RenderingServer.set_default_clear_color(Color("#101d2a"))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-54, -30, 0)
	light.light_energy = 1.2
	add_child(light)
	var ambience := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101d2a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bbccea")
	environment.ambient_light_energy = 0.61
	ambience.environment = environment
	add_child(ambience)
	_box(self, Vector3(-8, -0.5, 0), Vector3(10, 1, 16), Color("#385947"), true)
	_box(self, Vector3(9, -0.5, 0), Vector3(12, 1, 16), Color("#4a5e47"), true)
	_box(self, Vector3(0, -1.7, 0), Vector3(6, 1, 16), Color("#264354"), true)
	_box(self, Vector3(0, -0.23, 0), Vector3(6, 0.08, 16), Color("#2b9dad"))
	for z in range(-7, 8, 2):
		_box(self, Vector3(0.2 * sin(float(z)), -0.17, z), Vector3(5.5, 0.02, 0.04), Color("#70c7c8"))
	_box(self, Vector3(8, 2.19, -8.6), Vector3(5, 0.42, 4.2), Color("#797f63"), true)
	_box(self, Vector3(6.05, 1.0, -9.4), Vector3(0.4, 2.0, 0.4), Color("#4a5949"))
	_box(self, Vector3(9.95, 1.0, -9.4), Vector3(0.4, 2.0, 0.4), Color("#4a5949"))
	for x in [7.66, 8.34]:
		_box(self, Vector3(x, 1.22, -5.75), Vector3(0.09, 2.52, 0.12), Color("#8d6d4d"))
	for rung in range(1, 8):
		_box(self, Vector3(8, rung * 0.3, -5.75), Vector3(0.71, 0.075, 0.09), Color("#c29355"))
	_box(self, CAMP + Vector3(0, 0.36, -0.65), Vector3(1.55, 0.72, 0.68), Color("#c18b59"))
	fruit_mesh = _box(self, FRUIT + Vector3(0, 0.26, 0), Vector3(0.48, 0.52, 0.48), Color("#edaa66"))
	spring_mesh = _box(self, SPRING + Vector3(0, 0.25, 0), Vector3(0.62, 0.5, 0.62), Color("#6de2cf"))
	for point in [Vector2(-11, -4), Vector2(-8, -3), Vector2(-12, 4), Vector2(12, -3), Vector2(12, 6)]:
		var ground := Vector3(point.x, 0, point.y)
		_box(self, ground + Vector3.UP, Vector3(0.46, 2, 0.46), Color("#61534a"), true)
		_box(self, ground + Vector3.UP * 2.15, Vector3(1.65, 0.9, 1.65), Color("#3a7568"))
	_marker(FRUIT + Vector3.UP * 0.85, "FRUIT")
	_marker(SPRING + Vector3.UP * 0.85, "SPRING")
	_marker(LOWER_LADDER + Vector3.UP * 1.3, "LOOKOUT LADDER")
	_marker(CAMP + Vector3.UP * 1.25, "CRAFT CAMP")


func _marker(point: Vector3, caption: String) -> void:
	var label := Label3D.new()
	label.text = caption
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.007
	add_child(label)
	label.position = point


func _box(parent: Node3D, point: Vector3, size: Vector3, color: Color, solid := false) -> Node3D:
	var anchor: Node3D = StaticBody3D.new() if solid else Node3D.new()
	parent.add_child(anchor)
	anchor.position = point
	var box := BoxMesh.new()
	box.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = box
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	visual.material_override = paint
	anchor.add_child(visual)
	if solid:
		var hull := BoxShape3D.new()
		hull.size = size
		var collision := CollisionShape3D.new()
		collision.shape = hull
		anchor.add_child(collision)
	return anchor
