extends RefCounted

const MAX_NEED := 100.0
const KNOWN_RESOURCES := [&"fruit_west", &"spring_east"]

var hunger := 82.0
var thirst := 72.0
var rations := 0
var ingredients := {&"fruit": 0, &"water": 0}
var harvested: Dictionary = {}


func tick(delta: float) -> void:
	hunger = maxf(0.0, hunger - 0.24 * delta)
	thirst = maxf(0.0, thirst - 0.42 * delta)


func collect(resource_id: StringName) -> bool:
	if not KNOWN_RESOURCES.has(resource_id) or harvested.has(resource_id):
		return false
	var ingredient: StringName = &"fruit" if resource_id == &"fruit_west" else &"water"
	ingredients[ingredient] += 1
	harvested[resource_id] = true
	return true


func craft() -> bool:
	if ingredients[&"fruit"] < 1 or ingredients[&"water"] < 1:
		return false
	ingredients[&"fruit"] -= 1
	ingredients[&"water"] -= 1
	rations += 1
	return true


func consume() -> bool:
	if rations == 0 or (hunger >= MAX_NEED and thirst >= MAX_NEED):
		return false
	rations -= 1
	hunger = minf(MAX_NEED, hunger + 35.0)
	thirst = minf(MAX_NEED, thirst + 45.0)
	return true
