extends "res://tests/integration/test_forest_landing.gd"
## Sprint 13 Integration Suite: 2.5D Space Art & Theme Overhaul (presentation only).
##   1. Display labels: space names for whole names and for phrases inside a line (word boundaries), ids untouched.
##   2. Zero-Earth meshes: the S5 tree / bush / stump / ring variants carry no leaf-green or bark-brown faces; the S13 meshes
##      are cached and shared; S13 materials use brightened albedo, never emission.
##   3. Atmosphere: the forest WorldEnvironment shows the cosmos sky (stars, nebula, ringed gas planet); ambient stays a colour,
##      reflections off, cool starlight with a soft specular; no Environment fog in clear weather (S9 owns it); the orbital
##      horizon band is mouse-transparent, shown on the open surface and hidden aboard the ship and in L-1.
##   4. Home base: the habitat dome restyle keeps the S11 walls / door / Inside area and adds airlock, portholes, solar, the
##      seam; the campfire art is a Habitat Relay (its footprint still blocks); the crashed starship lies in the walled pond with
##      three empty core bays, no collider, no E point near it, clear of Beacon A and the landing; no S13 light nodes.
##   5. Hydroponic planters: a built Farm Plot is a glass-domed planter, its crops are space crops by style, stages still grow.
##   6. HUD: the suit telemetry reads O2 / Suit Power / integrity from the live Hud1B bars; visor hazards follow them.

const S13_SAVE := "user://test_saves/s13_space_art.json"
const BEACON_A := Vector3(6.0, 0.0, 17.0)
const LANDING := Vector3(0.0, 0.0, 9.0)


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	_test_labels()
	_test_zero_earth_meshes()
	await _boot()
	scene.autosave = false
	scene.save_path = S13_SAVE
	scene.saver = SaveService.new(S13_SAVE)
	scene.saver.delete_save()
	scene.state.exp4q.skip_opening()
	if scene.title_screen != null and scene.title_screen.is_open:
		scene.title_screen.close()
	scene.state.set_location("planet")
	await t.physics_frames(3)
	await _test_atmosphere()
	await _test_home_base()
	await _test_planters()
	await _test_hud()
	await _test_horizon_contexts()
	scene.queue_free()
	await t.process_frame
	SaveService.new(S13_SAVE).delete_save()


func _stand(p: Vector3) -> void:
	scene.frontier_ctl.ensure_floor_for(p)
	await t.physics_frames(2)
	player.sim_move = Vector2.ZERO
	player.reset_to(p + Vector3(0, 0.1, 0))
	scene.camera_rig.snap_to_target()
	await t.physics_frames(6)


# --- 1. labels --------------------------------------------------------------------------------------------------------

func _test_labels() -> void:
	t.check(SpaceThemeLabels.display("Wood") == "Regolith Alloy" and SpaceThemeLabels.display("Berry") == "O2 Algae"
		and SpaceThemeLabels.display("Campfire") == "Habitat Relay" and SpaceThemeLabels.display("Forest") == "Crater Plains",
		"S13 labels: Wood / Berry / Campfire / Forest read as space names")
	t.check(SpaceThemeLabels.display("alien_wood") == "alien_wood" and SpaceThemeLabels.display("Vespara") == "Vespara",
		"S13 labels: ids and unknown names pass through unchanged")
	t.check(SpaceThemeLabels.display_text("Glow Forest (2,2) · Gate 42m") == "Xenogrove (2,2) · Gate 42m",
		"S13 labels: a phrase inside a line is replaced (longest phrase first)", SpaceThemeLabels.display_text("Glow Forest (2,2) · Gate 42m"))
	t.check(SpaceThemeLabels.display_text("Forestry Guild") == "Forestry Guild" and SpaceThemeLabels.display_text("Landing Clearing") == "Landing Pad",
		"S13 labels: word boundaries respected")
	t.check(BiomeMapS12.display_name("giant_root_forest") == "Glow Forest", "S13 labels: the biome data names are unchanged (display layer only)")


# --- 2. zero-Earth meshes ---------------------------------------------------------------------------------------------

