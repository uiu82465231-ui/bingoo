class_name WeatherControllerS9
extends Node3D
## Sprint 9 bioluminescent weather, scene side (`ForestLanding.weather_ctl`). Renders `state.weather9` (WeatherS9):
##   - Material-only bioluminescence: the two shared glow materials (WorldMeshBuilderS5 "S5Glow": crystal / ore outcrops,
##     glowing bushes, tree glow tips, mushroom rings; MegafaunaMeshS7 "S7MegaGlow": Titan back mushrooms, Leviathan wing rims and
##     tendrils, Behemoth crystal spines) get brighter during spore rain / starfall, more at dusk and deep night. Both materials
##     are unshaded (the Compatibility renderer ignores EMISSION in unshaded mode), so the boost is their albedo multiplier, an
##     HDR factor over the vertex colours. One write per material, only when the level moves past GLOW_EPS. No light nodes.
##     The glow materials ignore fog (`disable_fog`), so glowing giants and outcrops stay visual guides inside the spore mist.
##   - Spore mist: during spore rain the forest WorldEnvironment gets a soft depth fog (far edges of the view first).
##   - One CPUParticles3D of falling spores / starlit motes anchored to the explorer, sized by the 4U graphics preset.
##   - A cozy HUD badge while an event is active, a toast when the weather changes (held back while a modal, menu or
##     fight is on), and a soft ambient loop on the Ambient bus (Settings volumes / mute apply).
## Fog, motes and glow are off aboard the ship (location != "planet"), underground (caves, L-1..L-5, dungeons) and on the
## Spore moon, and come back on the way out. Nothing here is saved; no node it adds can trigger an occlusion rescan
## (particles and HUD controls only).

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const GLOW_EPS := 0.01
const FOG_EPS := 0.004
const WORLD_GLOW_GAIN := 0.5          # world glow level = 1 + gain * weather glow * light-phase factor
const MEGA_GLOW_GAIN := 0.8           # the giants glow brighter than the world (landmarks)
const PHASE_GLOW := {"misty_dawn": 0.6, "blue_dusk": 0.8, "deep_night": 1.0}
const FOG_MAX := 0.42                 # depth-fog cover at the far edge of the view at full spore rain
const FOG_BEGIN := 24.0
const FOG_END := 46.0
const FOG_COLOR := Color(0.30, 0.52, 0.52)
## Mote count per graphics preset ("low" stays ultra-light for WebGL / SwiftShader).
const MOTES_BY_PRESET := {"low": 12, "medium": 40, "high": 80}
const AMBIENT_EVERY_S := 3.6
const AMBIENT_DB := -24.0

var host                                # ForestLanding
var motes: CPUParticles3D
var _env: Environment
var _base_fog := {}
var _fog_applied := 0.0                 # fog amount currently written (0 = base fog)
var world_glow := 1.0                   # level currently on the S5 glow material
var mega_glow := 1.0                    # level currently on the S7 megafauna glow material
var glow_writes := 0                    # material writes (QA: idle clear weather writes nothing)
var fog_writes := 0
var surface_visible := false
var _motes_kind := ""
var _motes_amount := -1
var _last_kind := ""
var _pending_toast := ""
var toasts_shown := 0
var last_toast := ""
var _amb_left := 0.0
var ambient_plays := 0


func setup(p_host) -> void:
	host = p_host
	name = "WeatherCtlS9"
	var we := host.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_env = we.environment if we != null else null
	if _env != null:
		_base_fog = {"enabled": _env.fog_enabled, "mode": _env.fog_mode, "density": _env.fog_density,
			"begin": _env.fog_depth_begin, "end": _env.fog_depth_end, "curve": _env.fog_depth_curve,
			"color": _env.fog_light_color, "energy": _env.fog_light_energy, "scatter": _env.fog_sun_scatter,
			"aerial": _env.fog_aerial_perspective, "height_density": _env.fog_height_density}
	for m: StandardMaterial3D in [WorldMeshBuilderS5.glow_material(), MegafaunaMeshS7.glow_material()]:
		m.disable_fog = true
	motes = CPUParticles3D.new()
	motes.name = "WeatherMotesS9"
	motes.local_coords = false
	motes.emitting = false
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(12.0, 0.5, 9.0)
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PlanetController._dot_texture()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	q.material = m
	motes.mesh = q
	add_child(motes)
	_style_motes(WeatherS9.KIND_SPORE_RAIN)


