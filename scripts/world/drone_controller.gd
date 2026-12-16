class_name DroneController
extends Node3D
## Phase 4B survey drone in the forest scene. Rules: DroneState (state.drone).
## One drone body (Level/ForestRoute/Drone, made here, hidden with the forest
## on other planets). Set up at the DRONE CRADLE by the rover bay; afterwards
## the explorer carries it (stowed, not shown) and launches it with G while on
## foot on safe ground. While it flies the explorer stands at the launch point
## (visible, vulnerable, no input), the camera follows the drone and chunks
## stream around both. WASD flies, E scans (when a site is in range), G
## recalls. It comes back by itself when energy runs low or at the range
## limit, and at once when the explorer is hurt, goes down, loads a save or
## leaves the forest.
##
## Save while flying (one rule): flight is not saved. The explorer is saved
## standing at the launch point and the drone stowed; scans made before the
## save (found sites, the pin) are kept.
## Called from ForestLanding: setup, apply_world, tick, handle_input,
## handle_interact_key, prompt_for, interact, status_line, objective_hint,
## stream points, note_unload, note_craft, style_site, debug.

const SfxSynth := preload("res://scripts/audio/sfx_synth.gd")
const IDLE := "stowed"
const FLYING := "flying"
const RETURNING := "returning"

var host   # ForestLanding
var root_node: Node3D
var cradle: Node3D
var cradle_use: Interactable
var body: Node3D
var pin_marker: Node3D
var pin_label: Label3D
var hud_line: Label
var mode := IDLE
var launch_point := Vector3.ZERO
var energy := 0.0
var velocity := Vector3.ZERO
var return_reason := ""
var flights := 0
var auto_returns := 0
var max_range_seen := 0.0
var _last_hp := 0
var _rendered := ""
var _rotor_sprite: Sprite3D
var _rotor_frames: Array[Texture2D] = []
var _rotor_phase := 0.0


func setup(p_host) -> void:
	host = p_host
	root_node = host.get_node("Level/ForestRoute")
	cradle = root_node.get_node("Quarry/DroneCradle")
	cradle_use = cradle.get_node("Use")
	# Face the cradle to use it (it stands near the rover bay; the rover is
	# also an E target there).
	cradle_use.needs_facing = true
	_build_body()
	_build_pin()
	hud_line = Label.new()
	hud_line.name = "DroneLine"
	hud_line.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_line.offset_left = -330
	hud_line.offset_right = 330
	hud_line.offset_top = 100
	hud_line.offset_bottom = 124
	hud_line.add_theme_font_size_override("font_size", 15)
	hud_line.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	hud_line.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_line.add_theme_constant_override("outline_size", 6)
	(host.hud.get_node("Root") as Control).add_child(hud_line)


func drone() -> DroneState:
	return host.state.drone


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func cfg(key: String, fallback: Variant) -> Variant:
	return host._db.tune("drone." + key, fallback)


func flying() -> bool:
	return mode != IDLE


# --- Body / pin visuals (separate from rules and save) ----------------------------

func _build_body() -> void:
	body = Node3D.new()
	body.name = "Drone"
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	root_node.add_child(body)
	var vis := Node3D.new()
	vis.name = "Visual"
	body.add_child(vis)
	if ResourceLoader.exists("res://assets/sprites/starlit_night/drone_hd.png"):
		var fp := ForestProp.new()
		fp.name = "DroneSprite"
		fp.custom_texture = load("res://assets/sprites/starlit_night/drone_hd.png")
		fp.glow_texture = load("res://assets/sprites/starlit_night/drone_hd_glow.png")
		var art := SpriteManifest.study_texture("wild_drone_hd")
		if art:
			fp.custom_texture = art
			fp.glow_texture = null
		fp.custom_pivot_px = Vector2(96.0, 128.0)
		fp.smooth_alpha = true
		fp.pixel_size = 0.0064
		fp.shaded = false
		fp.cast_shadow = false
		vis.add_child(fp)
		if art:
			_rotor_sprite = fp.sprite
			_rotor_frames.append(art)
			for i in range(1, 4):
				var frame := SpriteManifest.study_texture("survey_rotor_%d" % i)
				if not frame:
					_rotor_frames.clear()
					break
				_rotor_frames.append(frame)
	else:
		var hull := _std(Color(0.85, 0.9, 0.95))
		var dark := _std(Color(0.1, 0.12, 0.15))
		_mesh(vis, "Hull", _box_mesh(Vector3(0.7, 0.18, 0.7)), Vector3.ZERO, hull)
		_mesh(vis, "Eye", _sphere(0.12), Vector3(0, -0.08, 0.3), _std(Color(0.3, 0.9, 1.0), Color(0.3, 0.9, 1.0), 2.5))
		for x in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				_mesh(vis, "Arm", _box_mesh(Vector3(0.08, 0.05, 0.08)), Vector3(x * 0.6, 0.02, z * 0.6), dark)
				var rotor := CylinderMesh.new()
				rotor.top_radius = 0.22
				rotor.bottom_radius = 0.22
				rotor.height = 0.03
				_mesh(vis, "Rotor", rotor, Vector3(x, 0.1, z), _std(Color(0.2, 0.25, 0.3, 0.7), Color.BLACK, 0.0, true))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(0.4, 0.9, 1.0)
	light.light_energy = 1.2
	light.omni_range = 5.0
	vis.add_child(light)
	# Ground marker under the drone so its position reads from above.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.45
	ring.outer_radius = 0.6
	var shadow := _mesh(body, "GroundRing", ring, Vector3.ZERO, _std(Color(0.3, 0.9, 1.0, 0.6), Color(0.3, 0.9, 1.0), 1.0, true))
	shadow.top_level = true
	body.visible = false


