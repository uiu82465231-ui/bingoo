class_name SpaceArtControllerS13
extends Node
## Sprint 13 "2.5D Space Art & Theme Overhaul" (`ForestLanding.space_art`). Presentation only: no ids, saves, colliders,
## interaction points or rules change here.
##   - Atmosphere: the forest WorldEnvironment shows a screen-space cosmos sky (stars, indigo / teal nebula, ringed gas planet;
##     shaders/cosmos_sky_s13.gdshader, background only: ambient stays a colour, reflections off), a cool starlight on the
##     existing "Moon" light (soft specular) and a cool ambient fill. Applied BEFORE Phase2BController captures the forest
##     environment, so the 4N light phases and the spore-moon swap work from these values unchanged.
##   - Orbital horizon: the 45 deg orthographic camera never sees a horizon, so the far (top) edge of the view gets a thin band of
##     the same cosmos fading into a soft cool haze (screen-space distance fog, never Environment fog: S9 owns that), on its own
##     CanvasLayer under the HUD; mouse-transparent; shown only on an open planet surface.
##   - Home base: the S11 camp home is restyled as a white / orange pressurized habitat dome (portholes, airlock, solar panels,
##     cables; the S11 Upper node is the roof cutaway, its low wall band is the seam), the camp campfire art becomes a Habitat
##     Relay pylon, and a crashed starship with three empty core bays lies on the ridge north of the camp.
## No OmniLight3D / SpotLight3D is created; meshes are cached and shared (SpaceMeshS13); nothing here runs per frame except a
## visibility check that writes only on change.

const STARLIGHT_COLOR := Color(0.74, 0.80, 1.0)
const STARLIGHT_ENERGY := 0.6
const STARLIGHT_SPECULAR := 0.22
const AMBIENT_COLOR := Color(0.42, 0.47, 0.74)
const AMBIENT_ENERGY := 0.52
const SKY_BASE := Color(0.03, 0.03, 0.08)
## The crashed starship lies nose-down in the landing pond north of the camp: the pond's Layer-1 bank already keeps everyone
## out, so the visual-only wreck needs no collider and blocks no route, E point or Beacon clearance. Nose north (-z).
const WRECK_POS := Vector3(13.4, -0.05, -0.2)
const WRECK_YAW := PI * 0.5 + 0.08
const RELAY_PATH := "Level/Decor/CampArt/Campfire"
const RELAY_GLOW_PATH := "Level/Decor/CampArt/CampfireGlow"
const HORIZON_LAYER := -1
const HORIZON_COVER := 0.37                  # the band rect's share of the screen height (sky + fade + haze, see the shader)

var host                                     # ForestLanding
var sky_material: ShaderMaterial
var horizon_layer: CanvasLayer
var horizon: ColorRect
var horizon_shown := false
var horizon_writes := 0
var wreck: Node3D
var relay: Node3D
var core_bays: Dictionary = {}               # bay id -> Node3D marker (meta: bay_id, bay_name, filled)
var habitat_restyled := false
var _env: Environment
var cosmos_bake: SubViewport                 # the cosmos rendered once (UPDATE_ONCE; again only on a resize)
var cosmos_bakes := 0


## Before Phase2BController.setup: environment + starlight (it snapshots these as the forest base).
func setup_atmosphere(p_host) -> void:
	host = p_host
	name = "SpaceArtS13"
	var we := host.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment
		var sky := Sky.new()
		sky_material = ShaderMaterial.new()
		sky_material.shader = preload("res://shaders/cosmos_sky_s13.gdshader")
		_build_cosmos_bake()
		sky_material.set_shader_parameter("cosmos", cosmos_bake.get_texture())
		sky.sky_material = sky_material
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.sky = sky
		env.background_mode = Environment.BG_COLOR   # the sky turns on with the open surface (tick)
		_env = env
		env.background_color = SKY_BASE
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.ambient_light_color = AMBIENT_COLOR
		env.ambient_light_energy = AMBIENT_ENERGY
	var sun := host.get_node_or_null("Moon") as DirectionalLight3D
	if sun != null:
		sun.light_color = STARLIGHT_COLOR
		sun.light_energy = STARLIGHT_ENERGY
		sun.light_specular = STARLIGHT_SPECULAR


