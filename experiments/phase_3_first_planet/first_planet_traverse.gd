extends Node3D
## Phase 3 prototype: first-planet traverse on streamed chunks.
## Open first_planet_traverse.tscn and press F6 (project.godot is unchanged,
## so F5 still opens the main game).
##
## World layout is defined in world coordinates and every chunk builds only
## the part of each feature that lies inside it, so seams line up exactly:
##   river  x 9..15 (the x = 12 chunk seam runs down its middle), all z
##   lookout cliff x 17..23, z -18..-11.6 with its ladder on the south face;
##     the climb ends north of the z = -12 seam, so streaming runs mid-climb
##   fruit and spring sources with stable IDs; gathered IDs never respawn
## The 3 x 3 chunks around the explorer stay resident; others are freed.
## Separate save: user://phase3_first_planet_v1.json (K saves, F6 reloads).

const TrailState := preload("res://experiments/phase_3_first_planet/trail_state.gd")
const SIZE := 12.0
const RIVER_X := Vector2(9.0, 15.0)
const WATER_Y := -0.19
const SWIM_Y := 0.035
const BED_TOP := -1.2
const CLIFF := Rect2(17.0, -18.0, 6.0, 6.4)    # x 17..23, z -18..-11.6
const CLIFF_TOP := 2.4
const LADDER_FOOT := Vector3(20.0, 0.0, -11.15)
const LADDER_TOP := Vector3(20.0, CLIFF_TOP, -12.6)
const CAMP := Vector3(20.0, CLIFF_TOP, -15.6)
const PLAYER_START := Vector3(4.0, 0.06, 6.0)
const USE_DISTANCE := 1.65
const LADDER_DISTANCE := 1.05
const SOURCES := {
	"fruit_west_a": {"kind": "fruit", "pos": Vector3(3.0, 0.0, 3.0)},
	"fruit_west_b": {"kind": "fruit", "pos": Vector3(5.0, 0.0, -7.0)},
	"spring_east": {"kind": "water", "pos": Vector3(18.5, 0.0, 3.0)},
}
const CAMERA_OFFSET := Vector3(0.0, 13.0, 13.0)

@export var world_seed := 3104
var save_path := "user://phase3_first_planet_v1.json"
var state := TrailState.new()
var chunks := {}            # Vector2i -> Node3D
var loads := 0
var unloads := 0
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var swimming := false
var climbing := false
var climb_up := true
var climb_progress := 0.0
var message := "Gather fruit, swim the river, fill water at the spring, climb to the lookout camp."
var _cell := Vector2i(999999, 999999)


func _ready() -> void:
	InputSetup.ensure_actions()
	_build_environment()
	_build_player()
	_build_hud()
	if FileAccess.file_exists(save_path):
		var err := load_snapshot()
		message = "Loaded the traverse save." if err == "" else "Could not load save (%s): started fresh. File kept." % err
	stream()


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) -
			float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) -
			float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	step_player(input, delta)
	state.tick(delta)
	_update_hud()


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
		KEY_K:
			message = "Saved." if save_snapshot() else message


# --- World layout -----------------------------------------------------------------

static func in_river(x: float) -> bool:
	return x > RIVER_X.x and x < RIVER_X.y


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / SIZE), floori(p.z / SIZE))


func cell() -> Vector2i:
	return cell_of(player.global_position)


## Keep the 3 x 3 chunks around the explorer resident, free the rest.
func stream() -> void:
	var center := cell()
	_cell = center
	for key: Vector2i in chunks.keys():
		if absi(key.x - center.x) > 1 or absi(key.y - center.y) > 1:
			chunks[key].queue_free()
			chunks.erase(key)
			unloads += 1
	for z in range(-1, 2):
		for x in range(-1, 2):
			var key := center + Vector2i(x, z)
			if not chunks.has(key):
				_create_chunk(key)
				loads += 1


