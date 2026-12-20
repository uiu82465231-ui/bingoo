class_name PlanetController
extends Node3D
## Phase 4N Living Planet, scene side. Renders `state.planet` (PlanetState):
##   - HUD weather line (light phase · season · weather · forecast countdown)
##   - light phases on the forest WorldEnvironment/Moon (small, readable ranges
##     around the Phase 2B forest values; never on the Spore moon)
##   - rain streaks and spore-wind motes around the explorer (soft textures,
##     alpha blend, no depth write: no quads or white edges), hidden aboard the
##     ship, underground and on other planets
##   - first-time hints (forecast, spore wind, rain, crystal mist) + chimes
##   - Lumen (Follow) drifts toward a nearby ready pod and pings it
##   - Nomad Trader shelters under the dome tent while it rains (its E point
##     moves with it and stays reachable)
##   - crystal mist: a temporary discovery point while the event lasts
## All visuals are rebuilt from state every frame; nothing here is saved.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const TRADER_HOME := Vector3(0.0, 0.0, 2.0)        # ForestCamp local
const TRADER_SHELTER := Vector3(1.05, 0.0, 0.95)   # under the dome tent's front
const MARSH_CENTER := Vector3(51.5, 0.0, -22.5)

var host                     # ForestLanding
var rain: CPUParticles3D
var motes: CPUParticles3D
var mist_point: Interactable
var mist_beam: Node3D
var _last_phase := ""
var _last_kind := ""
var _ping_t := 0.0
var _trader_body: Node3D
var _trader_art: Node3D
var _trader_t := 0.0          # 0 = home, 1 = sheltered (eased)
var _base_env := {}
var lumen_hint_pod := ""
var trader_sheltered := false
## Weather hints wait for a free toast slot: they never replace save, harvest or
## bag feedback the player is reading. At most 3 wait; older ones are dropped.
var _hint_queue: Array[String] = []


func setup(p_host) -> void:
	host = p_host
	name = "PlanetCtl"
	_trader_body = host.get_node_or_null("Level/ForestCamp/Trader")
	_trader_art = host.get_node_or_null("Level/Decor/CampArt/Trader")
	rain = _make_emitter("Rain", 260, 0.9, _streak_texture(), Vector2(0.035, 0.42), Color(0.62, 0.86, 1.0, 0.42))
	rain.direction = Vector3(0.18, -1.0, 0.05)
	rain.spread = 4.0
	rain.gravity = Vector3(0.0, -9.0, 0.0)
	rain.initial_velocity_min = 9.0
	rain.initial_velocity_max = 11.5
	rain.emission_box_extents = Vector3(13.0, 0.4, 10.0)
	rain.emitting = false
	motes = _make_emitter("SporeMotes", 90, 4.2, _dot_texture(), Vector2(0.11, 0.11), Color(0.55, 1.0, 0.86, 0.75))
	motes.direction = Vector3(0.9, 0.12, -0.55)
	motes.spread = 22.0
	motes.gravity = Vector3(0.0, 0.03, 0.0)
	motes.initial_velocity_min = 0.9
	motes.initial_velocity_max = 1.7
	motes.emission_box_extents = Vector3(11.0, 1.2, 8.0)
	motes.emitting = false
	_build_mist_point()


func _make_emitter(n: String, amount: int, life: float, tex: Texture2D, size: Vector2, col: Color) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.name = n
	e.amount = amount
	e.lifetime = life
	e.local_coords = false
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(col.r, col.g, col.b, 0.0), col, col, Color(col.r, col.g, col.b, 0.0)])
	e.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if n == "Rain" else BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	q.material = m
	e.mesh = q
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e


static func _dot_texture() -> ImageTexture:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n - 1, n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c) / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


