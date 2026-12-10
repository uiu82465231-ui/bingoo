class_name Phase2BController
extends Node3D
## Phase 2B in the forest scene. Rules live in Phase2BState (state.p2b); this
## node renders them and turns input into rule calls:
##   Star Map at the cockpit console (E): pick a planet, read what each
##   companion will do there (atmosphere rule), fly (E) or close (Esc).
##   Zone swap: the ship stays put and the outside changes. The Spore moon is
##   a temporary zone (root node SporeMoon) shown in place of the forest
##   nodes, which are hidden and disabled (their colliders leave physics).
##   Pet pad C: craft the Spore rebreather, then C again fits it on Emberling.
## Called from ForestLanding: setup, apply_world, set_zone, tick, handle_input,
## prompt_for, interact, craft_at_pet_pad, pet_pad_hint, debug.

const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
## Forest-only nodes. Level/Ground keeps its collider (shared floor); only its
## tiles swap. The ship, markers and actors stay.
const FOREST_NODES := ["Level/Paths", "Level/Blockers", "Level/Pond", "Level/Shortcut", "Level/Detour",
	"Level/ForestCamp", "Level/ForestRoute", "Level/Ores", "Level/Decor", "Level/Nest", "Level/Ground/Tiles"]
## Spore moon: grey-violet dust under a pale green-gold haze (night-world pass).
const MOON_ENV := {"background": Color(0.08, 0.07, 0.1), "ambient": Color(0.6, 0.56, 0.66),
	"ambient_energy": 0.4, "light": Color(0.85, 0.92, 0.6), "light_energy": 0.35}

var host   # ForestLanding
var moon: Node3D
var zone := Phase2BState.HOME
var map_open := false
var selected := ""
var map_backdrop: ColorRect
var map_panel: PanelContainer
var map_text: RichTextLabel
var hud_line: Label
var fade: ColorRect
var _forest_env := {}


func setup(p_host) -> void:
	host = p_host
	moon = host.get_node("SporeMoon")
	for path in ["Level/Ground", "Level/Ship", "SporeMoon"]:
		host.get_node(path).add_to_group("nav_" + Phase2BState.MOON)
	var env: Environment = (host.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := host.get_node("Moon") as DirectionalLight3D
	_forest_env = {"background": env.background_color, "ambient": env.ambient_light_color,
		"ambient_energy": env.ambient_light_energy, "light": sun.light_color, "light_energy": sun.light_energy}
	var root: Control = host.hud.get_node("Root")
	hud_line = Label.new()
	hud_line.name = "Phase2BLine"
	hud_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hud_line.offset_left = 14
	hud_line.offset_top = -68
	hud_line.offset_right = -14
	hud_line.offset_bottom = -46
	hud_line.add_theme_font_size_override("font_size", 13)
	hud_line.add_theme_color_override("font_color", Color(0.95, 0.9, 0.5))
	hud_line.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_line.add_theme_constant_override("outline_size", 5)
	root.add_child(hud_line)
	map_backdrop = ColorRect.new()
	map_backdrop.name = "StarMapBackdrop"
	map_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_backdrop.color = Color(0.01, 0.02, 0.05, 0.45)
	map_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	map_backdrop.visible = false
	root.add_child(map_backdrop)
	map_panel = PanelContainer.new()
	map_panel.name = "StarMap"
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -350
	map_panel.offset_right = 350
	map_panel.offset_top = -235
	map_panel.offset_bottom = 235
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.1, 0.92)
	sb.border_color = Color(0.4, 0.8, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	map_panel.add_theme_stylebox_override("panel", sb)
	map_text = RichTextLabel.new()
	map_text.name = "Text"
	map_text.bbcode_enabled = true
	map_text.fit_content = true
	map_text.scroll_active = false
	map_text.add_theme_font_size_override("normal_font_size", 15)
	map_text.add_theme_font_size_override("bold_font_size", 18)
	map_panel.add_child(map_text)
	map_panel.visible = false
	root.add_child(map_panel)
	fade = ColorRect.new()
	fade.name = "TravelFade"
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)


func state() -> GameState1B:
	return host.state


func p2b() -> Phase2BState:
	return host.state.p2b


# --- Zone swap ---------------------------------------------------------------------

## Make the scene match state (boot, load, new game, death). Call after
## Phase2AController.apply_world so the boss and nest loot exist.
func apply_world() -> void:
	close_map()
	set_zone(state().planet_id)


