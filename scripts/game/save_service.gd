class_name SaveService
extends RefCounted
## SaveV3 (reads SaveV1 and SaveV2) in user://. One JSON snapshot per file.
##
## Web commits the same JSON synchronously to localStorage and can read old
## user:// snapshots. Native writes are atomic: the new snapshot goes to "<path>.tmp", the previous file
## is copied to "<path>.bak", then the temp file replaces the save. A file that
## fails to parse, has an unknown save_version or fails validation is reported
## and never modified or overwritten by a load.

## SaveV2 = the SaveV1 body + a "phase2a" block. SaveV3 = SaveV2 + a
## "phase2b" block (travel history); its planet_id may be any known planet,
## and Emberling's gear_id may hold pet gear. SaveV1/V2 files still load
## (later phases start fresh, on the home planet) and are rewritten as SaveV3
## on the next save.
const SAVE_VERSION := 3
const MIN_SAVE_VERSION := 1
const DEFAULT_PATH := "user://starlit_1b_save.json"
const SCENE_ID := "forest_landing"

enum Status { OK, NO_SAVE, CORRUPT, UNSUPPORTED_VERSION, INVALID, WRITE_FAILED, CONFLICT }

var _observed: Variant = null
var _conflicting: Variant = null
var path := DEFAULT_PATH
var last_status := Status.OK
var last_error := ""


func _init(p_path := DEFAULT_PATH) -> void:
	path = p_path


static func status_name(s: Status) -> String:
	return ["ok", "no_save", "corrupt", "unsupported_version", "invalid", "write_failed", "conflict"][s]


## JSON-quoted key for the browser copy of this user:// path.
func _web_key(suffix := "") -> String:
	return JSON.stringify("STARLiT/" + path + suffix)


func _web_read() -> Variant:
	# null means no browser snapshot; -1 means storage access was denied.
	return JavaScriptBridge.eval("try { localStorage.getItem(%s) } catch (e) { -1 }" % _web_key(), true)


func _web_store(suffix: String, value: String) -> bool:
	# Godot 4.7's Web bridge returns a JS boolean as 0 or 1.
	var committed: Variant = JavaScriptBridge.eval(
		"try { localStorage.setItem(%s, %s); true } catch (e) { false }"
		% [_web_key(suffix), JSON.stringify(value)], true)
	if not committed:
		return _fail(Status.WRITE_FAILED, "browser storage write failed")
	return true


func has_save() -> bool:
	return (OS.has_feature("web") and _web_read() is String) or FileAccess.file_exists(path)


func snapshot(state: GameState1B) -> Dictionary:
	var body := state.to_dict()
	body["save_version"] = SAVE_VERSION
	body["scene_id"] = SCENE_ID
	body["planet_id"] = state.planet_id
	body["phase2a"] = state.p2.to_dict()
	body["forest_camp"] = state.camp.to_dict()
	body["forest_route"] = state.route.to_dict()
	body["lookout_survey"] = state.survey.to_dict()
	body["rover"] = state.rover.to_dict()
	body["drone"] = state.drone.to_dict()
	body["ecosystem"] = state.eco.to_dict()
	body["planet_4n"] = state.planet.to_dict()
	body["underwater"] = state.uw.to_dict()
	body["guardians"] = state.guardians.to_dict()
	body["outpost"] = state.outpost.to_dict()
	body["frontier"] = state.frontier.to_dict()
	body["cave"] = state.cave.to_dict()
	body["resources_4j"] = state.res4j.to_dict()
	body["underground_4k"] = state.ug.to_dict()
	body["companions_4l"] = state.comp.to_dict()
	body["companions_4l2"] = state.compx.to_dict()
	body["industry_4m"] = state.ind.to_dict()
	body["civilization_4o"] = state.civ.to_dict()
	body["economy_4o"] = state.market.to_dict()
	body["quests_4o"] = state.quests.to_dict()
	body["dungeons_4o"] = state.dungeons.to_dict()
	body["defense_4o"] = state.defense.to_dict()
	body["construction_4p"] = state.construction.to_dict()
	if state.blueprints != null and not state.blueprints.is_empty():
		body["blueprints_4p"] = state.blueprints.to_dict()
	if state.vehicles != null and not state.vehicles.is_default():
		body["vehicles_4p"] = state.vehicles.to_dict()
	if state.ship != null and not state.ship.is_default():
		body["ship_4p"] = state.ship.to_dict()
	if state.exp4q != null:
		body["experience_4q"] = state.exp4q.to_dict()
	if state.guardian4r != null:
		body["guardians_4r"] = state.guardian4r.to_dict()
	if state.s4s != null:
		body["sandbox_4s"] = state.s4s.to_dict()
	if state.exp4t != null:
		body["exploration_4t"] = state.exp4t.to_dict()
	if state.beacons4u != null:
		body["beacons_4u"] = state.beacons4u.to_dict()
	if state.farm != null and not state.farm.is_default():
		body["farming_s3"] = state.farm.to_dict()
	if state.surv3 != null:
		var sv: Dictionary = state.surv3.to_dict()
		if not state.surv3.is_default():
			body["survival_s3"] = sv
	if state.dest5 != null and not state.dest5.is_default():
		body["destructible_s5"] = state.dest5.to_dict()
	if state.dig6 != null and not state.dig6.is_default():
		body["dig_s6"] = state.dig6.to_dict()
	if state.symb8 != null and not state.symb8.is_default():
		body["symbiosis_s8"] = state.symb8.to_dict()
	if state.weather9 != null and not state.weather9.is_default():
		body["weather_s9"] = state.weather9.to_dict()
	if state.journal10 != null and not state.journal10.is_default():
		body["journal_s10"] = state.journal10.to_dict()
	if state.habitat.enabled:
		body["habitat_s14"] = state.habitat.to_dict()
	body["phase2b"] = state.p2b.to_dict()
	return body


