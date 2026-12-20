class_name CreatureRegistry
extends RefCounted
## Phase 4L unified creature registry (no nodes). Loads
## data/definitions/creatures_4l.json: one species definition per id the game
## already spawns (WildlifeBody.species_id) plus Lumen (glow_pet) and
## Emberling (ember_beetle) from content_1b. Species definitions are shared
## data; each owned creature is a separate instance in CompanionState.

const PATH := "res://data/definitions/creatures_4l.json"
const ROLES := ["exploration", "combat", "defense", "mining", "logging", "farming", "transportation",
	"energy_production", "aquatic_exploration", "environmental_support"]
const TEMPERAMENTS := ["docile", "cautious", "territorial", "hostile"]
const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]

static var _default: CreatureRegistry

var data: Dictionary = {}
var errors := PackedStringArray()


static func load_default() -> CreatureRegistry:
	if _default == null:
		_default = CreatureRegistry.from_file(PATH)
	return _default


static func from_file(path: String) -> CreatureRegistry:
	var r := CreatureRegistry.new()
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		r.errors.append("creature registry is not a JSON object: %s" % path)
		d = {}
	r.data = d
	return r


func species_ids() -> Array:
	return (data.get("species", {}) as Dictionary).keys()


# --- Sprint 3 wild fauna (hostile / neutral aliens) --------------------------------------------------------------
# Defined in data/definitions/survival_s3.json (SurvivalS3Data) and registered here so every creature lookup has one
# front door. They are NOT part of `species_ids()` (not tameable, no evolution tree, no companion roles), so the companion
# systems that walk every species keep working unchanged. Brain: FaunaBrainS3; spawns: FaunaS3.plan_chunk.

func s3_species_ids() -> Array:
	return SurvivalS3Data.load_default().fauna_ids()


func has_s3_species(sid: String) -> bool:
	return SurvivalS3Data.load_default().has_fauna(sid)


func s3_species(sid: String) -> Dictionary:
	return SurvivalS3Data.load_default().fauna(sid)


## Any species id the game spawns: a 4L species, a Sprint 3 wild fauna or a Sprint 7 megafauna.
func is_known(sid: String) -> bool:
	return has_species(sid) or has_s3_species(sid) or has_megafauna(sid)


# --- Sprint 7 megafauna (colossal, not tameable) --------------------------------------------------------------------
# Defined in scripts/game/megafauna_s7.gd (MegafaunaS7). Like the Sprint 3 fauna they are NOT in `species_ids()`.

func megafauna_ids() -> Array[String]:
	return MegafaunaS7.ids()


func has_megafauna(sid: String) -> bool:
	return MegafaunaS7.has(sid)


## Species data plus size metadata: category "megafauna", height / length / wingspan (m) and the size versus the explorer.
func megafauna(sid: String) -> Dictionary:
	if not MegafaunaS7.has(sid):
		return {}
	var d := MegafaunaS7.def(sid).duplicate(true)
	d["category"] = "megafauna"
	d["scale_vs_player"] = MegafaunaS7.scale_vs_player(sid)
	return d


## Sprint 3 fauna that fight the explorer (temperament "hostile").
func s3_hostile_ids() -> Array:
	var out: Array = []
	for sid: String in s3_species_ids():
		if String(s3_species(sid).get("temperament", "")) == "hostile":
			out.append(sid)
	return out


## Cross-checks of the Sprint 3 roster against the content database (items, sprites). Returns the errors found.
func validate_s3(db: ContentDB) -> PackedStringArray:
	return SurvivalS3Data.load_default().validate(db)


func has_species(sid: String) -> bool:
	return (data.get("species", {}) as Dictionary).has(sid)


func species(sid: String) -> Dictionary:
	return (data.get("species", {}) as Dictionary).get(sid, {})


func display_name(sid: String) -> String:
	if not has_species(sid) and has_megafauna(sid):
		return String(MegafaunaS7.def(sid).get("name", sid))
	if not has_species(sid) and has_s3_species(sid):
		return String(s3_species(sid).get("name", sid))
	return String(species(sid).get("display_name", sid))


func tune(key: String, fallback: Variant = null) -> Variant:
	var t: Dictionary = data.get("tuning", {})
	return t.get(key, fallback)


