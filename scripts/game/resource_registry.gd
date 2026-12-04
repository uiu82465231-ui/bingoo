class_name ResourceRegistry
extends RefCounted
## Unified Phase 4J Resource Registry, Tool Progression metadata, Creature Loot tables,
## and Recipe Category index. Backed by data/definitions/resources_4j.json so adding new
## resources in future phases is pure data-driven registration.

const REGISTRY_PATH := "res://data/definitions/resources_4j.json"
const REQUIRED_FIELDS := [
	"item_id", "display_name", "description", "category", "rarity", "max_stack",
	"icon_path", "source", "biome", "required_tool", "required_tool_tier",
	"harvest_time", "harvest_quantity", "regeneration_rule", "crafting_tags"
]

var data: Dictionary = {}
var by_id: Dictionary = {}           # item_id -> Dictionary
var ordered_ids: Array[String] = []
var tool_tiers: Dictionary = {}      # tool_item_id -> {family, tier, speed_mul, name, description}
var creature_loot: Dictionary = {}   # species_id -> {item_id, min_count, max_count, respawn_ms}
var recipe_categories: Dictionary = {}
var errors := PackedStringArray()


static func load_default() -> ResourceRegistry:
	var reg := ResourceRegistry.new()
	if FileAccess.file_exists(REGISTRY_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			reg.setup(parsed)
		else:
			reg.errors.append("resources_4j.json is not a Dictionary")
	else:
		reg.errors.append("missing %s" % REGISTRY_PATH)
	return reg


func setup(p_data: Dictionary) -> void:
	data = p_data
	by_id.clear()
	ordered_ids.clear()
	errors.clear()
	tool_tiers = data.get("tool_tiers", {}).duplicate(true)
	creature_loot = data.get("creature_loot", {}).duplicate(true)
	recipe_categories = data.get("recipe_categories", {}).duplicate(true)

	var list = data.get("resources", [])
	if typeof(list) != TYPE_ARRAY:
		errors.append("resources must be an Array")
		return
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("resource entry is not a Dictionary")
			continue
		var iid := String(entry.get("item_id", ""))
		if iid == "":
			errors.append("resource entry missing item_id")
			continue
		if by_id.has(iid):
			errors.append("duplicate resource item_id '%s'" % iid)
			continue
		for field: String in REQUIRED_FIELDS:
			if not entry.has(field):
				errors.append("resource '%s' missing field '%s'" % [iid, field])
		by_id[iid] = entry
		ordered_ids.append(iid)


func is_valid() -> bool:
	return errors.is_empty()


func has_resource(item_id: String) -> bool:
	return by_id.has(item_id)


func resource(item_id: String) -> Dictionary:
	return by_id.get(item_id, {})


func all_resource_ids() -> Array[String]:
	return ordered_ids.duplicate()


func resources_for_biome(biome_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid: String in ordered_ids:
		var r: Dictionary = by_id[iid]
		var biomes = r.get("biome", [])
		if biomes is Array and biomes.has(biome_id):
			out.append(r)
	return out


func icon_path_for(item_id: String) -> String:
	if by_id.has(item_id):
		return String(by_id[item_id].get("icon_path", ""))
	if tool_tiers.has(item_id):
		var p := "res://assets/sprites/resources_4j/icon_%s.png" % item_id
		if ResourceLoader.exists(p):
			return p
	return ""


func tool_info(tool_id: String) -> Dictionary:
	return tool_tiers.get(tool_id, {})


func loot_for_species(species_id: String) -> Dictionary:
	return creature_loot.get(species_id, {})


func recipe_category(recipe_id: String) -> String:
	return String(recipe_categories.get(recipe_id, "components"))


func validate_against_db(db: ContentDB) -> PackedStringArray:
	var errs := errors.duplicate()
	for iid: String in ordered_ids:
		if not db.has_item(iid):
			errs.append("registry resource '%s' missing from ContentDB items" % iid)
		var ip := icon_path_for(iid)
		if ip == "" or not ResourceLoader.exists(ip):
			errs.append("registry resource '%s' missing icon '%s'" % [iid, ip])
	for tid: String in tool_tiers:
		if not db.has_item(tid):
			errs.append("registry tool '%s' missing from ContentDB items" % tid)
	for sp: String in creature_loot:
		var li := String(creature_loot[sp].get("item_id", ""))
		if not db.has_item(li):
			errs.append("creature_loot '%s' references unknown item '%s'" % [sp, li])
	return errs