func _build_pin() -> void:
	pin_marker = Node3D.new()
	pin_marker.name = "DronePin"
	root_node.add_child(pin_marker)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.08
	beam.bottom_radius = 0.08
	beam.height = 6.0
	_mesh(pin_marker, "Beam", beam, Vector3(0, 3.0, 0), _std(Color(1.0, 0.75, 0.3, 0.55), Color(1.0, 0.7, 0.25), 2.0, true))
	var head := _sphere(0.22)
	_mesh(pin_marker, "Head", head, Vector3(0, 6.1, 0), _std(Color(1.0, 0.75, 0.3), Color(1.0, 0.7, 0.25), 3.0))
	pin_label = Label3D.new()
	pin_label.name = "Label"
	pin_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pin_label.font_size = 40
	pin_label.outline_size = 12
	pin_label.pixel_size = 0.0055
	pin_label.no_depth_test = true
	pin_label.render_priority = 5
	pin_label.position = Vector3(0, 6.7, 0)
	pin_label.modulate = Color(1.0, 0.8, 0.45)
	pin_marker.add_child(pin_label)
	pin_marker.visible = false


func _std(c: Color, emission := Color.BLACK, energy_ := 0.0, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if energy_ > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy_
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _mesh(parent: Node3D, n: String, mesh: PrimitiveMesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


# --- World sync ---------------------------------------------------------------------

## Boot, load, new game, death: any flight ends with the drone stowed.
func apply_world() -> void:
	if flying():
		_dock(false)
	_refresh()


func _refresh() -> void:
	var dr := drone()
	_rendered = "%s|%s|%s|%s|%s" % [host.state.rover.unlocked, dr.unlocked, dr.pin,
		site_mined_out(dr.pin) if dr.pin != "" else false, on_forest()]
	var shown: bool = host.state.rover.unlocked
	(cradle.get_node("Visual") as Node3D).visible = shown
	(cradle.get_node("Sign") as Label3D).visible = shown
	cradle_use.enabled = shown
	var sign := cradle.get_node("Sign") as Label3D
	sign.text = "DRONE CRADLE · ready ([G] to launch)" if dr.unlocked else "DRONE CRADLE · OFFLINE"
	sign.modulate = Color(0.55, 0.95, 1.0) if dr.unlocked else Color(1.0, 0.7, 0.5)
	var pinned := dr.pin != ""
	pin_marker.visible = pinned and on_forest()
	if pinned:
		pin_marker.global_position = dr.site_position(dr.pin)
		pin_label.text = "PIN · %s%s" % [dr.site_name(dr.pin), " (mined out)" if site_mined_out(dr.pin) else ""]
	for n in host.get_tree().get_nodes_in_group("ore_nodes"):
		if (n as Node).has_meta("scan_site"):
			style_site(n as OreNode)


## Buried until scanned; normal ore after; dim with a sign when mined out.
func style_site(ore: OreNode) -> void:
	var id := String(ore.get_meta("scan_site"))
	var found := drone().found.has(id)
	var charges := int(host.state.ore_charges.get(ore.target_id, 0))
	ore.enabled = found and charges > 0
	if not found:
		ore.prompt = "Buried rubble"
	if ore.prop:
		ore.prop.visible = found
	if ore.glow:
		ore.glow.visible = found and charges > 0
	var rubble := ore.get_node_or_null("Rubble") as Node3D
	if rubble:
		rubble.visible = not found or charges <= 0
	var sign := ore.get_node_or_null("Sign") as Label3D
	if sign:
		sign.text = "??" if not found else ("CYAN VEIN · MINED OUT" if charges <= 0 else "CYAN VEIN · %d left" % charges)
		sign.modulate = Color(0.6, 0.7, 0.8) if not found else (Color(0.7, 0.7, 0.75) if charges <= 0 else Color(0.5, 1.0, 0.95))


func site_mined_out(id: String) -> bool:
	return int(host.state.ore_charges.get(drone().site_ore(id), 0)) <= 0


func site_mined(id: String) -> bool:
	var ore_id := drone().site_ore(id)
	return int(host.state.ore_charges.get(ore_id, 0)) < int(host._db.ore_node(ore_id).get("charges", 0))


# --- Launch / fly / return --------------------------------------------------------------

## "" when a launch is possible now, else the reason.
func launch_block() -> String:
	var p: PlayerController = host.player
	if not drone().unlocked:
		return "no drone"
	if not on_forest():
		return "The drone works on the forest planet only"
	if host.state.location == "ship":
		return "Launch the drone outside the ship"
	if host.state.in_dungeon():
		return "The drone cannot fly inside ancient sites"
	if p.in_vehicle:
		return "Get out of the rover to launch the drone"
	if host.dying or p.is_down or host.mining != null or p.movement_locked or p.traverse != "walk" or not p.is_on_floor():
		return "Stand still on open ground to launch the drone"
	if not host._supported_checkpoint(p.global_position):
		return "Launch the drone from solid open ground"
	return ""


func launch() -> bool:
	var why := launch_block()
	if why != "":
		host.hud.show_toast(why, 2.5)
		return false
	mode = FLYING
	flights += 1
	launch_point = host.player.global_position
	energy = float(cfg("flight_s", 70.0))
	velocity = Vector3.ZERO
	return_reason = ""
	_last_hp = host.player.hp
	host.player.begin_remote()
	body.global_position = launch_point + Vector3(0.6, 1.2, 0.0)
	body.reset_physics_interpolation()
	body.visible = true
	host.camera_rig.target = body
	host.hud.show_toast("Drone up: WASD fly · E scan near a signal · G recall", 3.5)
	return true


## Down, load, travel: stow at once (the level skips ticks while dying).
func stow_now() -> void:
	if flying():
		_dock(false)


func recall(reason := "recalled") -> void:
	if mode != FLYING:
		return
	mode = RETURNING
	return_reason = reason
	if reason != "recalled":
		auto_returns += 1
	var msg := {"recalled": "Drone returning", "low energy": "Drone energy low: returning",
		"range": "Drone at the edge of its range: returning", "hurt": "You were hit: drone recalled"}
	host.hud.show_toast(String(msg.get(reason, "Drone returning")), 2.5)


## Put the drone away and give control back. `animate` false = at once.
func _dock(announce := true) -> void:
	mode = IDLE
	velocity = Vector3.ZERO
	body.visible = false
	host.player.end_remote()
	host.camera_rig.target = host.player
	if not announce:
		host.camera_rig.snap_to_target()
	elif drone().pin != "":
		host.hud.show_toast("Drone stowed. Pin: %s" % drone().site_name(drone().pin), 2.5)
	else:
		host.hud.show_toast("Drone stowed", 1.5)


func tick(delta: float) -> void:
	if flying():
		if not on_forest() or host.dying or host.player.is_down or host.player.in_vehicle:
			_dock(false)
		elif host.player.hp < _last_hp:
			# Hurt at the launch point: the drone snaps back at once.
			recall("hurt")
			_dock(false)
		else:
			_fly(delta)
		_last_hp = host.player.hp
	_update_hud()
	# Re-render when anything shown changes (rover repaired, drone set up,
	# scan, vein mined out, planet).
	var sig := "%s|%s|%s|%s|%s" % [host.state.rover.unlocked, drone().unlocked, drone().pin,
		site_mined_out(drone().pin) if drone().pin != "" else false, on_forest()]
	if sig != _rendered:
		_refresh()


func _fly(delta: float) -> void:
	if _rotor_sprite and not _rotor_frames.is_empty():
		_rotor_phase = fposmod(_rotor_phase + delta * 24.0, _rotor_frames.size())
		_rotor_sprite.texture = _rotor_frames[int(_rotor_phase)]
	var alt := launch_point.y + float(cfg("altitude", 3.5))
	var p := body.global_position
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		_dock(false)
		return
	energy = maxf(0.0, energy - delta)
	if mode == FLYING:
		var mv: Vector2 = host._move_input()
		var want := Vector3(mv.x, 0.0, mv.y) * float(cfg("speed", 7.0))
		velocity = velocity.move_toward(want, float(cfg("accel", 14.0)) * delta)
		p += velocity * delta
		p.y = move_toward(p.y, alt, 3.0 * delta)
		var flat := Vector2(p.x - launch_point.x, p.z - launch_point.z)
		var radius := float(cfg("radius_m", 45.0))
		if flat.length() > radius:
			flat = flat.normalized() * radius
			p.x = launch_point.x + flat.x
			p.z = launch_point.z + flat.y
			recall("range")
		elif energy <= float(cfg("low_energy_s", 10.0)):
			recall("low energy")
		max_range_seen = maxf(max_range_seen, flat.length())
	else:
		var home := launch_point + Vector3(0.6, 1.2, 0.0)
		var step := float(cfg("return_speed", 11.0)) * delta
		p = p.move_toward(home, step)
		if p.distance_to(home) < 0.3:
			body.global_position = home
			_dock()
			return
	body.global_position = p
	var ring := body.get_node("GroundRing") as Node3D
	ring.global_position = Vector3(p.x, launch_point.y + 0.05, p.z)
	var hit: Variant = _ground_below(p)
	if hit != null:
		ring.global_position.y = hit.y + 0.05


func _ground_below(p: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 12.0, ShotResolver.LAYER_WORLD)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if not r.is_empty() else null


func scan() -> void:
	var r := drone().scan(body.global_position)
	# Phase 4T: the scan also reveals discoveries (caches, traces, caves, minerals) within 16 m.
	if host.get("exploration_ctl") and host.exploration_ctl:
		var found: Array = host.exploration_ctl.reveal_near(body.global_position, 16.0)
		if not found.is_empty():
			host.hud.show_toast("Scan: %d discovery signal%s marked on the map" % [found.size(), "" if found.size() == 1 else "s"], 2.6)
	if r.site == "":
		return
	_refresh()
	if r.new:
		SfxSynth.play_tone(host, &"lumen_chime")
		host.hud.show_toast("Scan: %s found and pinned. Recall the drone (G), then take the rover there." % drone().site_name(r.site), 4.0)
		host._autosave("drone_scan")
	else:
		host.hud.show_toast("Scan: %s (already pinned)" % drone().site_name(r.site), 2.0)


# --- Input / interaction ------------------------------------------------------------

## G: launch on foot / recall while flying. Called every physics frame.
func handle_input(pressed: Callable) -> void:
	if not pressed.call(&"drone"):
		return
	if mode == FLYING:
		recall()
	elif mode == IDLE and drone().unlocked:
		launch()


## E while flying scans (only near a site). Returns true when E was used.
func handle_interact_key() -> bool:
	if mode == IDLE:
		return false
	if mode == FLYING and scan_available():
		scan()
	return true


func scan_available() -> bool:
	return mode == FLYING and drone().site_in_range(body.global_position) != ""


func prompt_for(it: Interactable) -> String:
	if it.kind != "drone_cradle":
		return ""
	if drone().unlocked:
		return "Drone cradle · drone set up: [G] launches it from open ground"
	var parts := PackedStringArray()
	for item_id: String in drone().unlock_cost():
		parts.append("%d %ss (have %d)" % [drone().unlock_cost()[item_id], String(host._db.item(item_id).get("name", item_id)).to_lower(),
			host.state.bag.count(item_id)])
	return "[E] Set up the survey drone: fit %s · cells: battery station (Lumen Work), or craft from 2 cyan (C)" % ", ".join(parts)


func interact(it: Interactable) -> bool:
	if it.kind != "drone_cradle":
		return false
	var err := drone().unlock(host.state.bag, host.state.rover.unlocked)
	if err != "":
		host.hud.show_toast(err, 2.5)
		return true
	_refresh()
	SfxSynth.play_tone(host, &"lumen_chime")
	host.hud.show_toast("Survey drone ready: G launches it from open ground. Scan the quarry hollow for ore.", 4.0)
	host._autosave("drone_unlock")
	return true


## The prompt line while flying (only the commands usable right now).
func drive_prompt() -> String:
	var dist := Vector2(body.global_position.x - launch_point.x, body.global_position.z - launch_point.z).length()
	var stats := "DRONE · energy %ds · range %d/%d m" % [int(ceil(energy)), int(round(dist)), int(cfg("radius_m", 45.0))]
	if mode == RETURNING:
		return stats + " · returning..."
	var keys := "WASD fly"
	if scan_available():
		keys += " · [E] Scan"
	keys += " · [G] Recall"
	return "%s · %s" % [stats, keys]


func _update_hud() -> void:
	var lines := PackedStringArray()
	var dr := drone()
	if mode == FLYING:
		var sig := dr.nearest_unfound(body.global_position)
		if sig < INF:
			lines.append("Scanner signal: %d m" % int(round(sig)))
	if dr.pin != "" and on_forest():
		lines.append(pin_text())
	if mode == IDLE and launch_block() == "":
		lines.append("[G] Launch drone")
	hud_line.text = "   ·   ".join(lines)
	hud_line.visible = not lines.is_empty()


## "PIN · name · 24 m NE" from the explorer (or the rover being driven).
func pin_text() -> String:
	var dr := drone()
	var q := dr.site_position(dr.pin)
	var p: Vector3 = host.player.global_position
	var d := WorldWrap.wrapped_delta_xz(Vector2(p.x, p.z), Vector2(q.x, q.z))   # shortest way across the world seam
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var ang := fposmod(atan2(d.x, -d.y), TAU)
	var label: String = dirs[int(round(ang / (TAU / 8.0))) % 8]
	var state := " (mined out)" if site_mined_out(dr.pin) else ""
	if d.length() < 3.0:
		return "PIN · %s%s · here" % [dr.site_name(dr.pin), state]
	return "PIN · %s%s · %d m %s" % [dr.site_name(dr.pin), state, int(round(d.length())), label]


# --- Loop progress ------------------------------------------------------------------

func note_unload(moved: Dictionary) -> void:
	var dr := drone()
	if dr.pin != "" and dr.note_hauled(moved, site_mined(dr.pin)):
		host.hud.show_toast("Scanned ore delivered: craft with it at the battery station (C)", 3.0)


func note_craft() -> void:
	if drone().note_crafted():
		host.hud.show_toast("Survey loop complete: scanned ore became a battery cell", 3.0)


func objective_hint() -> String:
	var dr := drone()
	if not host.state.rover.unlocked or dr.crafted:
		return ""
	if not dr.unlocked:
		return "Drone: Set up the survey drone at the cradle by the rover bay (2 battery cells)"
	if dr.pin == "":
		if flying():
			return "Drone: Fly east past the quarry and follow the scanner signal, then E to scan"
		return "Drone: Launch the drone (G) on open ground and scan for ore east of the quarry"
	if flying():
		return "Drone: Recall the drone (G)"
	if not dr.hauled:
		if site_mined(dr.pin):
			if host.state.rover.cargo.is_empty():
				return "Drone: Load the scanned ore into the rover (E at its rear) and drive it to the bay"
			return ""
		return "Drone: Drive the rover to the pin and mine %s" % dr.site_name(dr.pin)
	return "Drone: Craft a battery cell from the scanned ore at the battery station (C)"


# --- Streaming / debug ----------------------------------------------------------------

func stream_point() -> Variant:
	return body.global_position if flying() else null


func debug() -> Dictionary:
	var d := drone().to_dict()
	var p := body.global_position
	d["mode"] = mode
	d["body"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	d["launch"] = [snappedf(launch_point.x, 0.01), snappedf(launch_point.y, 0.01), snappedf(launch_point.z, 0.01)]
	d["energy"] = snappedf(energy, 0.1)
	d["return_reason"] = return_reason
	d["flights"] = flights
	d["auto_returns"] = auto_returns
	d["scan_available"] = scan_available()
	d["camera_on_drone"] = host.camera_rig.target == body
	d["remote"] = host.player.remote_control
	d["hud"] = hud_line.text if hud_line.visible else ""
	d["pin_visible"] = pin_marker.visible
	return d
