class_name SaveService
extends RefCounted
## SaveV1 for Phase 1B in user://. One JSON snapshot per file.
##
## Web commits the same JSON synchronously to localStorage and can read old
## user:// snapshots. Native writes are atomic: the new snapshot goes to "<path>.tmp", the previous file
## is copied to "<path>.bak", then the temp file replaces the save. A file that
## fails to parse, has an unknown save_version or fails validation is reported
## and never modified or overwritten by a load.

const SAVE_VERSION := 1
const DEFAULT_PATH := "user://starlit_1b_save.json"
const SCENE_ID := "forest_landing"

enum Status { OK, NO_SAVE, CORRUPT, UNSUPPORTED_VERSION, INVALID, WRITE_FAILED }

var path := DEFAULT_PATH
var last_status := Status.OK
var last_error := ""


func _init(p_path := DEFAULT_PATH) -> void:
	path = p_path


static func status_name(s: Status) -> String:
	return ["ok", "no_save", "corrupt", "unsupported_version", "invalid", "write_failed"][s]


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
	return body


func save(state: GameState1B) -> bool:
	var text := JSON.stringify(snapshot(state), "\t")
	if OS.has_feature("web"):
		var previous: Variant = _web_read()
		if previous == null and FileAccess.file_exists(path):
			previous = FileAccess.get_file_as_string(path)
		if previous != null:
			if not previous is String:
				return _fail(Status.WRITE_FAILED, "browser storage unavailable")
			if not _web_store(".bak", previous):
				return false
		if not _web_store("", text):
			return false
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
	var had_backup := false
	if FileAccess.file_exists(path):
		had_backup = DirAccess.copy_absolute(path, path + ".bak") == OK
		DirAccess.remove_absolute(path)
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		if had_backup and not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
			DirAccess.copy_absolute(path + ".bak", path)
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
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		_fail(Status.CORRUPT, "save_version missing")
		return {"status": Status.CORRUPT, "data": {}}
	if float(v) != float(int(v)) or int(v) != SAVE_VERSION:
		_fail(Status.UNSUPPORTED_VERSION, "save_version %s is not supported (expected %d)" % [v, SAVE_VERSION])
		return {"status": Status.UNSUPPORTED_VERSION, "data": {}}
	if String(data.get("scene_id", "")) != SCENE_ID:
		_fail(Status.INVALID, "scene_id %s unknown" % data.get("scene_id"))
		return {"status": Status.INVALID, "data": {}}
	last_status = Status.OK
	return {"status": Status.OK, "data": data}


func archive_rejected() -> bool:
	if OS.has_feature("web"):
		var stored: Variant = _web_read()
		if stored != null:
			if not stored is String:
				return false
			if not _web_store(".rejected", stored):
				return false
			JavaScriptBridge.eval("try { localStorage.removeItem(%s); } catch (e) {}" % _web_key(), true)
			return true
	return DirAccess.rename_absolute(path, path + ".rejected") == OK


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
