class_name SpriteManifest
extends RefCounted
## Reads assets/asset_manifest.json (Phase 1A start pack) and builds SpriteFrames
## in the exact frame order the manifest lists.
##
## Frame timing: every animation plays at ANIMATION_FPS (10) and each frame's
## relative duration is duration_ms / 100, so a 110 ms frame lasts 1.1 ticks.
## Pivot: manifest pivots are pixels from the top-left of a 256x256 canvas. For a
## centered Sprite3D the offset is (center - pivot) with Y flipped to Y-up, e.g.
## the feet pivot [128,232] becomes offset (0, 104).

const DEFAULT_PATH := "res://assets/asset_manifest.json"
## Phase 1B pack: manifest paths ("assets/frames/...") resolve next to the manifest.
const PHASE_1B_PATH := "res://assets/phase_1b/asset_manifest_1b.json"
const PHASE_1B_ROOT := "res://assets/phase_1b/"
const RESOURCE_ROOT := "res://"
const ANIMATION_FPS := 10.0
const SUPPORTED_VERSION := 1

static var _cache: Dictionary = {}

var path := ""
## Prefix joined with each asset "path" from the manifest.
var resource_root := RESOURCE_ROOT
var data: Dictionary = {}
var errors := PackedStringArray()


static func load_default() -> SpriteManifest:
	return load_from(DEFAULT_PATH)


static func load_phase_1b() -> SpriteManifest:
	return load_from(PHASE_1B_PATH, true, PHASE_1B_ROOT)


static func load_from(p_path: String, use_cache := true, p_root := RESOURCE_ROOT) -> SpriteManifest:
	if use_cache and _cache.has(p_path):
		return _cache[p_path]
	var manifest := SpriteManifest.new()
	manifest.resource_root = p_root
	manifest._load(p_path)
	if use_cache:
		_cache[p_path] = manifest
	return manifest


static func from_dictionary(p_data: Dictionary) -> SpriteManifest:
	var manifest := SpriteManifest.new()
	manifest.path = "<memory>"
	manifest.data = p_data
	manifest.validate()
	return manifest


func is_valid() -> bool:
	return errors.is_empty() and not data.is_empty()


func asset_keys() -> Array:
	return data.get("assets", {}).keys()


func animation_names() -> Array:
	return data.get("animations", {}).keys()


func has_asset(key: String) -> bool:
	return data.get("assets", {}).has(key)


func has_animation(anim: String) -> bool:
	return data.get("animations", {}).has(anim)


func asset_path(key: String) -> String:
	return resource_root + String(data["assets"][key]["path"])


func pivot_px(key: String) -> Vector2:
	var p: Array = data["assets"][key]["pivot_px"]
	return Vector2(p[0], p[1])


func canvas_px(key: String) -> Vector2:
	var c: Array = data["assets"][key]["canvas_px"]
	return Vector2(c[0], c[1])


## Offset for a centered Sprite3D/AnimatedSprite3D so the pivot sits on the node origin.
func sprite_offset(key: String) -> Vector2:
	var center := canvas_px(key) * 0.5
	var pivot := pivot_px(key)
	return Vector2(center.x - pivot.x, pivot.y - center.y)


func is_looping(anim: String) -> bool:
	return bool(data["animations"][anim].get("loop", false))