func export_json(state: GameState1B) -> String:
	return JSON.stringify(snapshot(state), "\t")


func import_json(text: String, target_state: GameState1B) -> Status:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		_fail(Status.CORRUPT, "imported save is not valid JSON")
		return Status.CORRUPT
	var data: Dictionary = json.data
	var v = data.get("save_version")
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		_fail(Status.CORRUPT, "save_version missing")
		return Status.CORRUPT
	if float(int(v)) != float(v) or int(v) < MIN_SAVE_VERSION or int(v) > SAVE_VERSION:
		_fail(Status.UNSUPPORTED_VERSION, "unsupported save_version %s" % str(v))
		return Status.UNSUPPORTED_VERSION
	var errs := target_state.load_dict(data)
	if not errs.is_empty():
		_fail(Status.INVALID, "; ".join(errs))
		return Status.INVALID
	last_status = Status.OK
	last_error = ""
	return Status.OK


func save(state: GameState1B, rejected := false, confirm_conflict := false) -> bool:
	var text := JSON.stringify(snapshot(state), "\t")
	if OS.has_feature("web"):
		var previous: Variant = _web_read()
		if previous != null and not previous is String:
			return _fail(Status.WRITE_FAILED, "browser storage unavailable")
		var expected: Variant = _conflicting if confirm_conflict else _observed
		if previous != expected:
			_conflicting = previous
			return _fail(Status.CONFLICT, "Save changed in another tab. L loads it; F8 confirms overwrite.")
		if previous == null and FileAccess.file_exists(path):
			previous = FileAccess.get_file_as_string(path)
		if previous != null:
			if not previous is String:
				return _fail(Status.WRITE_FAILED, "browser storage unavailable")
			if not _web_store(".rejected" if rejected else ".bak", previous):
				return false
		if not _web_store("", text):
			return false
		_observed = text
		last_status = Status.OK
		last_error = ""
		return true
	var tmp := path + ".tmp"
	var dir_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return _fail(Status.WRITE_FAILED, "cannot open %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
	f.store_string(text)
	f.flush()
	f.close()
	# Verify what landed on disk before replacing the real save.
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(tmp)
		return _fail(Status.WRITE_FAILED, "temp file verification failed")
	if FileAccess.file_exists(path):
		var backup := path + (".rejected" if rejected else ".bak")
		if DirAccess.copy_absolute(path, backup) != OK:
			return _fail(Status.WRITE_FAILED, "could not preserve previous save")
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		return _fail(Status.WRITE_FAILED, "rename failed: %s" % error_string(err))
	last_status = Status.OK
	last_error = ""
	return true


## Reads, checks and applies the save to `state`. Returns the Status; on any
## failure `state` and the file on disk are unchanged.
func load_into(state: GameState1B) -> Status:
	var res := read()
	if res.status != Status.OK:
		return res.status
	var errs := state.load_dict(res.data)
	if not errs.is_empty():
		_fail(Status.INVALID, "; ".join(errs))
		return Status.INVALID
	last_status = Status.OK
	last_error = ""
	return Status.OK


## Parse + version/scene check only. Returns {status, data}.
func read() -> Dictionary:
	var stored: Variant = _web_read() if OS.has_feature("web") else null
	if OS.has_feature("web"):
		_observed = stored
	if stored != null and not stored is String:
		_fail(Status.INVALID, "browser storage unavailable")
		return {"status": last_status, "data": {}}
	if stored == null and not FileAccess.file_exists(path):
		_fail(Status.NO_SAVE, "no save at %s" % path)
		return {"status": Status.NO_SAVE, "data": {}}
	var text := FileAccess.get_file_as_string(path) if stored == null else String(stored)
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		_fail(Status.CORRUPT, "save is not valid JSON (line %d: %s)" % [json.get_error_line(), json.get_error_message()])
		return {"status": Status.CORRUPT, "data": {}}
	var data: Dictionary = json.data
	var v = data.get("save_version")
	if (v == 1 and data.has("phase2a")) or ((v == 1 or v == 2) and data.has("phase2b")):
		_fail(Status.INVALID, "SaveV%s cannot carry a later phase block" % v)
		return {"status": Status.INVALID, "data": {}}
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		_fail(Status.CORRUPT, "save_version missing")
		return {"status": Status.CORRUPT, "data": {}}
	if float(int(v)) != float(v) or int(v) < MIN_SAVE_VERSION or int(v) > SAVE_VERSION:   # 1, 2 or 3 exactly (1.5, 4 -> unsupported)
		_fail(Status.UNSUPPORTED_VERSION, "save_version %s is not supported (expected %d..%d)" % [v, MIN_SAVE_VERSION, SAVE_VERSION])
		return {"status": Status.UNSUPPORTED_VERSION, "data": {}}
	# Phase 2B: the second planet is a temporary zone of the same scene.
	var planets := ["forest_planet", "spore_moon"] if int(v) == SAVE_VERSION else ["forest_planet"]
	if (not data.get("scene_id") is String or data.scene_id != SCENE_ID
			or not data.get("planet_id") is String or not planets.has(data.planet_id)):
		_fail(Status.INVALID, "unknown scene or planet")
		return {"status": Status.INVALID, "data": {}}
	last_status = Status.OK
	return {"status": Status.OK, "data": data}


func delete_save() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("localStorage.removeItem(%s); localStorage.removeItem(%s)" % [_web_key(), _web_key(".bak")], true)
	for p in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _fail(s: Status, msg: String) -> bool:
	last_status = s
	last_error = msg
	return false