func capture_device(id: String) -> Dictionary:
	return (data.get("capture_devices", {}) as Dictionary).get(id, {})


func capture_device_ids() -> Array:
	return (data.get("capture_devices", {}) as Dictionary).keys()


func env_gear(id: String) -> Dictionary:
	return (data.get("environment_gear", {}) as Dictionary).get(id, {})


func is_env_gear(id: String) -> bool:
	return (data.get("environment_gear", {}) as Dictionary).has(id)


func region(id: String) -> Dictionary:
	return (data.get("regions", {}) as Dictionary).get(id, {})


func has_region(id: String) -> bool:
	return (data.get("regions", {}) as Dictionary).has(id)


func nests() -> Array:
	return data.get("nests", [])


func nest(nest_id: String) -> Dictionary:
	for n in nests():
		if String(n.get("nest_id", "")) == nest_id:
			return n
	return {}


func trait_ids() -> Array:
	return (data.get("traits", {}) as Dictionary).keys()


func trait_effect(tid: String) -> Dictionary:
	return (data.get("traits", {}) as Dictionary).get(tid, {})


func work_role(role: String) -> Dictionary:
	return (data.get("work_roles", {}) as Dictionary).get(role, {})


## Evolution option for the given *target* stage (1 or 2); {} when none.
func evolution_to_stage(sid: String, stage: int) -> Dictionary:
	for o in species(sid).get("evolution_options", []):
		if int(o.get("stage", 0)) == stage:
			return o
	return {}


## Form name for a stage (stage 0 = the species itself).
func form_name(sid: String, stage: int) -> String:
	if stage <= 0:
		return display_name(sid)
	var o := evolution_to_stage(sid, stage)
	return String(o.get("display_name", display_name(sid)))


## Species with the full Phase 4L loop (capture/tame, evolution and breeding).
func full_loop_species() -> Array:
	var out: Array = []
	for sid: String in species_ids():
		var s := species(sid)
		if bool(s.get("capturable", false)) and not bool(s.get("legacy_controller", false)) \
				and not (s.get("evolution_options", []) as Array).is_empty() and s.get("breeding_rules") is Dictionary:
			out.append(sid)
	return out


## Cross-checks against the content/resources data. Fills `errors`.
func validate(db: ContentDB) -> PackedStringArray:
	var errs := errors.duplicate()
	var seen := {}
	for sid: String in species_ids():
		var s := species(sid)
		if String(s.get("species_id", "")) != sid:
			errs.append("species %s: species_id field differs" % sid)
		if seen.has(sid):
			errs.append("duplicate species %s" % sid)
		seen[sid] = true
		if not TEMPERAMENTS.has(String(s.get("temperament", ""))):
			errs.append("species %s: bad temperament" % sid)
		if not RARITIES.has(String(s.get("rarity", ""))):
			errs.append("species %s: bad rarity" % sid)
		for r in s.get("companion_roles", []):
			if not ROLES.has(String(r)):
				errs.append("species %s: unknown role %s" % [sid, r])
		var food := String(s.get("preferred_food", ""))
		if food != "" and db != null and not db.has_item(food):
			errs.append("species %s: preferred food %s is not an item" % [sid, food])
		for o in s.get("evolution_options", []):
			for c in o.get("cost", []):
				if db != null and not db.has_item(String(c.get("item_id", ""))):
					errs.append("species %s: evolution cost %s is not an item" % [sid, c.get("item_id")])
		var br = s.get("breeding_rules")
		if br is Dictionary:
			for other in br.get("compatible", []):
				if not has_species(String(other)):
					errs.append("species %s: breeds with unknown %s" % [sid, other])
			for f in br.get("food", []):
				if db != null and not db.has_item(String(f.get("item_id", ""))):
					errs.append("species %s: breeding food %s is not an item" % [sid, f.get("item_id")])
		if bool(s.get("guardian", false)) and bool(s.get("capturable", false)):
			errs.append("guardian %s must not be capturable" % sid)
	for n in nests():
		if not has_species(String(n.get("species_id", ""))):
			errs.append("nest %s: unknown species" % n.get("nest_id"))
	for dev: String in capture_device_ids():
		if db != null and not db.has_item(dev):
			errs.append("capture device %s is not an item" % dev)
	return errs
