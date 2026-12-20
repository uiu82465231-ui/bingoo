extends Node3D
## Phase 4E Bioluminescent Wetlands living ecology.
##   - 3 moths visit 4 lilies, flee when approached, nectar renews in REST (9.0 s)
##   - Successful moth feeding pollinates the paired dry-bank pollen pod (dormant -> ready)
##   - Two weather phases (calm / spore_breeze) driven by EcosystemState game time
##   - All harvest state & timers live in GameState1B.eco (persisted in SaveV3)
##   - Phase 4N: moths carry pollen only while the planet's spore wind blows
##     (eco.pollen_air); in calm they roost by the reeds, in rain they shelter
##     low under the lily pads. Pods read three ways: closed (dormant), open with
##     a mint glow (ready), shrunken navy bud with a faint cyan pulse (recovering).

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const REST := 9.0
const POD_IDS := ["wetland_pod_nw", "wetland_pod_se", "wetland_pod_sw", "wetland_pod_ne"]
const POD_POSITIONS := [
	Vector3(46.8, 0.0, -25.1),
	Vector3(56.5, 0.0, -21.4),
	Vector3(50.6, 0.0, -19.3),
	Vector3(56.5, 0.0, -25.2),
]

var lilies: Array[Node3D] = []
var reeds: Array[Node3D] = []
var nectar: Array[float] = []
var moths: Array[Node3D] = []
var moth_sprites: Array[Sprite3D] = []
var goals: Array[int] = []
var pods: Dictionary = {}        # pod_id -> Interactable
var pod_props: Dictionary = {}   # pod_id -> ForestProp
var pod_lights: Dictionary = {}  # pod_id -> OmniLight3D
var pod_rings: Dictionary = {}   # pod_id -> MeshInstance3D (ready ring, unshaded mint)
var moth_mode := "feeding"       # feeding | roosting | sheltering
var pod_local_ready := {}        # fallback when run standalone outside ForestLanding
var elapsed := 0.0
var weather_phase := "calm"
var _spore_t := 0.0
var _toast_shown := false

var _tex_pod_closed: Texture2D
var _tex_pod_open: Texture2D
var _tex_pod_open_glow: Texture2D


func _ready() -> void:
	_tex_pod_closed = _load_opt("res://assets/sprites/starlit_night/pollen_pod_closed.png")
	_tex_pod_open = _load_opt("res://assets/sprites/starlit_night/pollen_pod_open.png")
	_tex_pod_open_glow = _load_opt("res://assets/sprites/starlit_night/pollen_pod_open_glow.png")
	for child in get_children():
		if child.name.begins_with("WetLily"):
			lilies.append(child)
			nectar.append(0.0)
		elif child.name.begins_with("WetReed"):
			reeds.append(child)
	var moth_tex := _load_opt("res://assets/sprites/starlit_night/wetland_moth.png")
	var moth_glow_tex := _load_opt("res://assets/sprites/starlit_night/wetland_moth_glow.png")
	var use_hd := moth_tex != null
	if not use_hd:
		moth_tex = _moth_texture()
	for i in mini(3, lilies.size()):
		var moth_body := WildlifeBody.new()
		moth_body.configure("wetland_moth", "Wetland Moth", 2, 0.56, 0.95, 0.0, Color(0.55, 1.0, 0.86, 0.9))
		moth_body.name = "WetlandMoth%d" % i
		moth_body.stable_loot_id = "loot_wetland_moth_%d" % i
		var moth := Sprite3D.new()
		moth.name = "Sprite"
		moth.texture = moth_tex
		moth.pixel_size = 0.0085 if use_hd else 0.055
		moth.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		moth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		moth.shaded = false
		if use_hd and moth_glow_tex != null:
			var gl := Sprite3D.new()
			gl.name = "Glow"
			gl.texture = moth_glow_tex
			gl.pixel_size = moth.pixel_size
			gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			gl.shaded = false
			gl.render_priority = 2
			moth.add_child(gl)
		moth_body.add_child(moth)
		add_child(moth_body)
		moth_body.position = lilies[i].position + Vector3.UP * 0.6
		moths.append(moth_body)
		moth_sprites.append(moth)
		goals.append(i)
	_build_pollen_pods()
	sync_pods_from_state()


