class_name SettingsState
extends RefCounted
## Phase 4Q Persistent Graphics, Audio, Controls & Accessibility Settings.
## Saves to user://starlit_settings.json (and localStorage on Web).

const DEFAULT_PATH := "user://starlit_settings.json"
const WEB_KEY := "STARLiT/settings_v1"
const VERSION := 1

var path := DEFAULT_PATH
# Graphics
var vsync := true
var fps_limit := 0               # 0 = uncapped, 30, 60, 120
var fullscreen := false
var pixel_filter := true
var particle_quality := "high"   # low | medium | high
# Audio (0..100 integer percentages)
var master_vol := 85
var music_vol := 75
var ambient_vol := 80
var sfx_vol := 85
var ui_vol := 80
# Accessibility
var ui_scale := 1.0              # 0.9, 1.0, 1.15, 1.25
var screen_shake := true
var reduced_flash := false
var damage_numbers := true
var shape_indicators := true


func _init(p_path := DEFAULT_PATH) -> void:
	path = p_path


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"vsync": vsync,
		"fps_limit": fps_limit,
		"fullscreen": fullscreen,
		"pixel_filter": pixel_filter,
		"particle_quality": particle_quality,
		"master_vol": master_vol,
		"music_vol": music_vol,
		"ambient_vol": ambient_vol,
		"sfx_vol": sfx_vol,
		"ui_vol": ui_vol,
		"ui_scale": ui_scale,
		"screen_shake": screen_shake,
		"reduced_flash": reduced_flash,
		"damage_numbers": damage_numbers,
		"shape_indicators": shape_indicators,
	}


func load_dict(d: Dictionary) -> void:
	vsync = bool(d.get("vsync", vsync))
	fps_limit = clampi(int(d.get("fps_limit", fps_limit)), 0, 240)
	fullscreen = bool(d.get("fullscreen", fullscreen))
	pixel_filter = bool(d.get("pixel_filter", pixel_filter))
	var pq := String(d.get("particle_quality", particle_quality))
	if pq in ["low", "medium", "high"]:
		particle_quality = pq
	master_vol = clampi(int(d.get("master_vol", master_vol)), 0, 100)
	music_vol = clampi(int(d.get("music_vol", music_vol)), 0, 100)
	ambient_vol = clampi(int(d.get("ambient_vol", ambient_vol)), 0, 100)
	sfx_vol = clampi(int(d.get("sfx_vol", sfx_vol)), 0, 100)
	ui_vol = clampi(int(d.get("ui_vol", ui_vol)), 0, 100)
	ui_scale = clampf(float(d.get("ui_scale", ui_scale)), 0.85, 1.35)
	screen_shake = bool(d.get("screen_shake", screen_shake))
	reduced_flash = bool(d.get("reduced_flash", reduced_flash))
	damage_numbers = bool(d.get("damage_numbers", damage_numbers))
	shape_indicators = bool(d.get("shape_indicators", shape_indicators))


func save() -> bool:
	var txt := JSON.stringify(to_dict(), "\t")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem(%s, %s); true } catch(e) { false }" % [JSON.stringify(WEB_KEY), JSON.stringify(txt)], true)
		return true
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(txt)
	f.close()
	return true


func load_saved() -> bool:
	var raw := ""
	if OS.has_feature("web"):
		var w: Variant = JavaScriptBridge.eval("try { localStorage.getItem(%s) } catch(e) { null }" % JSON.stringify(WEB_KEY), true)
		if w is String:
			raw = w
	elif FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			raw = f.get_as_text()
			f.close()
	if raw == "":
		return false
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		load_dict(parsed)
		return true
	return false


func apply_to_engine() -> void:
	Engine.max_fps = fps_limit
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, master_vol <= 0)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.001, float(master_vol) / 100.0)))
	if not DisplayServer.get_name().to_lower().contains("headless") and not OS.has_feature("web"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