func _create_chunk(key: Vector2i) -> void:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [key.x, key.y]
	add_child(chunk)
	chunks[key] = chunk
	var x0 := key.x * SIZE
	var z0 := key.y * SIZE
	var rect := Rect2(x0, z0, SIZE, SIZE)
	var shade := 0.03 * float(posmod(key.x + key.y, 2))
	# Ground: the chunk minus the river strip, top at y 0 (1.3 m thick so
	# the river banks are solid walls down to the bed).
	for span in _minus_river(x0, x0 + SIZE):
		_box(chunk, Vector3((span.x + span.y) * 0.5, -0.65, z0 + SIZE * 0.5),
			Vector3(span.y - span.x, 1.3, SIZE), Color(0.22 + shade, 0.35 + shade, 0.28), true)
	var river := Rect2(RIVER_X.x, z0, RIVER_X.y - RIVER_X.x, SIZE).intersection(rect)
	if river.size.x > 0.0:
		_box(chunk, Vector3(river.get_center().x, BED_TOP - 0.25, river.get_center().y),
			Vector3(river.size.x, 0.5, river.size.y), Color(0.15, 0.26, 0.33), true)
		var water := _box(chunk, Vector3(river.get_center().x, WATER_Y, river.get_center().y),
			Vector3(river.size.x, 0.06, river.size.y), Color(0.17, 0.62, 0.68, 0.72))
		water.name = "Water"
	var cliff := CLIFF.intersection(rect)
	if cliff.size.x > 0.0 and cliff.size.y > 0.0:
		_box(chunk, Vector3(cliff.get_center().x, CLIFF_TOP * 0.5, cliff.get_center().y),
			Vector3(cliff.size.x, CLIFF_TOP, cliff.size.y), Color(0.45, 0.47, 0.38), true).name = "Cliff"
	if rect.has_point(Vector2(LADDER_FOOT.x, LADDER_FOOT.z + 0.3)):
		for side in [-0.34, 0.34]:
			_box(chunk, Vector3(LADDER_FOOT.x + side, 1.25, CLIFF.end.y + 0.06), Vector3(0.09, 2.5, 0.12), Color(0.55, 0.43, 0.3))
		for rung in range(1, 8):
			_box(chunk, Vector3(LADDER_FOOT.x, rung * 0.3, CLIFF.end.y + 0.06), Vector3(0.7, 0.075, 0.09), Color(0.76, 0.58, 0.33))
		_label(chunk, LADDER_FOOT + Vector3(0, 2.9, 0.4), "LOOKOUT LADDER")
	if rect.has_point(Vector2(CAMP.x, CAMP.z)):
		_box(chunk, CAMP + Vector3(0, 0.36, -0.65), Vector3(1.55, 0.72, 0.68), Color(0.76, 0.55, 0.35))
		_label(chunk, CAMP + Vector3(0, 1.3, 0), "CRAFT CAMP")
	for id: String in SOURCES:
		var src: Dictionary = SOURCES[id]
		var p: Vector3 = src.pos
		if not rect.has_point(Vector2(p.x, p.z)) or state.is_gathered(id):
			continue
		var fruit: bool = src.kind == "fruit"
		var node := _box(chunk, p + Vector3(0, 0.26, 0), Vector3(0.5, 0.52, 0.5),
			Color(0.93, 0.67, 0.4) if fruit else Color(0.43, 0.89, 0.81))
		node.name = id
		node.set_meta("source_id", id)
		_label(node, p + Vector3(0, 0.95, 0), "FRUIT" if fruit else "SPRING")
	# Seeded decoration (visual only, never on the river, cliff or sources).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, world_seed, key.y))
	for i in 3:
		var tx := x0 + rng.randf_range(0.8, SIZE - 0.8)
		var tz := z0 + rng.randf_range(0.8, SIZE - 0.8)
		if in_river(tx) or absf(tx - RIVER_X.x) < 1.2 or absf(tx - RIVER_X.y) < 1.2 \
				or CLIFF.grow(1.5).has_point(Vector2(tx, tz)):
			continue
		_box(chunk, Vector3(tx, 0.9, tz), Vector3(0.35, 1.8, 0.35), Color(0.38, 0.32, 0.29))
		_box(chunk, Vector3(tx, 1.95, tz), Vector3(1.4, 0.8, 1.4), Color(0.24, 0.47, 0.41))
	# Seam guide on the west and north edges (visual only).
	_box(chunk, Vector3(x0 + 0.02, 0.012, z0 + SIZE * 0.5), Vector3(0.04, 0.02, SIZE), Color(0.9, 0.9, 0.5, 0.35))
	_box(chunk, Vector3(x0 + SIZE * 0.5, 0.012, z0 + 0.02), Vector3(SIZE, 0.02, 0.04), Color(0.9, 0.9, 0.5, 0.35))