static func _streak_texture() -> ImageTexture:
	var w := 8
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var ax := 1.0 - absf((float(x) - (w - 1) * 0.5) / (w * 0.5))
			var ay := sin(PI * float(y) / float(h - 1))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(ax * ax * ay, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _build_mist_point() -> void:
	mist_point = Interactable.new()
	mist_point.name = "CrystalMistPoint"
	mist_point.kind = "crystal_mist"
	mist_point.target_id = "crystal_mist"
	mist_point.prompt = "Gather mist crystals"
	mist_point.range_m = 1.9
	mist_point.enabled = false
	mist_point.visible = false
	add_child(mist_point)
	mist_beam = Node3D.new()
	mist_beam.name = "Beam"
	mist_point.add_child(mist_beam)
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.32
	cm.height = 5.5
	cyl.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(0.62, 0.9, 1.0, 0.28)
	mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cyl.material_override = mm
	cyl.position = Vector3(0, 2.75, 0)
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist_beam.add_child(cyl)
	var crystal := Sprite3D.new()
	var ctex := "res://assets/sprites/starlit_night/spore_crystal.png"
	if ResourceLoader.exists(ctex):
		crystal.texture = load(ctex)
	crystal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	crystal.pixel_size = 0.008
	crystal.position = Vector3(0, 0.55, 0)
	crystal.modulate = Color(0.7, 0.92, 1.0)
	crystal.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	mist_beam.add_child(crystal)
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.88, 1.0)
	l.light_energy = 1.4
	l.omni_range = 4.5
	l.position = Vector3(0, 0.9, 0)
	mist_beam.add_child(l)


func planet() -> PlanetState:
	return host.state.planet


func _surface_visible() -> bool:
	var st = host.state
	return st.planet_id == Phase2BState.HOME and not (st.ug != null and st.ug.is_underground()) and not st.cave.in_cave and not st.in_dungeon()


func tick(delta: float) -> void:
	var p := planet()
	if p == null:
		return
	var surface := _surface_visible()
	var aboard: bool = host.state.location == "ship"
	var w := p.current_weather()
	var ph := p.phase()
	var k := p.kind()
	var inten := p.intensity()
	# Particles follow the explorer (camera target).
	var ppos: Vector3 = host.player.global_position
	rain.global_position = ppos + Vector3(0.0, 7.5, 0.0)
	motes.global_position = ppos + Vector3(0.0, 1.2, 0.0)
	var want_rain := surface and not aboard and w == PlanetState.KIND_RAIN and inten > 0.05
	if rain.emitting != want_rain:
		rain.emitting = want_rain
	var spore_signal := (k == PlanetState.KIND_SPORE and (ph == PlanetState.PHASE_FORECAST or ph == PlanetState.PHASE_ACTIVE or ph == PlanetState.PHASE_ENDING))
	var want_motes := surface and not aboard and spore_signal
	if motes.emitting != want_motes:
		motes.emitting = want_motes
	_apply_light(p, surface)
	_hud_line(p, surface)
	_phase_events(p, surface)
	_flush_hints()
	_lumen_hint(delta, surface)
	_trader_shelter(delta, p)
	_mist(p, surface)


