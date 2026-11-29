extends RefCounted
## Phase 3 first-planet traverse rules (no nodes): needs, gathered sources
## keyed by stable world IDs, rations, and the experiment's own save format.
## A gathered source stays gathered when its chunk is freed and rebuilt.

const VERSION := 1
const MAX_NEED := 100.0
const KINDS := {&"fruit": &"fruit", &"water": &"water"}

var hunger := 82.0
var thirst := 72.0
var fruit := 0
var water := 0
var rations := 0
## source id (String) -> true. IDs come from the world layout, not from nodes.
var gathered: Dictionary = {}


func tick(delta: float) -> void:
	hunger = maxf(0.0, hunger - 0.24 * delta)
	thirst = maxf(0.0, thirst - 0.42 * delta)


func is_gathered(source_id: String) -> bool:
	return gathered.has(source_id)


## Gather one source once. `kind` is "fruit" or "water".
func gather(source_id: String, kind: String) -> bool:
	if source_id.is_empty() or gathered.has(source_id) or not ["fruit", "water"].has(kind):
		return false
	gathered[source_id] = true
	if kind == "fruit":
		fruit += 1
	else:
		water += 1
	return true


func craft() -> bool:
	if fruit < 1 or water < 1:
		return false
	fruit -= 1
	water -= 1
	rations += 1
	return true


func eat() -> bool:
	if rations == 0 or (hunger >= MAX_NEED and thirst >= MAX_NEED):
		return false
	rations -= 1
	hunger = minf(MAX_NEED, hunger + 35.0)
	thirst = minf(MAX_NEED, thirst + 45.0)
	return true


func to_dict(seed: int, position: Vector3) -> Dictionary:
	var ids := gathered.keys()
	ids.sort()
	return {"version": VERSION, "seed": seed,
		"position": [snappedf(position.x, 0.001), snappedf(position.y, 0.001), snappedf(position.z, 0.001)],
		"gathered": ids, "fruit": fruit, "water": water, "rations": rations,
		"hunger": snappedf(hunger, 0.01), "thirst": snappedf(thirst, 0.01)}


static func _num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v)


static func _count(v: Variant) -> bool:
	return _num(v) and float(int(v)) == float(v) and int(v) >= 0


## Strict: returns "" and applies everything, or an error and changes nothing.
func load_dict(d: Variant, known_ids: Dictionary) -> String:
	if not d is Dictionary or d.get("version") != VERSION:
		return "unsupported experiment save"
	if not _count(d.get("seed")):
		return "seed invalid"
	var p = d.get("position")
	if not p is Array or p.size() != 3 or not (_num(p[0]) and _num(p[1]) and _num(p[2])):
		return "position invalid"
	for k in ["fruit", "water", "rations"]:
		if not _count(d.get(k)):
			return "%s invalid" % k
	for k in ["hunger", "thirst"]:
		if not _num(d.get(k)) or float(d[k]) < 0.0 or float(d[k]) > MAX_NEED:
			return "%s invalid" % k
	var g = d.get("gathered")
	if not g is Array:
		return "gathered invalid"
	var seen := {}
	for id in g:
		if not id is String or not known_ids.has(id) or seen.has(id):
			return "gathered source %s invalid" % str(id)
		seen[id] = true
	if int(d.fruit) + int(d.water) + int(d.rations) * 2 > seen.size():
		return "more supplies than gathered sources"
	gathered = seen
	fruit = int(d.fruit)
	water = int(d.water)
	rations = int(d.rations)
	hunger = float(d.hunger)
	thirst = float(d.thirst)
	return ""