## After the home controller: base visuals and the orbital horizon band (before the occlusion controller's first scan).
func setup(p_host) -> void:
	host = p_host
	_restyle_habitat()
	_build_relay()
	_build_wreck()
	_build_horizon()


## Shows the horizon band and the cosmos sky only on an open surface (written on change only). Elsewhere (aboard, caves, L-1..L-5,
## dungeons, title) the background goes back to the flat base colour, so software WebGL never pays for a sky nobody sees.
func tick(_delta: float) -> void:
	var want := surface_open()
	if want != horizon_shown and horizon_layer != null:
		horizon_shown = want
		horizon_layer.visible = want
		horizon_writes += 1
		if _env != null and _env.sky != null:
			_env.background_mode = Environment.BG_SKY if want else Environment.BG_COLOR


## An open planet surface (home or moon): not aboard, not underground, not in a cave or dungeon, not on the title screen.
func surface_open() -> bool:
	if host == null or host.state == null:
		return false
	var st = host.state
	if st.location != "planet" or (st.ug != null and st.ug.is_underground()) or st.cave.in_cave or st.in_dungeon():
		return false
	var ts = host.get("title_screen")
	return ts == null or not ts.is_open


# --- orbital horizon --------------------------------------------------------------------------------------------------

func _build_horizon() -> void:
	horizon_layer = CanvasLayer.new()
	horizon_layer.name = "OrbitalHorizonS13"
	horizon_layer.layer = HORIZON_LAYER
	horizon_layer.visible = false
	host.add_child(horizon_layer)
	horizon = ColorRect.new()
	horizon.name = "Band"
	horizon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizon.focus_mode = Control.FOCUS_NONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/orbital_horizon_s13.gdshader")
	if cosmos_bake == null:
		_build_cosmos_bake()
	m.set_shader_parameter("cosmos", cosmos_bake.get_texture())
	horizon.material = m
	horizon_layer.add_child(horizon)
	horizon.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	horizon.anchor_bottom = HORIZON_COVER
	horizon.offset_bottom = 0.0
	var vp: Viewport = host.get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_view_resized)
	_on_view_resized()


func _on_view_resized() -> void:
	if horizon == null or host.get_viewport() == null:
		return
	var sz: Vector2 = host.get_viewport().get_visible_rect().size
	if sz.x > 0.0 and sz.y > 0.0:
		(horizon.material as ShaderMaterial).set_shader_parameter("view_size", sz)
		_rebake(sz)


## One SubViewport renders the cosmos once; the sky and the horizon band sample its texture.
func _build_cosmos_bake() -> void:
	cosmos_bake = SubViewport.new()
	cosmos_bake.name = "CosmosBakeS13"
	cosmos_bake.disable_3d = true
	cosmos_bake.transparent_bg = false
	cosmos_bake.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	cosmos_bake.size = Vector2i(1280, 720)
	var rect := ColorRect.new()
	rect.name = "Cosmos"
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cosmos_bake_s13.gdshader")
	rect.material = m
	rect.size = Vector2(1280, 720)
	cosmos_bake.add_child(rect)
	add_child(cosmos_bake)
	_rebake(Vector2(1280, 720))


## Bakes at the view's aspect, at most 720 px tall (a taller window samples it with nearest filtering: same pixel cells).
func _rebake(view: Vector2) -> void:
	if cosmos_bake == null or view.x <= 0.0 or view.y <= 0.0:
		return
	var k := minf(1.0, 720.0 / view.y)
	var bake := Vector2i(maxi(16, int(round(view.x * k))), maxi(16, int(round(view.y * k))))
	cosmos_bake.size = bake
	var rect := cosmos_bake.get_node("Cosmos") as ColorRect
	rect.size = Vector2(bake)
	var m := rect.material as ShaderMaterial
	m.set_shader_parameter("view_size", Vector2(bake))
	m.set_shader_parameter("pixel_cell", 3.0 * k)
	cosmos_bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	cosmos_bakes += 1


