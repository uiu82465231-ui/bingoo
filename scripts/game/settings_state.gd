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
## Phase 4U graphics preset (low | medium | high): sun shadows, shadow map size, MSAA and particle counts.
## Visual only: gameplay, collision and simulation never read it.
var graphics_preset := "high"
const GRAPHICS_PRESETS := {
	"low": {"shadows": false, "shadow_size": 1024, "msaa": Viewport.MSAA_DISABLED, "particles": 0.4, "particle_quality": "low"},
	"medium": {"shadows": true, "shadow_size": 2048, "msaa": Viewport.MSAA_DISABLED, "particles": 0.7, "particle_quality": "medium"},
	"high": {"shadows": true, "shadow_size": 4096, "msaa": Viewport.MSAA_2X, "particles": 1.0, "particle_quality": "high"},
}
# Audio (0..100 integer percentages)
var master_vol := 85
var music_vol := 75
var ambient_vol := 80
var sfx_vol := 85
var ui_vol := 80
## Phase 4V: the three SFX sub-buses (Combat / Creature / Industrial send into SFX).
var combat_vol := 85
var creature_vol := 80
var industrial_vol := 70
const BUS_FIELDS := {"Master": "master_vol", "Music": "music_vol", "Ambient": "ambient_vol", "SFX": "sfx_vol",
	"Combat": "combat_vol", "UI": "ui_vol", "Creature": "creature_vol", "Industrial": "industrial_vol"}
# Accessibility
var ui_scale := 1.0              # 0.9, 1.0, 1.15, 1.25
var screen_shake := true
var reduced_flash := false
var damage_numbers := true
var shape_indicators := true
## Sprint 11 Calm Planet: camera zoom (orthographic size, 10..26; 10.8 = the shipped framing), Explore HUD and the collapsed
## quest tracker. View only: gameplay never reads them.
const ZOOM_MIN := 10.0
const ZOOM_MAX := 26.0
const ZOOM_DEFAULT := 10.8
var camera_zoom := ZOOM_DEFAULT
var explore_hud := false
var quest_tracker_collapsed := false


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
		"graphics_preset": graphics_preset,
		"master_vol": master_vol,
		"music_vol": music_vol,
		"ambient_vol": ambient_vol,
		"sfx_vol": sfx_vol,
		"ui_vol": ui_vol,
		"combat_vol": combat_vol,
		"creature_vol": creature_vol,
		"industrial_vol": industrial_vol,
		"ui_scale": ui_scale,
		"screen_shake": screen_shake,
		"reduced_flash": reduced_flash,
		"damage_numbers": damage_numbers,
		"shape_indicators": shape_indicators,
		"camera_zoom": camera_zoom,
		"explore_hud": explore_hud,
		"quest_tracker_collapsed": quest_tracker_collapsed,
	}


func load_dict(d: Dictionary) -> void:
	vsync = bool(d.get("vsync", vsync))
	fps_limit = clampi(int(d.get("fps_limit", fps_limit)), 0, 240)
	fullscreen = bool(d.get("fullscreen", fullscreen))
	pixel_filter = bool(d.get("pixel_filter", pixel_filter))
	var pq := String(d.get("particle_quality", particle_quality))
	if pq in ["low", "medium", "high"]:
		particle_quality = pq
	var gp := String(d.get("graphics_preset", graphics_preset))
	if GRAPHICS_PRESETS.has(gp):
		graphics_preset = gp
	master_vol = clampi(int(d.get("master_vol", master_vol)), 0, 100)
	music_vol = clampi(int(d.get("music_vol", music_vol)), 0, 100)
	ambient_vol = clampi(int(d.get("ambient_vol", ambient_vol)), 0, 100)
	sfx_vol = clampi(int(d.get("sfx_vol", sfx_vol)), 0, 100)
	ui_vol = clampi(int(d.get("ui_vol", ui_vol)), 0, 100)
	combat_vol = clampi(int(d.get("combat_vol", combat_vol)), 0, 100)
	creature_vol = clampi(int(d.get("creature_vol", creature_vol)), 0, 100)
	industrial_vol = clampi(int(d.get("industrial_vol", industrial_vol)), 0, 100)
	ui_scale = clampf(float(d.get("ui_scale", ui_scale)), 0.85, 1.35)
	screen_shake = bool(d.get("screen_shake", screen_shake))
	reduced_flash = bool(d.get("reduced_flash", reduced_flash))
	damage_numbers = bool(d.get("damage_numbers", damage_numbers))
	shape_indicators = bool(d.get("shape_indicators", shape_indicators))
	var cz: Variant = d.get("camera_zoom", camera_zoom)
	if (cz is float or cz is int) and is_finite(float(cz)):
		camera_zoom = clampf(float(cz), ZOOM_MIN, ZOOM_MAX)
	explore_hud = bool(d.get("explore_hud", explore_hud))
	quest_tracker_collapsed = bool(d.get("quest_tracker_collapsed", quest_tracker_collapsed))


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
	AudioBuses4V.apply(self)
	if not DisplayServer.get_name().to_lower().contains("headless") and not OS.has_feature("web"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Phase 4V: volume (0..100) of a bus by name; unknown buses read 100.
func volume_for(bus: String) -> int:
	return int(get(String(BUS_FIELDS[bus]))) if BUS_FIELDS.has(bus) else 100


func set_volume(bus: String, pct: int) -> bool:
	if not BUS_FIELDS.has(bus):
		return false
	set(String(BUS_FIELDS[bus]), clampi(pct, 0, 100))
	return true


## Phase 4U: choose a preset (also sets particle_quality to match).
func set_graphics_preset(p: String) -> bool:
	if not GRAPHICS_PRESETS.has(p):
		return false
	graphics_preset = p
	particle_quality = String(GRAPHICS_PRESETS[p].particle_quality)
	return true


## Applies the preset to a running scene: every DirectionalLight3D's shadows, the shadow atlas size, the
## viewport MSAA and the particle multiplier used by ActionJuice bursts. Returns what was applied (for QA).
func apply_graphics(scene: Node) -> Dictionary:
	var g: Dictionary = GRAPHICS_PRESETS.get(graphics_preset, GRAPHICS_PRESETS.high)
	ActionJuice.particle_scale = float(g.particles)
	var suns := 0
	if scene != null and scene.is_inside_tree():
		for n in scene.find_children("*", "DirectionalLight3D", true, false):
			(n as DirectionalLight3D).shadow_enabled = bool(g.shadows)
			suns += 1
		if scene is ForestLanding:
			(scene as ForestLanding).apply_world_graphics(self)
		var vp := scene.get_viewport()
		if vp != null:
			vp.msaa_3d = int(g.msaa) as Viewport.MSAA
		RenderingServer.directional_shadow_atlas_set_size(int(g.shadow_size), true)
	return {"preset": graphics_preset, "shadows": bool(g.shadows), "suns": suns, "msaa": int(g.msaa), "particles": float(g.particles)}
