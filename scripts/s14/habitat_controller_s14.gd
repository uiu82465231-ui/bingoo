class_name HabitatControllerS14
extends Node
## Scene integration for the S13 dome. The hull and cutaway stay under HomeControllerS11.

const FABRICATOR := "habitat_fabricator"
const GENERATOR := "habitat_generator"
const CHARGER := "habitat_charger"
const CONSOLE := "habitat_ship_console"
const RELAY := "habitat_relay"
const PART_NAMES := {"thruster_core": "Thruster Core", "life_support_regulator": "Life-Support Regulator",
	"quantum_nav_core": "Quantum Nav-Core"}
const RECIPES := ["craft_algae_culture", "craft_crystal_culture", "craft_polymer_culture", "craft_oxygen_capsule",
	"craft_crystal_cell", "craft_rad_lining", "craft_pressure_seal", "craft_spore_filter", "craft_thermal_sheet"]

var host: ForestLanding
var points: Dictionary = {}
var _props: Dictionary = {}
var _warning := ""
var _was_refilling := false
var _was_charging := false
var _visual_mode := -1


func setup(world: ForestLanding) -> void:
	host = world
	var home := host.home_ctl
	_station(GENERATOR, "O2 Generator", Vector3(-0.83, 0.0, -0.08), Color("60bcca"))
	_station(CHARGER, "Suit Charger", Vector3(0.83, 0.0, -0.22), Color("ecab57"))
	_station(FABRICATOR, "Fabricator", Vector3(-0.62, 0.0, 0.55), Color("9f91da"))
	_station(CONSOLE, "Ship Repair Console", Vector3(-0.25, 0.0, 0.92), Color("81a7d8"))
	_station(RELAY, "Habitat Relay", Vector3(-0.99, 0.0, -1.33), Color("569ebc"))
	home.tick(0.0)
	sync_world()


func _station(id: String, label: String, at: Vector3, tint: Color) -> void:
	var root := Node3D.new()
	root.name = id
	root.position = at
	host.home_ctl.root.add_child(root)
	_props[id] = root
	var case := MeshInstance3D.new()
	case.mesh = SpaceMeshS13.mesh("planter_frame")
	case.scale = Vector3(0.37, 1.6, 0.37)
	case.position.y = 0.16
	root.add_child(case)
	var lamp := Label3D.new()
	lamp.text = label
	lamp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lamp.font_size = 20
	lamp.pixel_size = 0.0035
	lamp.modulate = tint
	lamp.position.y = 0.56
	root.add_child(lamp)
	var use := Interactable.new()
	use.kind = id
	use.target_id = id
	use.range_m = 0.85
	root.add_child(use)
	points[id] = use


func sync_world() -> void:
	var active := host.state.habitat.enabled
	var mode := int(active) + (2 if active and host.home_ctl.player_inside else 0)
	if mode == _visual_mode:
		return
	_visual_mode = mode
	for id: String in points:
		var use: Interactable = points[id]
		use.enabled = active and (id == RELAY or host.home_ctl.player_inside)
		var prop: Node3D = _props[id]
		prop.visible = active
	for kind in [HomeControllerS11.KIND_CHEST, HomeControllerS11.KIND_POT]:
		var old: Interactable = host.home_ctl.points[kind]
		old.enabled = not active
	for prop_name in ["Chest", "CookPot"]:
		host.home_ctl.root.get_node(prop_name).visible = not active


func owns(it: Interactable) -> bool:
	return it != null and host.state.habitat.enabled and points.get(it.kind) == it


func prompt_for(it: Interactable) -> String:
	if not owns(it):
		return ""
	var h := host.state.habitat
	match it.kind:
		GENERATOR:
			return "[E] Repair O2 Generator · 2 cyan ore" if not h.repaired else (
				"O2 Generator · [C] Draw Raw Water (2 kJ)" if h.life_support() else "O2 Generator · check Habitat Relay")
		CHARGER:
			return "[E] Charge suit · %.1f kJ reserve" % h.energy_kj if h.life_support() else "Suit Charger · offline"
		FABRICATOR:
			return "[E] Fabricator · cultures and equipment" if h.life_support() else "Fabricator · offline"
		CONSOLE:
			return "[E] Ship Repair Console · Installed %d/3" % h.installed.size()
		RELAY:
			if not h.repaired:
				return "Habitat Relay · repair the generator inside"
			return "[E] Habitat Relay · %s · %.1f kJ · [C] Feed Cell" % ["ON" if h.relay_on else "OFF", h.energy_kj]
	return ""