# --- home base --------------------------------------------------------------------------------------------------------

func _restyle_habitat() -> void:
	var hc = host.get("home_ctl")
	if hc == null or hc.root == null:
		return
	var root: Node3D = hc.root
	var upper: Node3D = hc.upper
	for ch in root.get_children():
		var nm := String(ch.name)
		if nm.begins_with("WallLow"):
			(ch as MeshInstance3D).material_override = SpaceMeshS13.material("habitat_trim")
		elif nm == "FloorRug":
			(ch as MeshInstance3D).material_override = SpaceMeshS13.material("habitat_deck")
	for ch in upper.get_children():
		var nm := String(ch.name)
		if nm.begins_with("WallUp"):
			var alt := int(nm.substr(6)) % 2 == 1
			(ch as MeshInstance3D).material_override = SpaceMeshS13.material("habitat_panel_alt" if alt else "habitat_panel")
		elif nm == "Roof":
			(ch as MeshInstance3D).material_override = SpaceMeshS13.material("habitat_dome")
		elif nm == "RoofLamp":
			(ch as MeshInstance3D).material_override = SpaceMeshS13.material("beacon_cyan")
		elif nm == "DoorLintel":
			(ch as MeshInstance3D).visible = false   # the airlock frame carries the header now
	var door: float = hc.door_angle
	var r_out: float = HomeControllerS11.R_OUT
	# airlock frame in the door gap (upper: it hides with the roof cutaway)
	var out_dir := Vector3(cos(door), 0.0, sin(door))
	_add_mesh(upper, "AirlockS13", "habitat_airlock", out_dir * (r_out - 0.06), Basis.looking_at(-out_dir, Vector3.UP))
	# four warm portholes round the upper wall, away from the door
	for k in 4:
		var a := door + PI * 0.5 + PI * 0.5 * float(k) - PI * 0.25
		var d := Vector3(cos(a), 0.0, sin(a))
		_add_mesh(upper, "PortholeS13_%d" % k, "habitat_porthole", d * (r_out + 0.015) + Vector3(0.0, 1.28, 0.0), Basis.looking_at(-d, Vector3.UP))
	# two solar panels on the roof (back side) and a ground array beside the dome
	for k in 2:
		var a := door + PI + (-0.5 if k == 0 else 0.5)
		var d := Vector3(cos(a), 0.0, sin(a))
		_add_mesh(upper, "SolarRoofS13_%d" % k, "habitat_solar", d * 1.15 + Vector3(0.0, HomeControllerS11.WALL_H + 0.5, 0.0), Basis.looking_at(d, Vector3.UP))
	_add_mesh(upper, "TrimRingS13", "habitat_stripe", Vector3.ZERO, Basis.IDENTITY)
	var back := Vector3(cos(door + PI), 0.0, sin(door + PI))
	var side := Vector3(-back.z, 0.0, back.x)
	_add_mesh(root, "SolarArrayS13", "habitat_solar", back * (r_out + 0.55) + side * 0.6, Basis.looking_at(back, Vector3.UP).scaled(Vector3(0.9, 0.9, 0.9)))
	# cables from the wall to the relay pylon (flat strips on the ground)
	var relay_n := host.get_node_or_null(RELAY_PATH) as Node3D
	if relay_n != null:
		var a := door + 0.95
		var start := Vector3(cos(a), 0.0, sin(a)) * (r_out + 0.05)
		var to: Vector3 = relay_n.global_position - (root.global_position + start)
		to.y = 0.0
		if to.length() > 0.3:
			var yaw := atan2(-to.z, to.x)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(to.length() / 3.2, 1.0, 1.0))
			_add_mesh(root, "CablesS13", "habitat_cables", start, b)
	upper.set_meta("s13_cutaway_seam_y", HomeControllerS11.LOW_H)
	root.set_meta("s13_habitat", true)
	habitat_restyled = true


