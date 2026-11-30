class_name LookoutSurveyController
extends Node3D
## Lookout survey route in the forest scene. Rules: LookoutSurvey
## (state.survey). This node streams the three survey chunks (ridge south,
## ridge north with the station, return ramp), renders their state (parts,
## station lamp/sign, ramp barrier) and handles E at parts, the rest point
## and the station (look, then confirm the repair; claim the reward).
## Called from ForestLanding: setup, apply_world, tick, prompt_for, interact,
## objective_hint, safe_point_for, debug.

const CHUNKS := {
	"SurveySouth": preload("res://scenes/world/survey_south.tscn"),
	"SurveyNorth": preload("res://scenes/world/survey_north.tscn"),
	"SurveyRamp": preload("res://scenes/world/survey_ramp.tscn"),
}
const BOUNDS := {
	"SurveySouth": Rect2(-20.0, -2.5, 3.5, 7.0),
	"SurveyNorth": Rect2(-20.0, -10.0, 3.5, 7.5),
	"SurveyRamp": Rect2(-16.5, 1.0, 7.0, 2.0),
}
const RIDGE := Rect2(-20.0, -10.0, 3.5, 14.5)
## Same distances as the River Glade chunks (ForestRouteController).
const LOAD_DISTANCE := 15.0
const UNLOAD_DISTANCE := 17.0
const RIDGE_Y := 2.4

var host   # ForestLanding
var root_node: Node3D
var survey_node: Node3D
var resident := {}
var loads := 0
var unloads := 0
var shortcut_zone: Rect2
var _confirm_left := 0.0
var _on_ridge := false


func setup(p_host) -> void:
	host = p_host
	root_node = host.get_node("Level/ForestRoute")
	survey_node = root_node.get_node("Survey")
	shortcut_zone = survey_node.get_node("ShortcutZone").get_meta("rect")


func survey() -> LookoutSurvey:
	return host.state.survey


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func on_ridge(p: Vector3) -> bool:
	return RIDGE.has_point(Vector2(p.x, p.z)) and p.y > RIDGE_Y - 0.3


## Make the scene match state (boot, load, new game, death, travel).
func apply_world() -> void:
	_confirm_left = 0.0
	_stream(true)


func _stream(refresh := false) -> void:
	var p: Vector3 = host.player.global_position
	var point := Vector2(p.x, p.z)
	var changed := false
	for id: String in CHUNKS:
		var area: Rect2 = BOUNDS[id]
		var distance := point.distance_to(point.clamp(area.position, area.end))
		if resident.has(id):
			if on_forest() and distance <= UNLOAD_DISTANCE:
				continue
			var old: Node3D = resident[id]
			root_node.remove_child(old)
			old.queue_free()
			resident.erase(id)
			unloads += 1
			changed = true
		elif on_forest() and distance <= LOAD_DISTANCE:
			var chunk: Node3D = CHUNKS[id].instantiate()
			root_node.add_child(chunk)
			resident[id] = chunk
			loads += 1
			changed = true
	if changed or refresh:
		_refresh()


