class_name ContentDB
extends RefCounted
## Phase 1B + 2A + 2B content definitions (data/definitions/content_1b.json, shaped by
## the Kit's content.schema.json) plus gameplay tuning (tuning_1b.json).
## Runtime checks mirror the schema rules that matter in game: required
## fields, enums, stable ID pattern, unique IDs and cross references.

const CONTENT_PATH := "res://data/definitions/content_1b.json"
const TUNING_PATH := "res://data/definitions/tuning_1b.json"
const ID_PATTERN := "^[a-z][a-z0-9_]*$"

const REQUIRED := {
	"items": ["id", "name", "kind", "max_stack"],
	"recipes": ["id", "station_id", "inputs", "output", "duration_ms"],
	"stations": ["id", "name", "kind", "power_per_cycle"],
	"creatures": ["id", "name", "native_planet_id", "compatible_environments", "skill_ids", "max_hp"],
	"pet_skills": ["id", "name", "role", "max_level", "cooldown_ms"],
	"planets": ["id", "name", "environment_id", "biome_id", "landing_scene", "nests"],
	"eggs": ["id", "creature_id", "hatch_ms", "variants"],
	"pet_gear": ["id", "recipe_id", "supported_environments"],
}
const ENUMS := {
	"items.kind": ["resource", "tool", "consumable"],
	"stations.kind": ["craft", "battery", "incubator"],
	"pet_skills.role": ["follow", "work"],
}

static var _default: ContentDB

var content: Dictionary = {}
var tuning: Dictionary = {}
var registry: ResourceRegistry
var errors := PackedStringArray()
var _by_id: Dictionary = {}   # group -> {id: def}
var _id_regex := RegEx.create_from_string(ID_PATTERN)


static func load_default() -> ContentDB:
	if _default == null:
		_default = ContentDB.from_files(CONTENT_PATH, TUNING_PATH)
	return _default


static func from_files(content_path: String, tuning_path: String) -> ContentDB:
	var db := ContentDB.new()
	var c = JSON.parse_string(FileAccess.get_file_as_string(content_path))
	var t = JSON.parse_string(FileAccess.get_file_as_string(tuning_path))
	if typeof(c) != TYPE_DICTIONARY:
		db.errors.append("content is not a JSON object: %s" % content_path)
		c = {}
	if typeof(t) != TYPE_DICTIONARY:
		db.errors.append("tuning is not a JSON object: %s" % tuning_path)
		t = {}
	db.setup(c, t)
	return db


static func from_dictionaries(p_content: Dictionary, p_tuning: Dictionary) -> ContentDB:
	var db := ContentDB.new()
	db.setup(p_content, p_tuning)
	return db


func setup(p_content: Dictionary, p_tuning: Dictionary) -> void:
	content = p_content
	tuning = p_tuning
	_by_id.clear()
	for group: String in REQUIRED:
		_by_id[group] = {}
		for d in content.get(group, []):
			if typeof(d) == TYPE_DICTIONARY and d.has("id"):
				_by_id[group][String(d["id"])] = d
	registry = ResourceRegistry.load_default()
	validate()


func is_valid() -> bool:
	return errors.is_empty()


func is_valid_id(id: String) -> bool:
	return _id_regex.search(id) != null


func has_item(id: String) -> bool:
	return _by_id.get("items", {}).has(id)


func item(id: String) -> Dictionary:
	return _by_id.get("items", {}).get(id, {})


func max_stack(id: String) -> int:
	return int(item(id).get("max_stack", 0))


func recipe(id: String) -> Dictionary:
	return _by_id.get("recipes", {}).get(id, {})


func recipe_ids() -> Array:
	return _by_id.get("recipes", {}).keys()


func has_station(id: String) -> bool:
	return _by_id.get("stations", {}).has(id)


func has_creature(id: String) -> bool:
	return _by_id.get("creatures", {}).has(id)


func creature(id: String) -> Dictionary:
	return _by_id.get("creatures", {}).get(id, {})


func pet_skill(id: String) -> Dictionary:
	return _by_id.get("pet_skills", {}).get(id, {})


func egg(id: String) -> Dictionary:
	return _by_id.get("eggs", {}).get(id, {})


## Nest definition on a planet (Kit Planet.nests), or {}.
func nest(planet_id: String, nest_id: String) -> Dictionary:
	for n in _by_id.get("planets", {}).get(planet_id, {}).get("nests", []):
		if n is Dictionary and String(n.get("id", "")) == nest_id:
			return n
	return {}


func has_planet(id: String) -> bool:
	return _by_id.get("planets", {}).has(id)


func planet(id: String) -> Dictionary:
	return _by_id.get("planets", {}).get(id, {})


func planet_ids() -> Array:
	return _by_id.get("planets", {}).keys()


func pet_gear(id: String) -> Dictionary:
	return _by_id.get("pet_gear", {}).get(id, {})


## Kit atmosphere rule: a creature can go out on a planet when the planet's
## environment is one it breathes, or its fitted gear supports it.
func can_breathe(creature_id: String, gear_id: Variant, planet_id: String) -> bool:
	var env := String(planet(planet_id).get("environment_id", ""))
	if env == "":
		return false
	if creature(creature_id).get("compatible_environments", []).has(env):
		return true
	return gear_id is String and pet_gear(gear_id).get("supported_environments", []).has(env)


func has_ore_node(id: String) -> bool:
	return tuning.get("ore_nodes", {}).has(id)


func ore_node(id: String) -> Dictionary:
	return tuning.get("ore_nodes", {}).get(id, {})