func interact(it: Interactable) -> bool:
	if not owns(it):
		return false
	var state := host.state
	var h := state.habitat
	match it.kind:
		GENERATOR:
			if h.repaired:
				host.hud.show_toast(prompt_for(it), 2.5)
			elif state.bag.remove({"ore_cyan": 2}):
				h.repaired = true
				h.energy_kj = 24.0
				host.hud.show_toast("Life support online. Use the Fabricator to commission hydroponics.", 4.0)
				host._autosave("habitat_repair")
			else:
				host.hud.show_toast("Bring 2 cyan ore from the landing site.", 3.0)
		CHARGER:
			h.charging = h.life_support() and state.flashlight_charge < state.flashlight_capacity()
			host.hud.show_toast("Suit charging. Stay by the dock." if h.charging else "Suit full or charger offline.", 3.0)
		FABRICATOR:
			if h.life_support():
				host.phase4j_ui.open_panel("habitat_fabricator")
			else:
				host.hud.show_toast("Restore life support to use the Fabricator.", 3.0)
		CONSOLE:
			h.console_seen = true
			host.phase4j_ui.open_panel("habitat_ship_console")
		RELAY:
			if h.repaired:
				h.relay_on = not h.relay_on
				host.hud.show_toast(prompt_for(it), 2.5)
				host._autosave("habitat_relay")
	return true


func service(it: Interactable) -> bool:
	if not owns(it):
		return false
	var state := host.state
	var h := state.habitat
	if it.kind == GENERATOR:
		if not h.life_support() or h.energy_kj < 2.0:
			host.hud.show_toast("The condenser needs 2 kJ of habitat power.", 2.6)
			return true
		var result := state.surv3.gather(state.bag)
		if result.ok:
			h.draw_energy(2.0)
			host.hud.show_toast("Collected Raw Water for the hydroponic planters.", 2.6)
			host._autosave("habitat_water")
		elif not result.reason.is_empty():
			host.hud.show_toast(String(result.reason), 2.6)
		return true
	if it.kind == RELAY:
		if not h.repaired or h.energy_kj > HabitatStateS14.STORAGE_KJ - HabitatStateS14.RELAY_CELL_KJ:
			host.hud.show_toast("Repair the Habitat first or leave room for a cell.", 2.8)
		elif state.bag.remove({"battery": 1}):
			h.energy_kj += HabitatStateS14.RELAY_CELL_KJ
			h.relay_on = true
			host.hud.show_toast("Habitat Relay online · %d kJ added." % HabitatStateS14.RELAY_CELL_KJ, 2.6)
			host._autosave("habitat_relay_cell")
		else:
			host.hud.show_toast("Bring a Power Cell for the Habitat Relay.", 2.6)
		return true
	return false


func can_fabricate() -> bool:
	return host.state.habitat.enabled and host.state.habitat.life_support() and host.home_ctl.player_inside \
		and (points[FABRICATOR] as Interactable).can_use_from(host.player.global_position, host.player.aim_dir)