func _apply_light(p: PlanetState, surface: bool) -> void:
	if host.state.planet_id != Phase2BState.HOME:
		return
	var base: Dictionary = host.phase2b._forest_env
	if base.is_empty():
		return
	var env: Environment = (host.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := host.get_node("Moon") as DirectionalLight3D
	var bg: Color = base.background
	var amb: Color = base.ambient
	var amb_e: float = base.ambient_energy
	var lc: Color = base.light
	var le: float = base.light_energy
	# Twilight only: small shifts so ramps, banks, trunks and telegraphs stay readable.
	match p.light_phase():
		PlanetState.LIGHT_DAWN:
			bg = bg.lerp(Color(0.13, 0.13, 0.2), 0.55)
			amb = amb.lerp(Color(0.62, 0.62, 0.78), 0.35)
			amb_e += 0.06
			lc = lc.lerp(Color(0.86, 0.78, 0.95), 0.3)
		PlanetState.LIGHT_DUSK:
			pass
		PlanetState.LIGHT_NIGHT:
			bg = bg.lerp(Color(0.025, 0.03, 0.08), 0.6)
			amb = amb.lerp(Color(0.38, 0.42, 0.72), 0.3)
			amb_e -= 0.05
			le -= 0.08
	var w := p.current_weather()
	var inten := p.intensity()
	if w == PlanetState.KIND_RAIN:
		bg = bg.lerp(Color(0.06, 0.08, 0.12), 0.4 * inten)
		le -= 0.08 * inten
	elif w == PlanetState.KIND_SPORE:
		amb = amb.lerp(Color(0.5, 0.75, 0.7), 0.18 * inten)
	elif w == PlanetState.KIND_MIST:
		amb = amb.lerp(Color(0.6, 0.75, 0.95), 0.2 * inten)
		amb_e += 0.04 * inten
	env.background_color = bg
	env.ambient_light_color = amb
	env.ambient_light_energy = maxf(0.42, amb_e)
	sun.light_color = lc
	sun.light_energy = maxf(0.42, le)


static func _fmt_s(ms: int) -> String:
	var s := int(ceil(float(ms) / 1000.0))
	return "%ds" % s if s < 90 else "%dm" % int(ceil(float(s) / 60.0))


func weather_text(p: PlanetState) -> String:
	var light: String = {"misty_dawn": "Misty dawn", "blue_dusk": "Blue dusk", "deep_night": "Deep night"}.get(p.light_phase(), "Dusk")
	var season := "Spore season" if p.season() == "spore" else "Wet season"
	var head := "%s · %s d%d" % [light, season, p.season_day()]
	var k := p.kind()
	var names := {"spore_wind": "Spore wind", "rain": "Alien rain", "crystal_mist": "Crystal mist", "calm": "Calm"}
	var nm := String(names.get(k, k))
	var left := _fmt_s(p.phase_left_ms())
	match p.phase():
		PlanetState.PHASE_FORECAST:
			var sign := String({"spore_wind": "reeds lean east", "rain": "clouds thicken", "crystal_mist": "crystals hum"}.get(k, ""))
			return "%s\nForecast: %s in %s (%s)" % [head, nm, left, sign]
		PlanetState.PHASE_ACTIVE:
			var fx := String({"spore_wind": "moths carry pollen to marsh pods", "rain": "open-air Grow Beds drink", "crystal_mist": "a crystal glows in the mist"}.get(k, ""))
			return "%s\n%s · %s left · %s" % [head, nm, left, fx]
		PlanetState.PHASE_ENDING:
			return "%s\n%s easing · %s" % [head, nm, left]
	return "%s\nCalm" % head


func _hud_line(p: PlanetState, surface: bool) -> void:
	if host.state.planet_id != Phase2BState.HOME:
		host.hud.set_weather("Local weather unavailable")
		return
	var t := weather_text(p)
	if not surface:
		t = "Surface: " + t.replace("\n", " · ")
	var col := Color(0.62, 0.92, 1.0)
	match p.current_weather():
		PlanetState.KIND_SPORE:
			col = Color(0.55, 1.0, 0.86)
		PlanetState.KIND_RAIN:
			col = Color(0.62, 0.8, 1.0)
		PlanetState.KIND_MIST:
			col = Color(0.78, 0.9, 1.0)
	if p.phase() == PlanetState.PHASE_FORECAST:
		col = Color(1.0, 0.88, 0.55)
	host.hud.set_weather(t, col)


func _queue_hint(text: String) -> void:
	_hint_queue.append(text)
	while _hint_queue.size() > 3:
		_hint_queue.pop_front()


func _flush_hints() -> void:
	if _hint_queue.is_empty() or host.hud == null or host.hud.toast_text() != "":
		return
	host.hud.show_toast(_hint_queue.pop_front(), 4.0)


func pending_hints() -> Array[String]:
	return _hint_queue.duplicate()


func _phase_events(p: PlanetState, surface: bool) -> void:
	var key := "%d|%s" % [p.seg_idx, p.phase()]
	if key == _last_phase:
		return
	var first := _last_phase == ""
	_last_phase = key
	if first or host.state.planet_id != Phase2BState.HOME:
		return
	var k := p.kind()
	var ph := p.phase()
	if ph == PlanetState.PHASE_FORECAST:
		SfxSynthScript.play_tone(self, &"lumen_chime")
		if k == PlanetState.KIND_SPORE and p.hint_once("forecast"):
			_queue_hint("The reeds lean east · a spore wind is coming to the marsh (north-east)")
		elif k == PlanetState.KIND_RAIN and p.hint_once("rain"):
			_queue_hint("Clouds thicken · alien rain soon (open-air Grow Beds get watered)")
		elif k == PlanetState.KIND_MIST and p.hint_once("mist"):
			_queue_hint("Crystals hum · a rare crystal mist is rising (follow the light beam)")
	elif ph == PlanetState.PHASE_ACTIVE:
		SfxSynthScript.play_tone(self, &"pod_open")
		if k == PlanetState.KIND_SPORE and p.hint_once("spore"):
			_queue_hint("Spore wind! Moths carry pollen to the marsh lilies · open pods glow mint")


## Ready pods near the explorer: Lumen (Follow) points and pings the nearest one.
func _lumen_hint(delta: float, surface: bool) -> void:
	var pet = host.pet
	lumen_hint_pod = ""
	host.hud.pet_hint = ""
	if pet == null or host.state.pet_status != "following" or not surface:
		if pet != null:
			pet.hint_target = Vector3.INF
		return
	var wet = host.rover_ctl.resident.get("BiolumWetlands") if host.rover_ctl else null
	if wet == null or not is_instance_valid(wet):
		pet.hint_target = Vector3.INF
		return
	var ppos: Vector3 = host.player.global_position
	var r := float(host._db.tune("planet.lumen_pod_radius_m", 10.0))
	var best := ""
	var bd := r
	var bpos := Vector3.INF
	for pid: String in wet.pods:
		if host.state.eco.pod_status(pid) != EcosystemState.STATUS_READY:
			continue
		var pp: Vector3 = (wet.pods[pid] as Node3D).global_position
		var d := Vector2(pp.x - ppos.x, pp.z - ppos.z).length()
		if d < bd:
			bd = d
			best = pid
			bpos = pp
	if best == "":
		pet.hint_target = Vector3.INF
		return
	lumen_hint_pod = best
	pet.hint_target = bpos
	host.hud.pet_hint = "Lumen: senses ready pollen %.0fm away (it glows mint)" % bd
	_ping_t -= delta
	if _ping_t <= 0.0:
		_ping_t = 1.6
		ActionJuiceScript.spawn_burst(self, bpos + Vector3(0, 0.7, 0), Color(0.55, 1.0, 0.86, 0.8), 5, 1.2, 0.08, 0.4)


func _trader_shelter(delta: float, p: PlanetState) -> void:
	if _trader_body == null:
		return
	var want: bool = p.is_raining() and host.state.planet_id == Phase2BState.HOME
	trader_sheltered = want
	var target := 1.0 if want else 0.0
	if is_equal_approx(_trader_t, target):
		return
	_trader_t = move_toward(_trader_t, target, delta * 0.5)
	var lp := TRADER_HOME.lerp(TRADER_SHELTER, smoothstep(0.0, 1.0, _trader_t))
	_trader_body.position = lp
	if _trader_art != null:
		_trader_art.position = lp


func _mist(p: PlanetState, surface: bool) -> void:
	var on := surface and p.mist_active()
	var site := p.mist_site()
	if on and site != Vector3.INF:
		mist_point.global_position = site
	mist_point.visible = on
	mist_point.enabled = on


func mist_prompt() -> String:
	var rw := planet().mist_rewards()
	var parts := PackedStringArray()
	for iid in rw:
		parts.append("%d %s" % [int(rw[iid]), String(host._db.item(String(iid)).get("name", iid))])
	return "[E] Gather mist crystals (%s)" % ", ".join(parts)


func interact_mist() -> void:
	var r := planet().claim_mist(host.state.bag)
	if not r.ok:
		host.hud.show_toast(String(r.reason), 2.4)
		return
	SfxSynthScript.play_tone(self, &"pod_open")
	ActionJuiceScript.spawn_burst(self, mist_point.global_position + Vector3(0, 0.6, 0), Color(0.62, 0.9, 1.0, 0.9), 14, 2.4, 0.12, 0.5)
	host.hud.show_toast("Crystal mist gathered: %s" % mist_prompt().trim_prefix("[E] Gather mist crystals "), 3.0)
	_mist(planet(), _surface_visible())
	host._autosave("crystal_mist")


func debug() -> Dictionary:
	var d := planet().debug_dict()
	d["hud"] = host.hud.weather_text()
	d["rain_emitting"] = rain.emitting
	d["motes_emitting"] = motes.emitting
	d["lumen_hint_pod"] = lumen_hint_pod
	d["trader_sheltered"] = trader_sheltered
	d["trader_pos"] = [snappedf(_trader_body.global_position.x, 0.01), snappedf(_trader_body.global_position.z, 0.01)] if _trader_body else []
	d["mist_point"] = mist_point.visible
	return d