func frame_keys(anim: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: Dictionary in data["animations"][anim]["frames"]:
		out.append(String(f["asset"]))
	return out


func frame_durations_ms(anim: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f: Dictionary in data["animations"][anim]["frames"]:
		out.append(float(f["duration_ms"]))
	return out


func total_duration_sec(anim: String) -> float:
	var total := 0.0
	for ms in frame_durations_ms(anim):
		total += ms
	return total / 1000.0


static func duration_to_relative(duration_ms: float) -> float:
	return duration_ms / (1000.0 / ANIMATION_FPS)


func texture(key: String) -> Texture2D:
	return load(asset_path(key)) as Texture2D


func icon_texture(item_or_slot: String) -> Texture2D:
	var key := String(data.get("icons", {}).get(item_or_slot, ""))
	if key.is_empty() or not has_asset(key):
		return null
	return texture(key)


func event_animation(event_id: String) -> String:
	var ev = data.get("events", {}).get(event_id, {})
	return String(ev.get("animation", "")) if typeof(ev) == TYPE_DICTIONARY else ""


func event_at_ms(event_id: String) -> int:
	var ev = data.get("events", {}).get(event_id, {})
	return int(ev.get("at_ms", -1)) if typeof(ev) == TYPE_DICTIONARY else -1


func hud_texture(slot: String) -> Texture2D:
	var key := String(data.get("hud", {}).get(slot, ""))
	if key.is_empty() or not has_asset(key):
		return null
	return texture(key)


## Build SpriteFrames for the given manifest animations. When strip_prefix is set
## ("player_"), the SpriteFrames animation is named without it ("idle").
func build_sprite_frames(anims: Array, strip_prefix := "") -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for anim: String in anims:
		if not has_animation(anim):
			push_error("SpriteManifest: missing animation '%s'" % anim)
			continue
		var name := StringName(anim.trim_prefix(strip_prefix))
		frames.add_animation(name)
		frames.set_animation_loop(name, is_looping(anim))
		frames.set_animation_speed(name, ANIMATION_FPS)
		for f: Dictionary in data["animations"][anim]["frames"]:
			var tex := texture(String(f["asset"]))
			if tex == null:
				push_error("SpriteManifest: cannot load texture for '%s'" % f["asset"])
				continue
			frames.add_frame(name, tex, duration_to_relative(float(f["duration_ms"])))
	return frames


func validate() -> void:
	errors.clear()
	if int(data.get("version", -1)) != SUPPORTED_VERSION:
		errors.append("unsupported manifest version %s" % str(data.get("version")))
	var assets = data.get("assets")
	if typeof(assets) != TYPE_DICTIONARY or assets.is_empty():
		errors.append("'assets' must be a non-empty object")
		return
	for key: String in assets:
		var a = assets[key]
		if typeof(a) != TYPE_DICTIONARY:
			errors.append("asset %s is not an object" % key)
			continue
		if typeof(a.get("path")) != TYPE_STRING or not String(a["path"]).ends_with(".png"):
			errors.append("asset %s has no PNG path" % key)
		for field in ["pivot_px", "canvas_px"]:
			var v = a.get(field)
			if typeof(v) != TYPE_ARRAY or v.size() != 2:
				errors.append("asset %s field %s must be [x, y]" % [key, field])
		if errors.is_empty():
			var c: Vector2 = canvas_px(key)
			var p: Vector2 = pivot_px(key)
			if p.x < 0 or p.y < 0 or p.x > c.x or p.y > c.y:
				errors.append("asset %s pivot %s outside canvas %s" % [key, p, c])
	var anims = data.get("animations")
	if typeof(anims) != TYPE_DICTIONARY or anims.is_empty():
		errors.append("'animations' must be a non-empty object")
		return
	for anim: String in anims:
		var frames = anims[anim].get("frames")
		if typeof(frames) != TYPE_ARRAY or frames.is_empty():
			errors.append("animation %s has no frames" % anim)
			continue
		for f in frames:
			if not assets.has(String(f.get("asset", ""))):
				errors.append("animation %s references missing asset %s" % [anim, f.get("asset")])
			if float(f.get("duration_ms", 0)) <= 0.0:
				errors.append("animation %s has a non-positive duration" % anim)
	for slot in data.get("icons", {}):
		if not assets.has(String(data["icons"][slot])):
			errors.append("icon %s references missing asset" % slot)
	for ev in data.get("events", {}):
		# 1A events are plain strings (gameplay hook names); 1B ones are objects.
		if typeof(data["events"][ev]) != TYPE_DICTIONARY:
			continue
		var ev_anim := String(data["events"][ev].get("animation", ""))
		if not ev_anim.is_empty() and not anims.has(ev_anim):
			errors.append("event %s references missing animation %s" % [ev, ev_anim])
	for slot in data.get("hud", {}):
		if not assets.has(String(data["hud"][slot])):
			errors.append("hud slot %s references missing asset" % slot)


func _load(p_path: String) -> void:
	path = p_path
	if not FileAccess.file_exists(p_path):
		errors.append("manifest not found: %s" % p_path)
		return
	var text := FileAccess.get_file_as_string(p_path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("manifest is not a JSON object: %s" % p_path)
		return
	data = parsed
	validate()


## Optional field art. A missing or wrongly packed sheet leaves the normal
## AssetLibrary4V / 4D pipeline intact. Never slice textures during movement.
const FIELD_SHEETS := {
	"dash": Vector3i(80, 4, 8), "mine": Vector3i(80, 5, 8),
	"shoot": Vector3i(80, 3, 8), "swim": Vector3i(80, 6, 8),
	"climb": Vector3i(80, 6, 8), "mount": Vector3i(80, 4, 8),
	"hit": Vector3i(80, 2, 8), "down": Vector3i(80, 2, 8),
	"revive": Vector3i(80, 4, 8), "flight": Vector3i(64, 4, 56),
	"idle": Vector3i(80, 6, 8), "walk": Vector3i(80, 12, 8),
	"aim": Vector3i(80, 1, 8), "lumen": Vector3i(64, 4, 3), "glint": Vector3i(16, 1, 1)
}
static var _field_cache := {}


static func field_sheet(id: String) -> Array:
	if not FIELD_SHEETS.has(id):
		return []
	if _field_cache.has(id):
		return _field_cache[id]
	var layout: Vector3i = FIELD_SHEETS[id]
	var tex := study_texture(id)
	if tex == null or tex.get_size() != Vector2(layout.x * layout.y, layout.x * layout.z):
		var file := "res://assets/sprites/expedition/%s.png" % id
		tex = load(file) as Texture2D if ResourceLoader.exists(file) else null
	var rows := []
	_field_cache[id] = rows
	if not tex or tex.get_size() != Vector2(layout.x * layout.y, layout.x * layout.z):
		return rows
	for y in layout.z:
		var frames := []
		for x in layout.y:
			var tile := AtlasTexture.new()
			tile.atlas = tex
			tile.region = Rect2(x * layout.x, y * layout.x, layout.x, layout.x)
			tile.filter_clip = true
			frames.append(tile)
		rows.append(frames)
	return rows


# Only explicit review flags opt into isolated review profiles.
static func review_id() -> String:
	for flag in OS.get_cmdline_user_args():
		if flag == "--art=A" or flag == "--art=B":
			return flag.right(1)
	return ""


static func study_id() -> String:
	var review := review_id()
	return "B" if review.is_empty() else review


static var _study_textures := {}


static func study_texture(id: String) -> Texture2D:
	if _study_textures.has(id):
		return _study_textures[id]
	if not id.is_valid_identifier():
		return null
	var file := "res://assets/sprites/studies/%s/%s.png" % [study_id(), id]
	_study_textures[id] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _study_textures[id]