func weather() -> WeatherS9:
	return host.state.weather9 if host != null and host.state != null else null


## The explorer is out on the home planet's surface (not aboard, not underground, not on the moon).
func surface_ok() -> bool:
	var st = host.state
	if st == null or st.planet_id != Phase2BState.HOME or st.location != "planet":
		return false
	if st.ug != null and st.ug.is_underground():
		return false
	return not st.cave.in_cave and not st.in_dungeon()


func graphics_preset() -> String:
	var mu = host.get("menu_ui")
	if mu != null and mu.settings != null:
		return String(mu.settings.graphics_preset)
	return "high"


func motes_cap() -> int:
	return int(MOTES_BY_PRESET.get(graphics_preset(), MOTES_BY_PRESET.high))


func tick(delta: float) -> void:
	var w := weather()
	if w == null:
		return
	surface_visible = surface_ok()
	var on_home: bool = host.state.planet_id == Phase2BState.HOME
	# Bioluminescence (also off underground / aboard / on the moon: the shared materials go back to 1.0).
	var g := w.glow_intensity() * float(PHASE_GLOW.get(_light_phase(), 0.8)) if surface_visible else 0.0
	_set_glow(1.0 + WORLD_GLOW_GAIN * g, 1.0 + MEGA_GLOW_GAIN * g)
	_set_fog(w.fog_density() if surface_visible else 0.0)
	_tick_motes(w)
	_tick_badge(w, on_home)
	_tick_toast(w, on_home)
	_tick_ambient(w, delta)


func _light_phase() -> String:
	var p = host.state.planet
	return String(p.light_phase()) if p != null else "blue_dusk"


func _set_glow(world_level: float, mega_level: float) -> void:
	if absf(world_level - world_glow) > GLOW_EPS or (world_level == 1.0 and world_glow != 1.0):
		world_glow = world_level
		WorldMeshBuilderS5.glow_material().albedo_color = Color(world_level, world_level, world_level, 1.0)
		glow_writes += 1
	if absf(mega_level - mega_glow) > GLOW_EPS or (mega_level == 1.0 and mega_glow != 1.0):
		mega_glow = mega_level
		MegafaunaMeshS7.glow_material().albedo_color = Color(mega_level, mega_level, mega_level, 1.0)
		glow_writes += 1


func _set_fog(amount: float) -> void:
	if _env == null:
		return
	if amount <= FOG_EPS:
		if _fog_applied > 0.0:
			_restore_fog()
		return
	if absf(amount - _fog_applied) <= FOG_EPS:
		return
	if _fog_applied <= 0.0:
		_env.fog_enabled = true
		_env.fog_mode = Environment.FOG_MODE_DEPTH
		_env.fog_depth_begin = FOG_BEGIN
		_env.fog_depth_end = FOG_END
		_env.fog_depth_curve = 1.0
		_env.fog_light_color = FOG_COLOR
		_env.fog_light_energy = 1.0
		_env.fog_sun_scatter = 0.0
		_env.fog_aerial_perspective = 0.0
		_env.fog_height_density = 0.0
	_env.fog_density = FOG_MAX * amount
	_fog_applied = amount
	fog_writes += 1


func _restore_fog() -> void:
	_fog_applied = 0.0
	fog_writes += 1
	if _base_fog.is_empty():
		_env.fog_enabled = false
		return
	_env.fog_enabled = bool(_base_fog.enabled)
	_env.fog_mode = int(_base_fog.mode) as Environment.FogMode
	_env.fog_density = float(_base_fog.density)
	_env.fog_depth_begin = float(_base_fog.begin)
	_env.fog_depth_end = float(_base_fog.end)
	_env.fog_depth_curve = float(_base_fog.curve)
	_env.fog_light_color = _base_fog.color
	_env.fog_light_energy = float(_base_fog.energy)
	_env.fog_sun_scatter = float(_base_fog.scatter)
	_env.fog_aerial_perspective = float(_base_fog.aerial)
	_env.fog_height_density = float(_base_fog.height_density)


func fog_on() -> bool:
	return _fog_applied > 0.0