func tick(delta: float, ppos: Vector3, underground: bool) -> void:
	var state := host.state
	var h := state.habitat
	if not h.enabled or host.combat_paused() or host.player.is_down:
		return
	var on_home := state.planet_id == Phase2BState.HOME
	var outside := not underground and not host.home_ctl.player_inside and state.location != "ship"
	var diving := state.uw.diving or host.player.diving
	var diff := state.p2.survival_drain_mult() * state.guardian4r.oxygen_drain_mult()
	var drain := HabitatStateS14.EVA_DRAIN
	var supply := 0.0
	if diving:
		drain = float(state.uw.cfg("oxygen_drain_per_s", 1.0))
		if underground and state.ug.current_layer == "underground_l3":
			drain = 4.5 if state.uw.has_gear("basic_rebreather") else 9.0
	elif not on_home:
		drain *= 1.6
	elif underground:
		drain *= 1.4
	if not diving and (state.location == "ship" or (underground and host.ug_ctl.suit_air_supply)):
		supply = HabitatStateS14.REFILL_PER_S
	elif on_home and not underground and not diving and (host.home_ctl.player_inside or _at_relay(ppos)):
		if h.life_support() and (state.uw.oxygen >= state.uw.max_oxygen() or h.draw_energy(delta * 0.25)):
			supply = HabitatStateS14.REFILL_PER_S
		elif host.home_ctl.player_inside:
			# Isolated refuge supplies only enough air to reach the ship or another source.
			drain = 0.0
			if state.uw.oxygen < HabitatStateS14.EMERGENCY_O2:
				state.uw.oxygen = minf(HabitatStateS14.EMERGENCY_O2, state.uw.oxygen + 5.0 * delta)
	if underground and host.ug_ctl.suit_air_supply:
		supply = HabitatStateS14.REFILL_PER_S
	var exposure := exposure_at(ppos, outside, diving, not on_home)
	if outside and on_home and exposure.warning.is_empty() and host.guardian_ctl != null:
		var point := WorldWrap.wrap_xz(Vector2(ppos.x, ppos.z))
		if diving and host.guardian_ctl.arena_for("neravoss").rect.has_point(point) and not state.tools.has("pressure_seal"):
			exposure = {"warning": "Reef pressure · Pressure Seal reduces O2 drain", "interval": 0.0, "drain": 1.15}
		elif not diving and host.guardian_ctl.arena_for("vespara").rect.has_point(point) and not state.tools.has("spore_filter"):
			exposure = {"warning": "Grove spores · Spore Filter reduces O2 drain", "interval": 0.0, "drain": 1.24}
		elif not diving and host.guardian_ctl.arena_for("kryolith").rect.has_point(point) and not state.tools.has("thermal_sheet"):
			exposure = {"warning": "Highland cold · Thermal Protection reduces O2 drain", "interval": 0.0, "drain": 1.16}
	if state.uw.is_over_pressure() and not state.tools.has("pressure_seal") and not state.guardian4r.pressure_immune():
		exposure.warning = "High pressure · use a Pressure Seal or surface [V]"
	drain *= float(exposure.drain)
	var suffocating := h.step_air(state.uw, delta, supply, drain * diff)
	var exposed := h.step_exposure(exposure.warning, delta, exposure.interval)
	if h.charging:
		var charger: Interactable = points[CHARGER]
		var gain := minf(7.0 * delta, state.flashlight_capacity() - state.flashlight_charge)
		if not host.home_ctl.player_inside or charger.distance_from(ppos) > charger.range_m or gain <= 0.0 or not h.draw_energy(gain * 0.2):
			h.charging = false
		else:
			state.flashlight_charge += gain
	if h.refilling and not _was_refilling and state.uw.oxygen < state.uw.max_oxygen() - 6.0:
		SfxSynth.play_tone(self, &"machine_hum", -20.0)
	if h.charging and not _was_charging:
		SfxSynth.play_tone(self, &"lift_whir", -20.0)
	_was_refilling = h.refilling
	_was_charging = h.charging
	var low := state.uw.oxygen / state.uw.max_oxygen() <= 0.3
	var warning: String = ""
	if state.uw.oxygen <= 0.0:
		warning = "O2 depleted · press V to surface or N for a capsule" if diving else "O2 depleted · find breathable air or press N for a capsule"
	elif low and not h.refilling:
		warning = "Low oxygen · return to the Habitat or use a capsule [N]"
	elif h.hazard != "":
		warning = h.hazard
	elif state.flashlight_charge <= state.flashlight_capacity() * 0.2 and not h.charging:
		warning = "Low suit power · charger or Power Cell [Q]"
	if warning != _warning:
		_warning = warning
		if not warning.is_empty():
			host.hud.show_warning(warning, 3.0)
			if low or warning.begins_with("Low suit power") or warning == h.hazard:
				SfxSynth.play_tone(self, &"suit_alarm", -17.0)
	if suffocating or exposed:
		host.player.take_hit(1, ppos)