func _load_opt(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _eco() -> EcosystemState:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc != null and sc.get("state") != null and sc.state.get("eco") != null:
		return sc.state.eco
	return null


func _build_pollen_pods() -> void:
	for i in mini(POD_IDS.size(), POD_POSITIONS.size()):
		var pid: String = POD_IDS[i]
		pod_local_ready[pid] = false
		var it := Interactable.new()
		it.name = "PollenPod_%d" % i
		it.kind = "wetland_pollen"
		it.target_id = pid
		it.prompt = "Harvest wetland pollen"
		it.range_m = 1.85
		it.needs_facing = true
		it.position = POD_POSITIONS[i]
		add_child(it)
		var fp := ForestProp.new()
		fp.name = "Prop"
		fp.custom_texture = _tex_pod_closed
		fp.custom_pivot_px = Vector2(64.0, 112.0)
		fp.smooth_alpha = true
		fp.pixel_size = 0.0078
		fp.shaded = true
		it.add_child(fp)
		var light := OmniLight3D.new()
		light.name = "PodGlow"
		light.position = Vector3(0.0, 0.65, 0.0)
		light.light_color = Color(0.55, 1.0, 0.86)
		light.omni_range = 3.2
		light.light_energy = 0.0
		it.add_child(light)
		var ring := MeshInstance3D.new()
		ring.name = "ReadyRing"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.52
		tm.rings = 24
		tm.ring_segments = 6
		ring.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(0.55, 1.0, 0.86, 0.85)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.render_priority = -1
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, 0.04, 0.0)
		ring.scale = Vector3(1.0, 0.12, 1.0)
		ring.visible = false
		it.add_child(ring)
		pods[pid] = it
		pod_props[pid] = fp
		pod_lights[pid] = light
		pod_rings[pid] = ring


func sync_pods_from_state() -> void:
	var eco := _eco()
	for pid: String in pods:
		var st := eco.pod_status(pid) if eco != null else (EcosystemState.STATUS_READY if pod_local_ready.get(pid, false) else EcosystemState.STATUS_DORMANT)
		var ready := st == EcosystemState.STATUS_READY
		var recovering := st == EcosystemState.STATUS_RECOVERING
		var it: Interactable = pods[pid]
		it.enabled = ready
		it.set_meta("pod_status", st)
		var fp: ForestProp = pod_props[pid]
		var target_tex := _tex_pod_open if ready else _tex_pod_closed
		if target_tex != null and fp.custom_texture != target_tex:
			fp.custom_texture = target_tex
		var target_glow := _tex_pod_open_glow if ready else null
		if fp.glow_texture != target_glow:
			fp.glow_texture = target_glow
		# Recovering: a smaller navy-tinted bud. Dormant: the plain closed pod.
		var sc := 0.78 if recovering else 1.0
		if not is_equal_approx(fp.scale.x, sc):
			fp.scale = Vector3(sc, sc, sc)
		var tint := Color(0.48, 0.56, 0.86) if recovering else Color.WHITE
		if fp.tint != tint:
			fp.tint = tint
		var light: OmniLight3D = pod_lights[pid]
		if ready:
			light.light_color = Color(0.55, 1.0, 0.86)
			light.light_energy = 1.15 + 0.25 * sin(elapsed * 3.0)
		elif recovering:
			light.light_color = Color(0.35, 0.78, 1.0)
			light.light_energy = 0.22 + 0.12 * sin(elapsed * 1.6)
		else:
			light.light_energy = 0.0
		var ring: MeshInstance3D = pod_rings.get(pid)
		if ring != null:
			ring.visible = ready
			if ready:
				var k := 1.0 + 0.08 * sin(elapsed * 3.0)
				ring.scale = Vector3(k, 0.12, k)


func _on_moth_fed(lily_idx: int) -> void:
	if lily_idx < 0 or lily_idx >= POD_IDS.size():
		return
	var pid: String = POD_IDS[lily_idx]
	var eco := _eco()
	var newly_ready := false
	if eco != null:
		newly_ready = eco.pollinate(pid)
	elif not pod_local_ready.get(pid, false):
		pod_local_ready[pid] = true
		newly_ready = true
	if newly_ready:
		sync_pods_from_state()
		if is_inside_tree():
			var lily_pos := lilies[lily_idx].global_position + Vector3(0.0, 0.45, 0.0)
			var pod_pos: Vector3 = (pods[pid] as Node3D).global_position + Vector3(0.0, 0.55, 0.0)
			ActionJuiceScript.spawn_burst(self, lily_pos, Color(0.55, 1.0, 0.86, 0.85), 6, 1.5, 0.09, 0.40)
			ActionJuiceScript.spawn_burst(self, pod_pos, Color(1.0, 0.86, 0.38, 0.90), 8, 1.8, 0.11, 0.45)
			if eco != null and not eco.hint_seen and not _toast_shown:
				var sc := get_tree().current_scene
				if sc != null and sc.get("hud") != null:
					_toast_shown = true
					sc.hud.show_toast("A wetland moth pollinated a bankside pod — press E to harvest pollen", 3.5)


