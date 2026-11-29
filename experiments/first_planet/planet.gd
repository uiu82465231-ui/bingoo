extends Node3D

const SIZE := 12
const SPEED := 7.0
@export var world_seed := 3104
var save_path := "user://first_planet_experiment_v1.json"
var chunks := {}
var collected := {}
var notice := ""
@onready var explorer: Node3D = $Explorer

func _ready() -> void:
	InputSetup.ensure_actions()
	if FileAccess.file_exists(save_path):
		notice = "Loaded" if restore() else "Could not load experiment save"
	stream()

func cell() -> Vector2i:
	return Vector2i(floori(explorer.position.x / SIZE), floori(explorer.position.z / SIZE))

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var previous := cell()
	explorer.position += Vector3(direction.x, 0, direction.y) * SPEED * delta
	if cell() != previous:
		stream()
	if Input.is_action_just_pressed("interact"):
		harvest()
	if Input.is_action_just_pressed("save_game"):
		notice = "Saved" if save_snapshot() else "Save failed"
	$Info.text = "First planet   |   Chunk %s   |   Ore %d\nWASD / arrows   ·   E gather nearby ore   ·   K save\n%s" % [cell(), collected.size(), notice]

func stream() -> void:
	var center := cell()
	for key: Vector2i in chunks.keys():
		if center.distance_squared_to(key) > 2:
			chunks[key].queue_free()
			chunks.erase(key)
	for z in range(-1, 2):
		for x in range(-1, 2):
			var key := center + Vector2i(x, z)
			if not chunks.has(key):
				create_chunk(key)

func create_chunk(key: Vector2i) -> void:
	var chunk := Node3D.new()
	chunk.position = Vector3(key.x * SIZE, 0, key.y * SIZE)
	add_child(chunk)
	chunks[key] = chunk
	var tile := BoxMesh.new()
	tile.size = Vector3(SIZE - 0.08, 0.1, SIZE - 0.08)
	add_mesh(chunk, tile, Vector3(SIZE / 2.0, -0.05, SIZE / 2.0), Color.DARK_SLATE_GRAY)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, world_seed, key.y))
	for slot in 3:
		var id := "%d/%d/%d" % [key.x, key.y, slot]
		var pos := Vector3(2 + slot * 4, 0.5, rng.randf_range(1, SIZE - 1))
		if not collected.has(id):
			var ore := add_mesh(chunk, PrismMesh.new(), pos, Color.MEDIUM_TURQUOISE)
			ore.set_meta("ore_id", id)

func add_mesh(parent: Node, mesh: PrimitiveMesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)
	return node

func harvest() -> void:
	var nearest: Node3D
	var distance := 2.0
	for chunk: Node3D in chunks.values():
		for node: Node3D in chunk.get_children():
			if node.has_meta("ore_id"):
				var d := explorer.global_position.distance_to(node.global_position)
				if d < distance:
					nearest = node
					distance = d
	if nearest:
		collected[nearest.get_meta("ore_id")] = true
		nearest.get_parent().remove_child(nearest)
		nearest.queue_free()
		notice = "Ore collected"
	else:
		notice = "Move closer to a crystal"

func save_snapshot() -> bool:
	var data := {"version": 1, "seed": world_seed, "x": explorer.position.x,
		"z": explorer.position.z, "collected": collected.keys()}
	var tmp := save_path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(JSON.stringify(data, "", true, true))
	file.close()
	return ok and DirAccess.rename_absolute(tmp, save_path) == OK

func restore() -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or data.get("version") != 1 or not data.get("collected") is Array:
		return false
	for field in ["seed", "x", "z"]:
		if typeof(data.get(field)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(data[field]):
			return false
	for id in data.collected:
		if not id is String:
			return false
	world_seed = int(data.seed)
	explorer.position = Vector3(data.x, 0, data.z)
	for id in data.collected:
		collected[id] = true
	return true