func _minus_river(a: float, b: float) -> Array:
	var out: Array = []
	if b <= RIVER_X.x or a >= RIVER_X.y:
		return [Vector2(a, b)]
	if a < RIVER_X.x:
		out.append(Vector2(a, RIVER_X.x))
	if b > RIVER_X.y:
		out.append(Vector2(RIVER_X.y, b))
	return out


func known_source_ids() -> Dictionary:
	var out := {}
	for id in SOURCES:
		out[id] = true
	return out


## Source nodes resident right now (for tests).
func resident_sources() -> Array:
	var out: Array = []
	for chunk: Node3D in chunks.values():
		for n in chunk.get_children():
			if n.has_meta("source_id") and not n.is_queued_for_deletion():
				out.append(String(n.get_meta("source_id")))
	out.sort()
	return out


# --- Explorer ---------------------------------------------------------------------

func step_player(move_input: Vector2, delta: float) -> void:
	if climbing:
		_step_climb(delta)
	else:
		var p := player.global_position
		swimming = in_river(p.x) and p.y < 0.8
		var speed := 2.35 if swimming else 4.3
		if state.hunger <= 0.0 or state.thirst <= 0.0:
			speed *= 0.68
		var move := move_input.limit_length() * speed
		player.velocity.x = move.x
		player.velocity.z = move.y
		if swimming:
			# Hold the explorer at the surface: feet level with the banks.
			player.velocity.y = clampf((SWIM_Y - p.y) * 9.0, -2.0, 3.0)
		else:
			player.velocity.y = maxf(-22.0, player.velocity.y - 14.0 * delta)
		player.move_and_slide()
		if player.global_position.y < -5.0:
			player.global_position = PLAYER_START
			player.velocity = Vector3.ZERO
			message = "Returned to the trailhead."
	if cell() != _cell:
		stream()
	camera.global_position = player.global_position + CAMERA_OFFSET


func interact() -> bool:
	if climbing:
		return false
	var p := player.global_position
	if p.distance_to(LADDER_FOOT) <= LADDER_DISTANCE or p.distance_to(LADDER_TOP) <= LADDER_DISTANCE:
		climb_up = p.distance_to(LADDER_FOOT) <= LADDER_DISTANCE
		climbing = true
		climb_progress = 0.0
		player.velocity = Vector3.ZERO
		message = "Climbing the lookout ladder." if climb_up else "Climbing down."
		return true
	var best: Node3D
	var best_d := USE_DISTANCE
	for chunk: Node3D in chunks.values():
		for n in chunk.get_children():
			if n.has_meta("source_id") and not n.is_queued_for_deletion():
				var d := Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length()
				if d < best_d and absf(n.global_position.y - 0.26 - p.y) < 1.0:
					best = n
					best_d = d
	if best == null:
		return false
	var id := String(best.get_meta("source_id"))
	if not state.gather(id, String(SOURCES[id].kind)):
		return false
	best.queue_free()
	message = "Gathered fruit." if SOURCES[id].kind == "fruit" else "Filled a flask at the spring."
	return true


func craft_at_camp() -> bool:
	if climbing or player.global_position.distance_to(CAMP) > USE_DISTANCE:
		message = "Craft at the lookout camp."
		return false
	if not state.craft():
		message = "A ration needs one fruit and one water."
		return false
	message = "Crafted a trail ration. R eats it."
	return true


func eat_ration() -> bool:
	if climbing or not state.eat():
		return false
	message = "Trail ration restored food and water."
	return true