func _physics_process(delta: float) -> void:
	if ModalFreeze.frozen(self):   # 4Y Issue M: moths, reeds and nectar timers wait
		return
	elapsed += delta
	var eco := _eco()
	var breeze := eco.wind_strength() if eco != null else (0.5 + 0.5 * sin(elapsed * 0.22))
	weather_phase = eco.weather_phase() if eco != null else ("spore_breeze" if breeze > 0.6 else "calm")
	var sway_amp := lerpf(0.05, 0.22, clampf((breeze - 0.22) / 0.78, 0.0, 1.0))
	var sway_freq := lerpf(1.7, 3.4, breeze)
	for reed in reeds:
		reed.rotation.z = sway_amp * sin(elapsed * sway_freq + reed.position.x) + (0.09 if weather_phase == "spore_breeze" else 0.0)
	if weather_phase == "spore_breeze" and is_inside_tree():
		_spore_t += delta
		if _spore_t >= 0.42:
			_spore_t = 0.0
			var sx := 48.0 + fmod(elapsed * 3.7, 7.5)
			var sz := -26.0 + fmod(elapsed * 2.3, 5.5)
			ActionJuiceScript.spawn_burst(self, Vector3(sx, 0.55, sz), Color(0.45, 0.98, 0.86, 0.65), 3, 1.6, 0.07, 0.55)
	for i in nectar.size():
		nectar[i] = maxf(0.0, nectar[i] - delta)
	var explorer := get_tree().get_first_node_in_group("player") as Node3D
	var speed_mul := 1.15 if weather_phase == "spore_breeze" else 1.0
	var rest_s := REST
	moth_mode = "feeding"
	var sc_host := get_tree().current_scene if is_inside_tree() else null
	var planet: PlanetState = sc_host.state.planet if (eco != null and sc_host != null and sc_host.state.get("planet") != null) else null
	if eco != null and not eco.pollen_air:
		moth_mode = "sheltering" if (planet != null and planet.is_raining()) else "roosting"
	if planet != null:
		rest_s = planet.moth_rest_s()
	for i in moths.size():
		var moth := moths[i]
		if not is_instance_valid(moth) or not moth.visible:
			continue
		var goal := goals[i]
		var target := lilies[goal].position + Vector3.UP * (0.55 + 0.12 * sin(elapsed * 3.0 + i))
		if moth_mode != "feeding" and not (explorer and moth.global_position.distance_to(explorer.global_position) < 2.4):
			# No pollen in the air: roost by the reeds (calm) or shelter under the pads (rain).
			var home := lilies[i % lilies.size()].position
			if moth_mode == "sheltering":
				target = home + Vector3(0.25 * sin(elapsed * 0.7 + i), 0.22, 0.2 * cos(elapsed * 0.6 + i))
			else:
				var ang := elapsed * 0.45 + float(i) * 2.1
				target = home + Vector3(cos(ang) * 0.9, 0.95 + 0.08 * sin(elapsed * 1.3 + i), sin(ang) * 0.6)
			moth.position = moth.position.move_toward(target, delta * 0.9)
			if i < moth_sprites.size() and is_instance_valid(moth_sprites[i]):
				moth_sprites[i].scale.x = 0.80 + 0.20 * sin(elapsed * (6.0 if moth_mode == "roosting" else 3.0) + i)
			continue
		if explorer and moth.global_position.distance_to(explorer.global_position) < 2.4:
			var away := moth.global_position - explorer.global_position
			target = moth.position + Vector3(away.x, 0.6, away.z).normalized()
			target.x = clampf(target.x, 48.0, 56.0)
			target.z = clampf(target.z, -26.0, -20.0)
			target.y = minf(target.y, 1.8)
		elif nectar[goal] > 0.0 or moth.position.distance_to(target) < 0.25:
			if nectar[goal] == 0.0:
				nectar[goal] = rest_s
				_on_moth_fed(goal)
			for offset in range(1, lilies.size() + 1):
				var next := (goal + offset) % lilies.size()
				if nectar[next] == 0.0:
					goals[i] = next
					break
		moth.position = moth.position.move_toward(target, delta * 1.45 * speed_mul)
		if i < moth_sprites.size() and is_instance_valid(moth_sprites[i]):
			moth_sprites[i].scale.x = 0.65 + 0.35 * sin(elapsed * 16.0 + i)
	if eco != null:
		sync_pods_from_state()


func _moth_texture() -> ImageTexture:
	var rows := ["...........", ".tt.....tt.", ".tmt...tmt.", "..mmt.tmm..", "...mmamm...", "..tttattt..", ".....a....."]
	var colors := {"t": Color("#469caa"), "m": Color("#9cffe8"), "a": Color("#ffbd69")}
	var img := Image.create(11, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in rows.size():
		for x in 11:
			if colors.has(rows[y][x]):
				img.set_pixel(x, y, colors[rows[y][x]])
	return ImageTexture.create_from_image(img)