func _style_motes(kind: String) -> void:
	_motes_kind = kind
	var col := Color(0.55, 1.0, 0.82, 0.8)
	if kind == WeatherS9.KIND_STARFALL:
		col = Color(1.0, 0.93, 0.7, 0.9)
		motes.lifetime = 2.6
		motes.direction = Vector3(0.45, -1.0, 0.2)
		motes.spread = 8.0
		motes.gravity = Vector3(0.0, -0.4, 0.0)
		motes.initial_velocity_min = 2.2
		motes.initial_velocity_max = 3.2
		motes.scale_amount_min = 0.5
		motes.scale_amount_max = 0.9
	else:
		motes.lifetime = 4.0
		motes.direction = Vector3(0.12, -1.0, 0.05)
		motes.spread = 18.0
		motes.gravity = Vector3(0.0, -0.25, 0.0)
		motes.initial_velocity_min = 0.7
		motes.initial_velocity_max = 1.3
		motes.scale_amount_min = 0.7
		motes.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(col.r, col.g, col.b, 0.0), col, col, Color(col.r, col.g, col.b, 0.0)])
	motes.color_ramp = ramp


func _tick_motes(w: WeatherS9) -> void:
	var want := surface_visible and w.is_active() and w.event_ease() > 0.05
	if want:
		if w.kind != _motes_kind:
			_style_motes(w.kind)
		var cap := motes_cap()
		if cap != _motes_amount:
			_motes_amount = cap
			motes.amount = cap
		motes.global_position = host.player.global_position + Vector3(0.0, 6.0, 0.0)
	if motes.emitting != want:
		motes.emitting = want
	# hidden at once aboard / underground / on the moon; on the surface the last motes finish their fall
	if motes.visible != surface_visible:
		motes.visible = surface_visible


func badge_text(w: WeatherS9) -> String:
	if not w.is_active():
		return ""
	var mins := int(ceil(float(w.remaining_ms) / 60000.0))
	var left := "%dm" % mins if mins > 1 else "%ds" % int(ceil(float(w.remaining_ms) / 1000.0))
	if w.kind == WeatherS9.KIND_SPORE_RAIN:
		return "Spore Rain · %s · crops x1.5" % left
	return "Starfall · %s · bright glow" % left


func _tick_badge(w: WeatherS9, on_home: bool) -> void:
	if host.hud == null:
		return
	var col := Color(0.55, 1.0, 0.82) if w.kind == WeatherS9.KIND_SPORE_RAIN else Color(1.0, 0.88, 0.58)
	host.hud.set_weather_badge(badge_text(w) if on_home else "", col)


func _tick_toast(w: WeatherS9, on_home: bool) -> void:
	if w.kind != _last_kind:
		var first := _last_kind == ""
		_last_kind = w.kind
		if not first and on_home:
			match w.kind:
				WeatherS9.KIND_SPORE_RAIN:
					_pending_toast = "Spore rain drifts in · crops grow 1.5x and the giants glow through the mist"
				WeatherS9.KIND_STARFALL:
					_pending_toast = "Starfall! Starlit motes drift down · glowing landmarks shine brighter"
				_:
					_pending_toast = "The sky clears"
	if _pending_toast == "" or not on_home or host.hud == null or host.hud.toast_text() != "":
		return
	if host.combat_paused() or _in_fight():
		return
	last_toast = _pending_toast
	_pending_toast = ""
	toasts_shown += 1
	host.hud.show_toast(last_toast, 3.2)


func pending_toast() -> String:
	return _pending_toast


func _in_fight() -> bool:
	if host.guardian_ctl != null and host.guardian_ctl.active_boss != null:
		return true
	return host.beacon_ctl != null and host.beacon_ctl.in_combat()


func _tick_ambient(w: WeatherS9, delta: float) -> void:
	if not surface_visible or not w.is_active() or w.event_ease() < 0.3:
		_amb_left = 0.0
		return
	_amb_left -= delta
	if _amb_left > 0.0:
		return
	_amb_left = AMBIENT_EVERY_S
	ambient_plays += 1
	SfxSynthScript.play_tone(self, &"ambient_rain" if w.kind == WeatherS9.KIND_SPORE_RAIN else &"ambient_wind", AMBIENT_DB)


func debug() -> Dictionary:
	var d := weather().debug() if weather() != null else {}
	d["surface"] = surface_visible
	d["world_glow"] = snappedf(world_glow, 0.001)
	d["mega_glow"] = snappedf(mega_glow, 0.001)
	d["glow_writes"] = glow_writes
	d["fog"] = snappedf(_fog_applied, 0.001)
	d["motes"] = motes.emitting
	d["motes_amount"] = motes.amount
	d["badge"] = host.hud.weather_badge_text() if host.hud != null else ""
	d["toasts"] = toasts_shown
	return d