func _step_climb(delta: float) -> void:
	climb_progress = minf(1.0, climb_progress + delta / 1.45)
	var t := climb_progress if climb_up else 1.0 - climb_progress
	var lip := Vector3(LADDER_FOOT.x, CLIFF_TOP, LADDER_FOOT.z)
	if t < 0.65:
		player.global_position = LADDER_FOOT.lerp(lip, t / 0.65)
	else:
		player.global_position = lip.lerp(LADDER_TOP, (t - 0.65) / 0.35)
	player.velocity = Vector3.ZERO
	if climb_progress >= 1.0:
		climbing = false
		message = "Reached the lookout camp." if climb_up else "Back at the foot of the cliff."


# --- Save ---------------------------------------------------------------------------

func save_snapshot() -> bool:
	if climbing:
		message = "Finish climbing before saving."
		return false
	var text := JSON.stringify(state.to_dict(world_seed, player.global_position), "\t")
	var dir := save_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		message = "Save failed."
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(tmp)
		message = "Save failed."
		return false
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	if DirAccess.rename_absolute(tmp, save_path) != OK:
		message = "Save failed."
		return false
	return true


## Returns "" on success; on error nothing changes and the file is kept.
func load_snapshot() -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var fresh := TrailState.new()
	var err := fresh.load_dict(d, known_source_ids())
	if err != "":
		return err
	state = fresh
	world_seed = int(d.seed)
	player.global_position = Vector3(d.position[0], d.position[1], d.position[2])
	player.velocity = Vector3.ZERO
	climbing = false
	for key: Vector2i in chunks.keys():
		chunks[key].queue_free()
	chunks.clear()
	stream()
	camera.global_position = player.global_position + CAMERA_OFFSET
	return ""


# --- Scene parts ----------------------------------------------------------------------

func _update_hud() -> void:
	var p := player.global_position
	var hint := ""
	if not climbing:
		if p.distance_to(LADDER_FOOT) <= LADDER_DISTANCE or p.distance_to(LADDER_TOP) <= LADDER_DISTANCE:
			hint = "   [E] Climb"
		elif p.distance_to(CAMP) <= USE_DISTANCE:
			hint = "   [C] Craft"
	var activity := "CLIMB" if climbing else ("SWIM" if swimming else "WALK")
	hud.text = "\n".join([
		"STARLiT   /   Phase 3 first planet   /   chunk %s   (%d resident)" % [cell(), chunks.size()],
		"%s%s    Food %d    Water %d    Fruit %d    Flasks %d    Rations %d" % [activity, hint,
			ceili(state.hunger), ceili(state.thirst), state.fruit, state.water, state.rations],
		message,
		"WASD / arrows move    E gather / climb    C craft    R eat    K save"])


func _build_environment() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-54, -30, 0)
	light.light_energy = 1.2
	add_child(light)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101d2a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bbccea")
	env.ambient_light_energy = 0.61
	we.environment = env
	add_child(we)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Explorer"
	player.collision_layer = 2
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	add_child(player)
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.18
	cs.shape = capsule
	cs.position.y = 0.59
	player.add_child(cs)
	_box(player, Vector3(0.0, 0.65, 0.0), Vector3(0.5, 0.72, 0.5), Color("#e6a45c"))
	_box(player, Vector3(0.0, 1.14, 0.0), Vector3(0.58, 0.42, 0.56), Color("#f0e6d0"))
	# Visuals were placed while the explorer stood at the origin (local = global).
	player.global_position = PLAYER_START
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# 13 m tall view (~23 m wide): never wider than the 3 x 3 resident chunks.
	camera.size = 13.0
	add_child(camera)
	camera.global_position = PLAYER_START + CAMERA_OFFSET
	camera.look_at(PLAYER_START)
	camera.current = true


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


func _label(parent: Node3D, point: Vector3, caption: String) -> void:
	var l := Label3D.new()
	l.text = caption
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.007
	parent.add_child(l)
	l.global_position = point


## Visual box; `solid` adds a StaticBody3D collider (world layer 1).
func _box(parent: Node3D, center: Vector3, size: Vector3, color: Color, solid := false) -> Node3D:
	var anchor: Node3D = StaticBody3D.new() if solid else Node3D.new()
	parent.add_child(anchor)
	anchor.global_position = center
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	anchor.add_child(mi)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		anchor.add_child(cs)
	return anchor
