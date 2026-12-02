extends Node3D
## Phase 4E Giant Root Forest subtle wind & spore foreshadowing leading east toward Bioluminescent Wetlands.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
var _flora: Array[Node3D] = []
var _t := 0.0
var _spore_t := 0.0


func _ready() -> void:
	for child in get_children():
		if child.name.begins_with("RootFlora"):
			_flora.append(child)


func _physics_process(delta: float) -> void:
	_t += delta
	var wind := 0.35
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc != null and sc.get("state") != null and sc.state.get("eco") != null:
		wind = sc.state.eco.wind_strength()
	var amp := lerpf(0.03, 0.12, wind)
	for f in _flora:
		f.rotation.z = amp * sin(_t * 2.1 + f.position.x * 0.7)
	_spore_t += delta
	var interval := 0.65 if wind > 0.6 else 1.35
	if _spore_t >= interval and is_inside_tree():
		_spore_t = 0.0
		var sx := 33.5 + fmod(_t * 2.1, 8.5)
		var sz := -25.8 + fmod(_t * 1.4, 4.2)
		ActionJuiceScript.spawn_burst(self, Vector3(sx, 0.7, sz), Color(0.45, 0.94, 0.84, 0.55), 2, 1.2, 0.06, 0.50)