func ore_node_ids() -> Array:
	return tuning.get("ore_nodes", {}).keys()


func next_phase_resources() -> Dictionary:
	return tuning.get("next_phase_resources", {}).get("catalog", {})


func next_phase_resource(id: String) -> Dictionary:
	return next_phase_resources().get(id, {})


func creature_drop_rule(species_id: String) -> Dictionary:
	return tuning.get("next_phase_resources", {}).get("creature_drops", {}).get(species_id, {})


func tune(path: String, fallback: Variant = null) -> Variant:
	var cur: Variant = tuning
	for part in path.split("."):
		if typeof(cur) != TYPE_DICTIONARY or not (cur as Dictionary).has(part):
			return fallback
		cur = cur[part]
	return cur


func validate() -> void:
	errors.clear()
	for group: String in REQUIRED:
		var seen := {}
		var list = content.get(group, [])
		if typeof(list) != TYPE_ARRAY:
			errors.append("%s must be an array" % group)
			continue
		for d in list:
			if typeof(d) != TYPE_DICTIONARY:
				errors.append("%s entry is not an object" % group)
				continue
			for field: String in REQUIRED[group]:
				if not d.has(field):
					errors.append("%s.%s missing field %s" % [group, d.get("id", "?"), field])
			var id := String(d.get("id", ""))
			if not is_valid_id(id):
				errors.append("%s has invalid id '%s'" % [group, id])
			if seen.has(id):
				errors.append("%s has duplicate id '%s'" % [group, id])
			seen[id] = true
			for key: String in ENUMS:
				var parts := key.split(".")
				if parts[0] == group and d.has(parts[1]) and not ENUMS[key].has(d[parts[1]]):
					errors.append("%s.%s bad %s '%s'" % [group, id, parts[1], d[parts[1]]])
	for it in content.get("items", []):
		if int(it.get("max_stack", 0)) < 1:
			errors.append("item %s max_stack < 1" % it.get("id"))
	for r in content.get("recipes", []):
		if not has_station(String(r.get("station_id", ""))):
			errors.append("recipe %s uses unknown station" % r.get("id"))
		for st in r.get("inputs", []):
			if not has_item(String(st.get("item_id", ""))) or int(st.get("count", 0)) < 1:
				errors.append("recipe %s has bad input %s" % [r.get("id"), st])
		var out = r.get("output", {})
		if not has_item(String(out.get("item_id", ""))) or int(out.get("count", 0)) < 1:
			errors.append("recipe %s has bad output" % r.get("id"))
	var skills: Dictionary = _by_id.get("pet_skills", {})
	for c in content.get("creatures", []):
		for sid in c.get("skill_ids", []):
			if not skills.has(String(sid)):
				errors.append("creature %s references unknown skill %s" % [c.get("id"), sid])
		if not _by_id.get("planets", {}).has(String(c.get("native_planet_id", ""))):
			errors.append("creature %s has unknown native planet" % c.get("id"))
	# Phase 2A: eggs hatch known creatures with weighted variants; nests drop known eggs.
	for e in content.get("eggs", []):
		if not has_creature(String(e.get("creature_id", ""))):
			errors.append("egg %s hatches unknown creature" % e.get("id"))
		if int(e.get("hatch_ms", 0)) < 1:
			errors.append("egg %s hatch_ms < 1" % e.get("id"))
		var variants = e.get("variants", [])
		if not variants is Array or variants.is_empty():
			errors.append("egg %s has no variants" % e.get("id"))
		else:
			for v in variants:
				if not v is Dictionary or not is_valid_id(String(v.get("trait_id", ""))) or int(v.get("weight", 0)) < 1:
					errors.append("egg %s has a bad variant" % e.get("id"))
	for pl in content.get("planets", []):
		for n in pl.get("nests", []):
			if not n is Dictionary or not _by_id.get("eggs", {}).has(String(n.get("egg_id", ""))):
				errors.append("planet %s nest references unknown egg" % pl.get("id"))
			elif float(n.get("drop_probability", -1)) < 0.0 or float(n.get("drop_probability", -1)) > 1.0:
				errors.append("planet %s nest drop_probability outside 0..1" % pl.get("id"))
	# Phase 2B: pet gear is crafted by a recipe that outputs the gear item.
	for g in content.get("pet_gear", []):
		var r := recipe(String(g.get("recipe_id", "")))
		if r.is_empty():
			errors.append("pet gear %s uses unknown recipe" % g.get("id"))
		elif String(r.get("output", {}).get("item_id", "")) != String(g.get("id", "")):
			errors.append("pet gear %s recipe does not make it" % g.get("id"))
		if not has_item(String(g.get("id", ""))):
			errors.append("pet gear %s has no item" % g.get("id"))
		var envs = g.get("supported_environments", [])
		if not envs is Array or envs.is_empty():
			errors.append("pet gear %s supports no environment" % g.get("id"))
	# Tuning cross references.
	if not tuning.is_empty():
		if not has_station(String(tune("station.id", ""))):
			errors.append("tuning station.id is not a station")
		if not has_creature(String(tune("pet.creature_id", ""))):
			errors.append("tuning pet.creature_id is not a creature")
		for nid: String in tuning.get("ore_nodes", {}):
			if not is_valid_id(nid):
				errors.append("ore node id '%s' invalid" % nid)
			var n: Dictionary = tuning["ore_nodes"][nid]
			if not has_item(String(n.get("item_id", ""))) or int(n.get("charges", 0)) < 1:
				errors.append("ore node %s has bad item/charges" % nid)
		if int(tune("bag_slots", 0)) < 1:
			errors.append("bag_slots must be >= 1")