## Show one planet's zone around the ship. Safe to call repeatedly.
func set_zone(planet_id: String) -> void:
	zone = planet_id
	var forest := planet_id == Phase2BState.HOME
	for path in FOREST_NODES:
		_set_active(host.get_node(path), forest)
	host.sync_camp_gate()
	_set_active(moon, not forest)
	_set_active(host.enemy, forest)
	if host.phase2a:
		if host.phase2a.boss and is_instance_valid(host.phase2a.boss):
			_set_active(host.phase2a.boss, forest)
		if host.phase2a.drop_point and is_instance_valid(host.phase2a.drop_point):
			_set_active(host.phase2a.drop_point, forest)
	if host.released_pod_visual and is_instance_valid(host.released_pod_visual):
		host.released_pod_visual.visible = forest
	host.player.click_orders.zone = "forest" if forest else planet_id
	host.player.click_orders.cancel()
	var e: Dictionary = _forest_env if forest else MOON_ENV
	var env: Environment = (host.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.background_color = e.background
	env.ambient_light_color = e.ambient
	env.ambient_light_energy = e.ambient_energy
	var sun := host.get_node("Moon") as DirectionalLight3D
	sun.light_color = e.light
	sun.light_energy = e.light_energy


static func _set_active(n: Node, on: bool) -> void:
	if n is Node3D:
		(n as Node3D).visible = on
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


# --- Star Map -----------------------------------------------------------------------

func open_map() -> void:
	map_open = true
	selected = ""
	for id in _planet_order():
		if id != state().planet_id:
			selected = id
			break
	if map_backdrop != null:
		map_backdrop.visible = true
	map_panel.visible = true
	if host != null and host.has_method("acquire_pause"):
		host.acquire_pause(&"star_map")
	else:
		host.player.movement_locked = true
		host.player.velocity = Vector3.ZERO
		host.player.click_orders.cancel()
	_render_map()


func close_map() -> void:
	if not map_open:
		return
	map_open = false
	if map_backdrop != null:
		map_backdrop.visible = false
	map_panel.visible = false
	if host != null and host.has_method("release_pause"):
		host.release_pause(&"star_map")
	else:
		host.player.movement_locked = false


func _planet_order() -> Array:
	var ids: Array = host._db.planet_ids()
	ids.sort()
	ids.erase(Phase2BState.HOME)
	ids.push_front(Phase2BState.HOME)
	return ids


func _render_map() -> void:
	var t := "[b]STAR MAP[/b]\n"
	for id in _planet_order():
		var here := " · [color=#7fe6c8]YOU ARE HERE[/color]" if id == state().planet_id else ""
		var mark := "> " if id == selected else "   "
		t += "%s%s ([i]%s[/i])%s\n" % [mark, p2b().planet_name(id), p2b().env_name(id), here]
		t += "      [color=#8fa3c0]%s[/color]\n" % String(host._db.tune("phase2b.planet_blurbs", {}).get(id, ""))
	var chk := p2b().travel_check(selected)
	t += "\n[b]Destination: %s[/b] · %s\n" % [p2b().planet_name(selected), p2b().env_name(selected)]
	t += "You can always land and explore on your own.\n"
	for n in chk.notes:
		var col := "#ffb070" if String(n).contains("cannot breathe") else "#cfe8ff"
		t += "[color=%s]• %s[/color]\n" % [col, n]
	for b in chk.blockers:
		t += "[color=#ff6a5a]✕ %s[/color]\n" % b
	t += "\n" + state().guardians.codex_bbcode() + "\n"
	if state().ship != null:
		var rd := state().ship.departure_readiness()
		var rcol := "#5ef2b8" if bool(rd.ready) else "#ffd070"
		t += "[color=%s][b]Interplanetary Readiness:[/b] %d / %d%s[/color]\n" % [
			rcol, int(rd.passed), int(rd.total),
			"  [READY FOR DEPARTURE]" if bool(rd.ready) else "  (open Shipyard [8] -> Shipyard)"]
	if state().exp4q != null:
		var csum: Dictionary = state().exp4q.completion_summary()
		var pcol := "#5ef2b8" if bool(csum.planet_complete) else "#a8d8ff"
		t += "[color=%s][b]First Planet Story:[/b] %d / %d Chapters · Discoveries %d/%d%s[/color]\n" % [
			pcol, int(csum.chapters_done), int(csum.chapters_total),
			int(csum.discoveries_done), int(csum.discoveries_total),
			"  [PLANET COMPLETE · PHASE 5 READY]" if bool(csum.planet_complete) else ""]
	var nav_hint := "   [C] Activate Nav Core" if state().guardians.all_cores_collected() and not state().guardians.nav_core_activated else ""
	t += "\n[A/D] choose   %s%s   [Esc] close" % ["[E] fly" if chk.ok else "[color=#777]E fly (blocked)[/color]", nav_hint]
	map_text.text = t


func map_text_plain() -> String:
	return map_text.get_parsed_text() if map_text else ""


## Input while the Star Map is open (the map takes all input).
func handle_map_input(pressed: Callable) -> void:
	if pressed.call(&"star_map_close"):
		close_map()
		return
	var order := _planet_order()
	var dir := 0
	if pressed.call(&"move_left") or pressed.call(&"move_up"):
		dir = -1
	elif pressed.call(&"move_right") or pressed.call(&"move_down"):
		dir = 1
	if dir != 0:
		var i := order.find(selected)
		selected = order[(i + dir + order.size()) % order.size()]
		_render_map()
	if pressed.call(&"interact"):
		travel_to(selected)
	if pressed.call(&"craft"):
		var nerr := state().guardians.activate_navigation_core()
		if nerr == "":
			host.hud.show_toast("Ship Navigation Core ACTIVATED! Next Sector Unlocked: Cinder Spire", 4.0)
			host._autosave("nav_core_activated")
			_render_map()
		else:
			host.hud.show_toast(nerr, 2.5)


func travel_to(dest: String) -> bool:
	var from: String = state().planet_id
	var r := p2b().travel(dest)
	if not r.ok:
		host.hud.show_toast(r.error, 2.5)
		_render_map()
		return false
	close_map()
	host.pet.set_status(state().pet_status, true)
	host.phase2a.apply_world()
	set_zone(dest)
	host.interior.update_roof(host.player.global_position, true)
	SfxSynthScript.play_tone(host, &"lumen_chime")
	fade.color = Color(0, 0, 0, 1)
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	var msg := "Landed on the %s (%s)." % [p2b().planet_name(dest), p2b().env_name(dest)]
	if from != dest and dest == Phase2BState.HOME:
		msg = "Back home on the %s. Everything you left here is as it was." % p2b().planet_name(dest)
	for name in r.rested:
		msg += " %s %s on the ship." % [name, "waits aboard" if name == "Emberling" else "rests"]
	if state().pet_status == GameState1B.STATUS_WORKING:
		msg += " Lumen keeps making cells."
	host.hud.show_toast(msg, 5.0)
	host._autosave("travel")
	return true


# --- Per frame / prompts / pet pad ------------------------------------------------------

func tick(_delta: float) -> void:
	if map_open:
		_render_map()
	hud_line.text = _hud_text()


func _hud_text() -> String:
	var parts := PackedStringArray()
	parts.append("Planet: %s (%s)" % [p2b().planet_name(state().planet_id), p2b().env_name(state().planet_id)])
	var e: Dictionary = state().p2.ember()
	if not e.is_empty() and state().p2.ember_alive():
		parts.append("Emberling gear: %s" % ("Spore rebreather" if e.gear_id == Phase2BState.GEAR_ID else "none"))
	if p2b().spores() > 0:
		parts.append("Spore crystals %d" % p2b().spores())
	if p2b().gear_items() > 0:
		parts.append("Rebreather ready to fit (pet pad C)")
	return "   ".join(parts)


func prompt_for(it: Interactable) -> String:
	if it.kind == "star_map":
		return "[E] Star Map (fly between planets)"
	return ""


## Returns true when the interactable was a Phase 2B one.
func interact(it: Interactable) -> bool:
	if it.kind != "star_map":
		return false
	open_map()
	return true


## Extra pet pad prompt (after the Lumen part).
func pet_pad_hint() -> String:
	if state().p2.has_ember() and p2b().ember_gear() == null and p2b().gear_items() > 0:
		return "   [C] Fit rebreather on Emberling"
	if p2b().ember_gear() == null and p2b().gear_items() == 0 and (p2b().spores() > 0 or p2b().travels > 0):
		return "   [C] Craft Spore rebreather (2 spore + 1 cell)"
	return ""


## C at the pet pad: craft the rebreather, or fit a crafted one.
func craft_at_pet_pad() -> bool:
	var use := host.get_node("Level/Ship/PetPad/Use") as Interactable
	if not use.can_use_from(host.player.global_position, host.player.aim_dir):
		return false
	var err := ""
	if p2b().gear_items() > 0 or p2b().ember_gear() != null:
		err = p2b().fit_rebreather(state().location == "ship")
		if err == "":
			SfxSynthScript.play_tone(host, &"lumen_chime")
			host.hud.show_toast("Spore rebreather fitted: Emberling can breathe spore haze now", 3.0)
	else:
		err = p2b().craft_rebreather()
		if err == "":
			host.hud.show_toast("Crafted a Spore rebreather. C again fits it on Emberling", 3.0)
	if err != "":
		host.hud.show_toast(err, 2.5)
	else:
		host._autosave("gear")
	return true


func debug() -> Dictionary:
	return {
		"planet": state().planet_id,
		"zone": zone,
		"travels": p2b().travels,
		"visited": p2b().visited.duplicate(),
		"map_open": map_open,
		"map_selected": selected,
		"map_text": map_text_plain() if map_open else "",
		"ember_gear": p2b().ember_gear() if p2b().ember_gear() != null else "",
		"spores": p2b().spores(),
		"gear_items": p2b().gear_items(),
		"moon_visible": moon.visible,
	}