## Render state into whatever chunks are resident.
func _refresh() -> void:
	for id: String in resident:
		for n in (resident[id] as Node).find_children("*", "Node3D", true, false):
			if n.has_meta("part_id"):
				var taken: bool = survey().parts.has(String(n.get_meta("part_id")))
				(n.get_node("Visual") as Node3D).visible = not taken
				(n.get_node("Sign") as Node3D).visible = not taken
				(n.get_node("Use") as Interactable).enabled = not taken
	var north: Node3D = resident.get("SurveyNorth")
	if north:
		var online := survey().repaired
		var col := Color(0.35, 1.0, 0.5) if online else Color(1.0, 0.3, 0.2)
		var lamp := north.get_node("Station/Visual/StatusLamp") as MeshInstance3D
		var mat := (lamp.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col
		lamp.material_override = mat
		(north.get_node("Station/Visual/StatusLight") as OmniLight3D).light_color = col
		var label := north.get_node("Station/Sign") as Label3D
		label.text = "SURVEY STATION · ONLINE" if online else "SURVEY STATION · OFFLINE"
		label.modulate = Color(0.6, 1.0, 0.7) if online else Color(1.0, 0.55, 0.45)
	var ramp: Node3D = resident.get("SurveyRamp")
	if ramp:
		var barrier := ramp.get_node_or_null("Barrier") as StaticBody3D
		if barrier:
			barrier.visible = not survey().repaired
			(barrier.get_node("CollisionShape3D") as CollisionShape3D).disabled = survey().repaired


# --- Per frame --------------------------------------------------------------------

func tick(delta: float) -> void:
	_stream()
	_confirm_left = maxf(0.0, _confirm_left - delta)
	if not on_forest():
		return
	var p: Vector3 = host.player.global_position
	var now: bool = on_ridge(p) and host.player.traverse == "walk"
	if now and not _on_ridge:
		if not survey().started:
			survey().begin()
			host.hud.show_toast("Survey trail: find 3 survey parts and repair the station at the north end", 4.0)
		var low := float(host._db.tune("survey.low_need_warning", 30.0))
		if host.state.route.hunger < low or host.state.route.thirst < low:
			host.hud.show_toast("Low on food or water: eat a trail ration (R) before the long ridge", 3.5)
	_on_ridge = now
	if survey().repaired and not survey().shortcut_used and host.player.traverse == "walk" \
			and shortcut_zone.has_point(Vector2(p.x, p.z)) and p.y < 0.3:
		if survey().note_shortcut():
			host.hud.show_toast("Return ramp used: the ship is just south-east", 3.0)
			host._autosave("survey_shortcut")
	if host.state.location == "ship" and survey().arrive_at_ship():
		host.hud.show_toast("Survey route complete", 3.0)
		host._autosave("survey_complete")


# --- Interaction ------------------------------------------------------------------

func _station_lines() -> String:
	var have: int = host.state.bag.count(survey().part_item())
	return "needs %d survey parts (have %d) · unlocks: return ramp + reward (2 cells, 1 trail ration)" % [survey().needed(), have]


func prompt_for(it: Interactable) -> String:
	match it.kind:
		"survey_part":
			return "[E] Pick up survey part (%d/%d found)" % [survey().parts.size(), survey().needed()]
		"survey_rest":
			return "Rest point · [E] eat a trail ration%s" % ("" if host.state.bag.count(ForestRoute.RATION) > 0 else " (none carried)")
		"survey_station":
			if not survey().repaired:
				if _confirm_left > 0.0:
					return "[E] CONFIRM repair: use %d survey parts" % survey().needed()
				return "[E] Repair survey station · " + _station_lines()
			if not survey().reward_claimed:
				return "Survey station ONLINE · [E] Take reward: 2 battery cells + 1 trail ration"
			return "Survey station ONLINE · return ramp open (east)"
	return ""


## Returns true when the interactable was a survey one.
func interact(it: Interactable) -> bool:
	match it.kind:
		"survey_part":
			var err := survey().gather_part(it.target_id, host.state.bag)
			if err != "":
				host.hud.show_toast(err, 2.0)
				return true
			_refresh()
			host._play_recover_pose()
			host.hud.show_toast("+1 Survey part (%d/%d)" % [survey().parts.size(), survey().needed()], 2.0)
			host._autosave("survey_part")
		"survey_rest":
			host.forest_route.eat()
		"survey_station":
			_station_e()
		_:
			return false
	return true


func _station_e() -> void:
	if survey().repaired:
		var err := survey().claim_reward(host.state.bag)
		if err != "":
			host.hud.show_toast(err, 2.5)
			return
		host.hud.show_toast("Reward: +2 battery cells, +1 trail ration", 2.5)
		host._autosave("survey_reward")
		return
	var have: int = host.state.bag.count(survey().part_item())
	if have < survey().needed():
		host.hud.show_toast("Need %d survey parts in your bag (have %d)" % [survey().needed(), have], 2.5)
		return
	if _confirm_left <= 0.0:
		_confirm_left = float(host._db.tune("survey.confirm_s", 6.0))
		host.hud.show_toast("Repair uses %d survey parts and opens the return ramp. Press E again to confirm." % survey().needed(), 3.0)
		return
	_confirm_left = 0.0
	var err := survey().repair(host.state.bag)
	if err != "":
		host.hud.show_toast(err, 2.5)
		return
	_refresh()
	host.hud.show_toast("Survey station ONLINE: the return ramp is open (east of the ridge)", 3.5)
	host._autosave("survey_repair")


## Leaving the station drops a pending confirmation.
func clear_confirm_if_away(it: Interactable) -> void:
	if it == null or it.kind != "survey_station":
		_confirm_left = 0.0


# --- Objective / save safety ---------------------------------------------------------

func objective_hint() -> String:
	var sv := survey()
	var p: Vector3 = host.player.global_position
	match sv.stage():
		"complete":
			return ""
		"explore":
			# Supplied for the trip: a ration crafted (carried) or already eaten.
			var supplied: bool = host.state.route.progress != ForestRoute.OUTBOUND or host.state.bag.count(ForestRoute.RATION) > 0
			if supplied and p.y > RIDGE_Y - 0.3 and p.x < -16.0 and p.z < 8.5:
				return "Survey: Walk north from the lookout deck along the cliff ridge"
			return ""
		"find_parts":
			return "Survey: Find survey parts on the ridge (%d/%d)" % [sv.parts.size(), sv.needed()]
		"repair":
			return "Survey: Repair the survey station at the north end of the ridge (E)"
		"use_shortcut":
			if not sv.reward_claimed and p.z < -6.0 and on_ridge(p):
				return "Survey: Take the station reward (E), then the return ramp east"
			return "Survey: Take the return ramp east of the ridge"
		"return":
			return "Survey: Return to the ship"
	return ""


func safe_point_for(p: Vector3) -> Variant:
	var area := RIDGE.merge(BOUNDS["SurveyRamp"]).merge(shortcut_zone).grow(1.0)
	if not area.has_point(Vector2(p.x, p.z)):
		return null
	var best = null
	var best_d := INF
	for m in survey_node.get_node("SafePoints").get_children():
		var q: Vector3 = (m as Node3D).global_position
		var d := q.distance_to(p)
		if d < best_d:
			best_d = d
			best = q
	return best


func debug() -> Dictionary:
	var d := survey().to_dict()
	d["stage"] = survey().stage()
	d["resident"] = resident.keys()
	d["loads"] = loads
	d["unloads"] = unloads
	d["confirm"] = _confirm_left > 0.0
	return d