## Counts faces that read as Earth foliage (leaf green) or wood (bark brown) in a mesh's vertex colours.
func _earth_faces(m: Mesh) -> Dictionary:
	var green := 0
	var brown := 0
	var total := 0
	for si in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(si)
		var cols = arr[Mesh.ARRAY_COLOR]
		if cols == null:
			continue
		for c: Color in (cols as PackedColorArray):
			total += 1
			if c.s > 0.3 and c.h > 0.2 and c.h < 0.42 and c.g > c.b:
				green += 1
			elif c.s > 0.3 and c.h > 0.03 and c.h < 0.12 and c.v < 0.6:
				brown += 1
	return {"green": green, "brown": brown, "total": total}


func _test_zero_earth_meshes() -> void:
	for v: String in WorldMeshBuilderS5.TREE_VARIANTS:
		var parts := WorldMeshBuilderS5.tree_parts(v)
		for part in ["trunk", "canopy"]:
			var e := _earth_faces(parts[part])
			t.check(e.total > 0 and e.green == 0 and e.brown == 0, "S13 flora %s %s: no leaf-green or bark-brown faces (%s)" % [v, part, str(e)])
	for id in ["bush", "stump", "mushroom_ring", "rock", "boulder", "rubble"]:
		var e2 := _earth_faces(WorldMeshBuilderS5.mesh(id))
		t.check(e2.green == 0 and e2.brown == 0, "S13 mesh %s: no Earth foliage / wood faces (%s)" % [id, str(e2)])
	for id in ["habitat_relay", "crashed_starship", "planter_frame", "habitat_airlock", "habitat_stripe", "crop:algae:2:0", "crop:bulb:2:1"]:
		var m := SpaceMeshS13.mesh(id)
		var verts := 0
		for si in m.get_surface_count():
			verts += (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		t.check(verts >= 12, "S13 mesh %s: built (%d vertices)" % [id, verts])
	var before := SpaceMeshS13.builds
	var again := SpaceMeshS13.mesh("crashed_starship")
	t.check(SpaceMeshS13.builds == before and again == SpaceMeshS13.mesh("crashed_starship") and SpaceMeshS13.planter_dome() == SpaceMeshS13.planter_dome(),
		"S13 meshes: cached and shared (no rebuild per instance)")
	var body := (SpaceMeshS13.mesh("habitat_relay") as ArrayMesh).surface_get_material(0)
	t.check(body == WorldMeshBuilderS5.body_material(), "S13 meshes: built on the shared S5 body material")
	var emissive := PackedStringArray()
	for id in ["habitat_panel", "habitat_panel_alt", "habitat_trim", "habitat_dome", "habitat_deck", "beacon_cyan", "glass", "nutrient_gel", "nutrient_gel_wet", "alloy"]:
		if SpaceMeshS13.material(id).emission_enabled:
			emissive.append(id)
	t.check(emissive.is_empty(), "S13 materials: brightened albedo, no emission (%s)" % str(emissive))
	var e3 := _earth_faces(MegafaunaMeshS7.layout("canopy_titan")[0].mesh)
	t.check(e3.total > 0, "S13 megafauna meshes still build")


# --- 3. atmosphere ----------------------------------------------------------------------------------------------------

func _env() -> Environment:
	return (scene.get_node("WorldEnvironment") as WorldEnvironment).environment


func _test_atmosphere() -> void:
	var sa: SpaceArtControllerS13 = scene.space_art
	t.check(sa != null and sa.get_parent() == scene, "S13 scene: the space art controller exists")
	var env := _env()
	t.check(env.sky != null and env.sky.sky_material is ShaderMaterial, "S13 sky: the forest environment carries the cosmos sky")
	var sh: Shader = (env.sky.sky_material as ShaderMaterial).shader
	t.check(sh != null and sh.resource_path == "res://shaders/cosmos_sky_s13.gdshader", "S13 sky: the cosmos sky shader is active")
	var inc := FileAccess.get_file_as_string("res://shaders/cosmos_s13.gdshaderinc")
	t.check(inc.contains("ringed gas planet") and inc.contains("nebula band") and inc.contains("stars") and not inc.contains("TIME"),
		"S13 sky: stars, nebula band and the ringed gas planet are drawn, statically (no TIME)")
	var bake: SubViewport = sa.cosmos_bake
	t.check(bake != null and bake.disable_3d and (bake.get_node("Cosmos") as ColorRect).material.shader.code.contains("cosmos_s13.gdshaderinc"),
		"S13 sky: the cosmos is rendered by one 2D-only bake viewport")
	t.check((env.sky.sky_material as ShaderMaterial).get_shader_parameter("cosmos") == bake.get_texture() and not sh.code.contains("#include"),
		"S13 sky: the sky pass only samples the baked cosmos (one texture fetch)")
	var n := sa.cosmos_bakes
	await t.physics_frames(10)
	t.check(sa.cosmos_bakes == n and bake.size.y <= 720, "S13 sky: no re-bake while the window keeps its size (bake <= 720 px tall)")
	t.check(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED,
		"S13 sky: background only (ambient is a colour, reflections off: no radiance cost)")
	t.check(env.ambient_light_color.b > env.ambient_light_color.r, "S13 light: cool ambient fill", str(env.ambient_light_color))
	var sun := scene.get_node("Moon") as DirectionalLight3D
	t.check(sun.light_color.b >= sun.light_color.r and sun.light_specular <= 0.3, "S13 light: cool starlight with a soft specular (no blown highlights)")
	t.check(not env.fog_enabled, "S13 fog: no Environment fog in clear weather (S9 spore mist keeps ownership)")
	t.check(not (scene.phase2b._forest_env as Dictionary).is_empty() and (scene.phase2b._forest_env.ambient as Color).is_equal_approx(SpaceArtControllerS13.AMBIENT_COLOR),
		"S13 light: Phase2B / 4N light phases start from the S13 values")
	await _stand(Vector3(-2.0, 0.0, 6.0))
	await t.physics_frames(3)
	t.check(sa.horizon_layer != null and sa.horizon_layer.visible and sa.horizon_shown, "S13 horizon: the orbital horizon band shows on the open surface")
	t.check(env.background_mode == Environment.BG_SKY, "S13 sky: on the open surface the background is the cosmos (not a flat colour)")
	t.check(sa.horizon.mouse_filter == Control.MOUSE_FILTER_IGNORE and sa.horizon_layer.layer < 0,
		"S13 horizon: mouse-transparent and under the HUD layers")
	t.check(sa.horizon.anchor_top == 0.0 and sa.horizon.anchor_bottom <= 0.4, "S13 horizon: the band rect covers only the top of the view (cheap on software WebGL)")
	var hsh := (sa.horizon.material as ShaderMaterial).shader
	t.check(hsh.resource_path == "res://shaders/orbital_horizon_s13.gdshader" and (sa.horizon.material as ShaderMaterial).get_shader_parameter("cosmos") == sa.cosmos_bake.get_texture(),
		"S13 horizon: the band samples the same baked cosmos")
	var writes := sa.horizon_writes
	await t.physics_frames(10)
	t.check(sa.horizon_writes == writes, "S13 horizon: idle frames write nothing")


# --- 4. home base -----------------------------------------------------------------------------------------------------

func _lights_under(n: Node) -> int:
	return n.find_children("*", "OmniLight3D", true, false).size() + n.find_children("*", "SpotLight3D", true, false).size()


func _hit_layer1(p: Vector3, r := 0.3) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = r
	q.shape = sp
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = 1
	return scene.get_world_3d().direct_space_state.intersect_shape(q, 8)


func _test_home_base() -> void:
	var sa: SpaceArtControllerS13 = scene.space_art
	var hc: HomeControllerS11 = scene.home_ctl
	t.check(sa.habitat_restyled and hc.root.has_meta("s13_habitat"), "S13 habitat: the S11 camp home is restyled as a habitat dome")
	for nm in ["AirlockS13", "PortholeS13_0", "PortholeS13_3", "SolarRoofS13_0", "TrimRingS13"]:
		t.check(hc.upper.get_node_or_null(nm) is MeshInstance3D, "S13 habitat: %s on the cutaway part (hides with the roof)" % nm)
	t.check(hc.root.get_node_or_null("SolarArrayS13") != null and hc.root.get_node_or_null("CablesS13") != null, "S13 habitat: ground solar array and cables")
	t.check(float(hc.upper.get_meta("s13_cutaway_seam_y", -1.0)) == HomeControllerS11.LOW_H, "S13 habitat: the roof cutaway seam is marked for S14")
	t.check((hc.root.get_node("Walls") as StaticBody3D).get_child_count() > 8 and hc.inside_area != null and hc.points.size() == 3,
		"S13 habitat: S11 walls, door gap, Inside area and the three E points are untouched")
	t.check(_lights_under(hc.root) == 0, "S13 habitat: no light nodes")
	# Habitat Relay in place of the campfire art
	var camp := scene.get_node("Level/Decor/CampArt/Campfire") as ForestProp
	t.check(camp.has_meta("s13_relay") and camp.get_node_or_null("RelayModel3D") is MeshInstance3D and (camp.sprite == null or not camp.sprite.visible),
		"S13 relay: the campfire art is a Habitat Relay pylon (no Earth campfire sprite)")
	var fire_hit := false
	for h in _hit_layer1(camp.global_position + Vector3(0, 0.5, 0), 0.2):
		fire_hit = true
	t.check(fire_hit, "S13 relay: the old campfire footprint still blocks (collision unchanged)")
	t.check(_lights_under(camp) == 0, "S13 relay: no new light node on the relay")
	# crashed starship
	var w := sa.wreck
	t.check(w != null and w.get_parent() == scene.get_node("Level/Decor"), "S13 starship: the crashed starship lies in Level/Decor (hides on moon travel)")
	t.check(w.find_children("*", "CollisionObject3D", true, false).is_empty() and _lights_under(w) == 0, "S13 starship: visual only (no collider, no light)")
	var ids := PackedStringArray()
	var names := PackedStringArray()
	for bay in w.get_children():
		if String(bay.name).begins_with("CoreBay_"):
			ids.append(String(bay.get_meta("bay_id")))
			names.append(String(bay.get_meta("bay_name")))
			t.check(not bool(bay.get_meta("filled")), "S13 starship: core bay %s starts empty" % bay.name)
	t.check(ids.size() == 3 and "Thruster Core" in names and "Life-Support Regulator" in names and "Quantum Nav-Core" in names,
		"S13 starship: three empty core bays (Thruster Core, Life-Support Regulator, Quantum Nav-Core)", str(names))
	var wp := w.global_position
	t.check(Vector2(wp.x - BEACON_A.x, wp.z - BEACON_A.z).length() > 12.0 and Vector2(wp.x - LANDING.x, wp.z - LANDING.z).length() < 20.0,
		"S13 starship: near the landing pad, clear of Beacon A")
	var near_it := 99.0
	for it in scene.find_children("*", "Interactable", true, false):
		var ip := (it as Node3D).global_position
		near_it = minf(near_it, Vector2(ip.x - wp.x, ip.z - wp.z).length())
	t.check(near_it > 4.0, "S13 starship: no E point under the wreck (closest %.1f m)" % near_it)
	var in_bank := false
	for h in _hit_layer1(wp + Vector3(0, 0.6, 0)):
		in_bank = in_bank or scene.get_node("Level/Pond").is_ancestor_of(h.collider)
	t.check(in_bank, "S13 starship: it rests inside the pond's walled bank (no walkable route crosses it)")
	t.check(_lights_under(sa) == 0, "S13: the controller itself owns no light nodes")


# --- 5. hydroponic planters -------------------------------------------------------------------------------------------

func _test_planters() -> void:
	var fc: FarmingController = scene.farm_ctl
	var base := scene.spawn.global_position + Vector3(4.0, 0, 0)
	await _stand(base + Vector3(-1.0, 0.0, 0.0))
	state.locker.add("alien_wood", 6)
	state.locker.add("bio_filament", 6)
	var r: Dictionary = state.s4s.place_utility("farm_plot", base, "surface", state.bag, state.locker)
	t.check(bool(r.ok), "S13 planter: a Farm Plot is built through the unchanged utility pipeline", String(r.get("reason", "")))
	var uid := String(state.s4s.placed_utilities[state.s4s.placed_utilities.size() - 1].uid)
	var occ: OcclusionFadeController = scene.occlusion_ctl
	occ.refresh_candidates()
	fc.sync_visuals()
	await t.physics_frame
	var vis: Node3D = fc.visuals.get(uid)
	t.check(vis != null and vis.get_node_or_null("GlassDomeS13") is MeshInstance3D and vis.get_node_or_null("PlanterFrameS13") is MeshInstance3D
		and vis.get_node_or_null("Soil") != null and vis.get_node_or_null("Crop") != null, "S13 planter: glass-domed hydroponic planter (Soil / Crop nodes kept)")
	t.check(not occ._dirty, "S13 planter: building the planter triggers no occlusion rescan")
	t.check(_lights_under(vis) == 0, "S13 planter: no light nodes")
	state.bag.add("seed_glowroot", 1)
	fc.interact(vis.get_node("Use") as Interactable)
	fc.sync_visuals()
	var crop := vis.get_node("Crop") as Node3D
	var sprout := crop.get_child_count()
	t.check(state.farm.has_crop(uid) and sprout > 0 and (crop.get_child(0) as MeshInstance3D).mesh == SpaceMeshS13.mesh("crop:algae:0:0"),
		"S13 planter: Glowroot grows as cyan O2 Algae")
	state.bag.add("water_raw", 1)
	fc.interact(vis.get_node("Use") as Interactable)
	state.farm.tick_ms(200000, false)
	fc.sync_visuals()
	t.check(state.farm.is_mature(uid) and crop.get_child_count() > sprout, "S13 planter: the mature crop has more parts than the sprout")
	t.check(SpaceMeshS13.CROP_STYLE.sungrain == "crystal" and SpaceMeshS13.CROP_STYLE.dewberry == "bulb", "S13 planter: amber Energy Crystals and violet Bio-Polymer Bulbs styles")


# --- 6. HUD telemetry -------------------------------------------------------------------------------------------------

func _test_hud() -> void:
	var hud: Hud1B = scene.hud
	t.check(is_equal_approx(SpaceTelemetryS13.o2_ratio(hud), 1.0), "S13 HUD: on the surface the suit O2 tank reads full")
	t.check(is_equal_approx(SpaceTelemetryS13.power_ratio(hud), hud._light.ratio), "S13 HUD: Suit Power reads the live suit lamp cell")
	t.check(SpaceTelemetryS13.hazards(hud).is_empty() or state.flashlight_charge <= 0.0, "S13 HUD: no visor hazard while the suit is fine")
	var hp_was: float = hud._hp.value
	hud._hp.value = hud._hp.max_value * 0.2
	t.check("integrity" in SpaceTelemetryS13.hazards(hud), "S13 HUD: low integrity raises the red visor-edge hazard")
	hud._hp.value = hp_was
	t.check(FileAccess.get_file_as_string("res://scripts/art/study.gd").contains("SpaceTelemetryS13.draw_card")
		and not FileAccess.get_file_as_string("res://scripts/art/study.gd").contains("\"EXPLORER\""), "S13 HUD: the field card draws the space suit telemetry")


# --- horizon per context ----------------------------------------------------------------------------------------------

func _test_horizon_contexts() -> void:
	var sa: SpaceArtControllerS13 = scene.space_art
	await _stand(scene.spawn.global_position)
	t.check(state.location == "ship" and not sa.horizon_layer.visible, "S13 horizon: hidden aboard the ship", state.location)
	t.check(_env().background_mode == Environment.BG_COLOR, "S13 sky: aboard the ship the background is the flat base colour (no sky cost)")
	await _stand(Vector3(-26.0, 0.0, 26.0))
	t.check(sa.horizon_layer.visible, "S13 horizon: back outside it returns")
	var ok: bool = scene.ug_ctl.travel_to_layer("underground_l1")
	await t.physics_frames(4)
	t.check(ok and not sa.horizon_layer.visible and _env().background_mode == Environment.BG_COLOR, "S13 horizon: hidden in L-1, sky off")
	scene.ug_ctl.travel_to_layer("surface", Vector3(-26.0, 0.1, 26.0))
	await t.physics_frames(4)
	t.check(sa.horizon_layer.visible and _env().background_mode == Environment.BG_SKY, "S13 horizon: back on the surface, sky on")