func _at_relay(pos: Vector3) -> bool:
	return (points[RELAY] as Interactable).distance_from(pos) <= 1.1


func exposure_at(pos: Vector3, outside: bool, diving: bool, offworld: bool) -> Dictionary:
	var none := {"warning": "", "interval": 0.0, "drain": 1.0}
	if not outside or offworld:
		return none
	var st := host.state
	if not diving and not FrontierState.is_in_frontier(WorldWrap.wrap_pos(pos)):
		# The landing and its immediately walkable routes are the sheltered tutorial valley.
		return none
	match st.frontier.biome_at(pos.x, pos.z):
		BiomeMapS12.CRATER:
			if not st.tools.has("rad_lining") and not diving:
				return {"warning": "Radiation · install Rad Lining", "interval": 48.0, "drain": 1.15}
		BiomeMapS12.FOREST:
			if not st.tools.has("spore_filter") and not diving:
				return {"warning": "Spore exposure · install a Spore Filter", "interval": 0.0, "drain": 1.9}
		BiomeMapS12.SEA:
			if diving and not (st.tools.has("pressure_seal") or st.uw.has_gear("pressure_suit")):
				return {"warning": "Underwater pressure · install a Pressure Seal or surface [V]", "interval": 0.0, "drain": 1.25}
		BiomeMapS12.HIGHLANDS:
			if not (st.tools.has("thermal_sheet") or st.ug.has_gear("thermal_protection_module")) and not diving:
				return {"warning": "Extreme temperature · install Thermal Protection", "interval": 42.0, "drain": 1.3}
	return none


func console_in_use() -> bool:
	var console: Interactable = points.get(CONSOLE)
	return is_instance_valid(console) and host.state.habitat.enabled and not host.player.is_down \
		and host.state.planet_id == Phase2BState.HOME and not host.state.uw.diving \
		and host.phase4j_ui.active_tab == CONSOLE and host.phase4j_ui.is_open() \
		and host.player.global_position.distance_to(console.global_position) <= console.range_m + 0.2


func install_assembly(part: String) -> bool:
	if not console_in_use() or not host.state.install_ship_part(part):
		return false
	host.space_art.sync_repair()
	var line := "%s installed" % PART_NAMES[part]
	if host.state.habitat.installed.size() == 3:
		line = "Repair complete · run the launch checks at this console"
	host.hud.show_toast(line, 3.5)
	SfxSynth.play_tone(self, &"shipyard_weld", -13.0)
	host._autosave("install_" + part)
	return true


func objective() -> String:
	var state := host.state
	var h := state.habitat
	if h.expedition_complete:
		return "Expedition Complete · the habitat and ship remain available"
	if h.installed.size() == 3:
		return "Repair Complete · open the Ship Repair Console for launch checks"
	if not h.repaired:
		if state.bag.count("ore_cyan") < 2:
			return "Mine 2 cyan ore at the landing site [E]"
		var offset := WorldWrap.wrapped_delta(host.player.global_position, HomeControllerS11.DOOR_TOWARD)
		return "Habitat airlock %.0f m · repair the O2 Generator [E]" % Vector2(offset.x, offset.z).length()
	if not h.planters_online:
		return "Use the Habitat Fabricator to commission the hydroponic planters"
	if state.farm.harvests == 0:
		if state.farm.planted_count() == 0:
			return "Fabricate an O2 Algae Culture and plant it at a hydroponic planter [E]"
		return "Feed the planter with Raw Water and let it grow. Check the Ship Repair Console."
	if h.claimed_parts.size() > h.installed.size():
		return "Install the recovered assemblies at the Ship Repair Console · %d/3 installed" % h.installed.size()
	return "Explore the Guardian arenas · visit the Ship Repair Console for routes · %d/3 installed" % h.installed.size()