func _add_mesh(parent: Node3D, nm: String, mesh_id: String, pos: Vector3, basis: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = SpaceMeshS13.mesh(mesh_id)   # set before entering the tree (the occlusion controller sees a built mesh)
	mi.transform = Transform3D(basis, pos)
	parent.add_child(mi)
	return mi


func _build_relay() -> void:
	var camp := host.get_node_or_null(RELAY_PATH) as Node3D
	if camp == null:
		return
	for c in camp.get_children():
		if c is Sprite3D:
			(c as Sprite3D).visible = false
	if camp is ForestProp and (camp as ForestProp).sprite != null:
		(camp as ForestProp).sprite.visible = false
	relay = _add_mesh(camp, "RelayModel3D", "habitat_relay", Vector3.ZERO, Basis.IDENTITY)
	camp.set_meta("s13_relay", true)
	var glow := host.get_node_or_null(RELAY_GLOW_PATH) as OmniLight3D
	if glow != null:   # the pre-existing camp light turns relay-cyan (no light is added)
		glow.light_color = Color(0.45, 0.95, 1.0)


func _build_wreck() -> void:
	var decor := host.get_node_or_null("Level/Decor") as Node3D
	if decor == null:
		return
	wreck = Node3D.new()
	wreck.name = "CrashedStarshipS13"
	wreck.position = WRECK_POS
	wreck.rotation.y = WRECK_YAW
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = SpaceMeshS13.mesh("crashed_starship")
	wreck.add_child(hull)
	for bay in SpaceMeshS13.CORE_BAYS:
		var mk := Node3D.new()
		mk.name = "CoreBay_" + String(bay.id)
		var bx: float = bay.x
		mk.position = Vector3(bx, lerpf(1.02, 0.28, (bx + 3.0) / 5.3) + 0.7, 0.0)
		mk.set_meta("bay_id", String(bay.id))
		mk.set_meta("bay_name", String(bay.name))
		mk.set_meta("filled", false)
		wreck.add_child(mk)
		core_bays[String(bay.id)] = mk
	decor.add_child(wreck)


func sync_repair() -> void:
	var habitat: HabitatStateS14 = host.state.habitat
	for bay in SpaceMeshS13.CORE_BAYS:
		var marker: Node3D = core_bays.get(bay.id)
		if not is_instance_valid(marker):
			continue
		var fitted: bool = habitat.enabled and bay.id in habitat.installed
		marker.set_meta("filled", fitted)
		var assembly := marker.get_node_or_null("Assembly") as Node3D
		if fitted and assembly == null:
			assembly = Node3D.new()
			assembly.name = "Assembly"
			marker.add_child(assembly)
			var tint: Color = bay.color
			ExpeditionS15.geometry(assembly, "hex", Vector3.ZERO, Vector3(0.82, 0.42, 0.82), tint.darkened(0.64))
			ExpeditionS15.geometry(assembly, "ring", Vector3.UP * 0.20, Vector3(0.74, 0.52, 0.74), tint, true)
			ExpeditionS15.geometry(assembly, "crystal", Vector3.UP * 0.28, Vector3(0.34, 0.45, 0.34), tint, true)
		elif not fitted and assembly != null:
			marker.remove_child(assembly)
			assembly.queue_free()


func debug() -> Dictionary:
	var fitted := []
	for id in core_bays:
		if core_bays[id].get_meta("filled", false):
			fitted.append(id)
	return {"fitted_bays": fitted, "sky": sky_material != null, "cosmos_bakes": cosmos_bakes, "horizon_shown": horizon_shown, "habitat": habitat_restyled, "relay": relay != null,
		"wreck": wreck != null, "core_bays": core_bays.keys()}
