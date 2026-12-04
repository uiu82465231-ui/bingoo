class_name CompanionController
extends Node3D
## Phase 4L scene side of the creature systems. Rules: CompanionState
## (state.comp) and CreatureRegistry. This node:
##  - scans: an RMB-locked wild creature becomes OBSERVED at once and SCANNED
##    after the lock is held `scan_lock_s` within range and line of sight;
##  - captures (Y) with the best capture device in the bag, and feeds (E with
##    no other E target) tameable creatures to build trust;
##  - places the creature nests (surface + L-1..L-4) as E targets;
##  - drives the one active Phase 4L companion: follow / stay / return,
##    assist / defensive / passive combat through the normal damage pipeline
##    (apply_shot), skills with cooldown and stamina, taking hits from hostile
##    creatures next to it, downed + revive (E), and waiting in a safe spot
##    when the region needs gear it does not have.
## Called from ForestLanding: setup, apply_world, tick, handle_input,
## prompt_for, interact, interact_fallback, debug.

const MODES := ["assist", "defensive", "passive", "stay"]
const NIGHT_DIR := "res://assets/sprites/starlit_night/"
const UG_DIR := "res://assets/sprites/underground_4k/"
const SPRITES := {
	"wetland_moth": NIGHT_DIR + "wetland_moth.png", "cavern_moth": NIGHT_DIR + "wetland_moth.png",
	"moss_shellback": NIGHT_DIR + "uw_shellback.png", "shellback": NIGHT_DIR + "uw_shellback.png",
	"shard_strider": NIGHT_DIR + "crystal_guardian_calm.png", "glowfin": NIGHT_DIR + "uw_glowfin.png",
	"lantern_stalker": NIGHT_DIR + "uw_lantern_stalker_calm.png", "cave_stalker": NIGHT_DIR + "uw_lantern_stalker_calm.png",
	"abyss_manta": NIGHT_DIR + "uw_abyss_manta.png",
}
const DEVICE_ORDER := ["bio_capture_device", "capture_capsule_reinforced", "capture_capsule_basic"]

var host   # ForestLanding
var reg: CreatureRegistry
var actor: CharacterBody3D
var actor_uid := ""
var actor_sprite: Sprite3D
var actor_label: Label3D
var nest_root: Node3D
var nest_nodes: Dictionary = {}   # nest_id -> Interactable
var hud_line: Label
var mode := "assist"
var waiting_reason := ""
var last_safe := Vector3.ZERO
var engaged: Node3D               # current combat target
var kills := 0
var hits := 0
var hits_taken := 0
var skill_uses := 0
var teleports := 0
var captures := 0
var last_capture := ""   # last Y result (debug / Web QA)
var _lock_target: Node3D
var _lock_ms := 0.0
var _scan_done: Dictionary = {}    # wild key -> true (this session)
var _atk_cd := 0.0
var _skill_cd := 0.0
var _hurt_cd := 0.0
var _defend_left := 0.0
var _last_player_hp := 0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _sidestep := 0.0
var _warned_region := ""
var _layer_key := ""
## Tests only: force the companion environment region.
var region_override := ""


func setup(p_host) -> void:
	host = p_host
	reg = host.state.comp.reg
	nest_root = Node3D.new()
	nest_root.name = "CreatureNests"
	host.add_child(nest_root)
	hud_line = Label.new()
	hud_line.name = "CompanionLine"
	hud_line.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_line.offset_left = -360
	hud_line.offset_right = 360
	hud_line.offset_top = 128
	hud_line.offset_bottom = 152
	hud_line.add_theme_font_size_override("font_size", 14)
	hud_line.add_theme_color_override("font_color", Color(0.75, 1.0, 0.8))
	hud_line.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_line.add_theme_constant_override("outline_size", 6)
	(host.hud.get_node("Root") as Control).add_child(hud_line)


func comp() -> CompanionState:
	return host.state.comp


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


# --- World sync -------------------------------------------------------------------

func apply_world() -> void:
	_lock_target = null
	_lock_ms = 0.0
	engaged = null
	waiting_reason = ""
	_warned_region = ""
	_layer_key = ""
	_rebuild_actor(true)
	_sync_nests(true)
	_last_player_hp = host.player.hp


func _rebuild_actor(place_near_player: bool) -> void:
	var want := comp().active_uid
	if actor != null and (want == "" or want != actor_uid) and _downed_actor_uid() == "":
		actor.queue_free()
		actor = null
		actor_uid = ""
	if want == "" or actor != null:
		return
	var c := comp().find(want)
	actor = CharacterBody3D.new()
	actor.name = "Companion4L"
	actor.collision_layer = 0
	actor.collision_mask = 1
	actor.floor_snap_length = 0.6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 0.9
	cs.shape = cap
	cs.position = Vector3(0, 0.45, 0)
	actor.add_child(cs)
	actor_sprite = Sprite3D.new()
	actor_sprite.name = "Sprite"
	actor_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actor_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	var tex := _species_texture(String(c.species_id))
	if tex != null:
		actor_sprite.texture = tex
		actor_sprite.pixel_size = 1.0 / maxf(1.0, float(tex.get_height()))
		actor_sprite.position = Vector3(0, 0.55, 0)
	actor.add_child(actor_sprite)
	if tex == null:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.95, 0.8)
		sm.material = mat
		mi.mesh = sm
		mi.position = Vector3(0, 0.4, 0)
		actor.add_child(mi)
	actor_label = Label3D.new()
	actor_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actor_label.font_size = 30
	actor_label.outline_size = 9
	actor_label.pixel_size = 0.005
	actor_label.no_depth_test = true
	actor_label.position = Vector3(0, 1.35, 0)
	actor_label.modulate = Color(0.7, 1.0, 0.8)
	actor.add_child(actor_label)
	host.add_child(actor)
	actor_uid = want
	if place_near_player:
		_teleport_near_player()
	last_safe = actor.global_position


func _species_texture(sid: String) -> Texture2D:
	var p := String(SPRITES.get(sid, UG_DIR + "creature_%s.png" % sid))
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _teleport_near_player() -> void:
	if actor == null:
		return
	var pp: Vector3 = host.player.global_position
	var back: Vector3 = -host.player.aim_dir
	back.y = 0.0
	if back.length() < 0.1:
		back = Vector3(0, 0, 1)
	back = back.normalized()
	for off in [back * 1.6, Vector3(1.6, 0, 0), Vector3(-1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, -1.6), Vector3.ZERO]:
		var q: Vector3 = pp + off
		var hit := _ray(q + Vector3.UP * 1.5, q + Vector3.DOWN * 2.5)
		if not hit.is_empty() and absf(float(hit.position.y) - pp.y) < 0.8 and _clear(hit.position):
			actor.global_position = hit.position
			actor.velocity = Vector3.ZERO
			actor.reset_physics_interpolation()
			teleports += 1
			return
	actor.global_position = pp
	teleports += 1


func _clear(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 0.85
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.5)
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	return get_world_3d().direct_space_state.intersect_ray(q)


func line_of_sight(a: Vector3, b: Vector3) -> bool:
	return _ray(a, b, 1).is_empty()


# --- Nests -----------------------------------------------------------------------

func _layer_now() -> String:
	return host.state.ug.current_layer if host.state.ug.is_underground() else "surface"


func nest_position(n: Dictionary) -> Variant:
	if n.get("position") is Array:
		var a: Array = n.position
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	var lid := String(n.layer_id)
	var spec := CaveGenerator.generate_layer(host.state.ug.world_seed, lid)
	var y := CaveGenerator.layer_y(lid)
	var rooms: Array = spec.get("rooms", [])
	for want_kind in ["entry", "main", "descent"]:
		for r in rooms:
			if String(r.kind) == want_kind:
				var rect: Rect2 = r.rect
				return Vector3(rect.get_center().x + 2.5, y, rect.get_center().y + 2.0)
	return null


func _sync_nests(force := false) -> void:
	var key := "%s|%s" % [host.state.planet_id, _layer_now()]
	if key == _layer_key and not force:
		return
	_layer_key = key
	for nid in nest_nodes.keys():
		(nest_nodes[nid] as Node).queue_free()
	nest_nodes.clear()
	if not on_forest():
		return
	for n in reg.nests():
		if String(n.layer_id) != _layer_now():
			continue
		var pos = nest_position(n)
		if pos == null:
			continue
		var it := Interactable.new()
		it.name = "Nest_%s" % String(n.nest_id)
		it.kind = "creature_nest"
		it.target_id = String(n.nest_id)
		it.prompt = "Nest"
		it.range_m = 1.8
		it.max_height_diff = 1.5
		nest_root.add_child(it)
		it.global_position = pos
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.55
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.42, 0.28)
		tm.material = mat
		mi.mesh = tm
		mi.position = Vector3(0, 0.08, 0)
		it.add_child(mi)
		var egg := MeshInstance3D.new()
		egg.name = "Egg"
		var em := SphereMesh.new()
		em.radius = 0.16
		em.height = 0.4
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.95, 0.92, 0.75)
		emat.emission_enabled = true
		emat.emission = Color(0.6, 0.9, 0.8)
		emat.emission_energy_multiplier = 0.6
		em.material = emat
		egg.mesh = em
		egg.position = Vector3(0, 0.22, 0)
		it.add_child(egg)
		var lab := Label3D.new()
		lab.name = "Sign"
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 30
		lab.outline_size = 8
		lab.pixel_size = 0.005
		lab.no_depth_test = true
		lab.position = Vector3(0, 1.1, 0)
		lab.modulate = Color(1.0, 0.9, 0.6)
		it.add_child(lab)
		nest_nodes[String(n.nest_id)] = it
	_refresh_nests()


func _refresh_nests() -> void:
	for nid: String in nest_nodes:
		var it: Interactable = nest_nodes[nid]
		var n := reg.nest(nid)
		var count := comp().nest_eggs(nid)
		(it.get_node("Egg") as Node3D).visible = count > 0
		(it.get_node("Sign") as Label3D).text = "%s NEST · %d egg%s" % [String(n.kind).to_upper(), count, "" if count == 1 else "s"]


# --- Per frame ----------------------------------------------------------------------

func tick(delta: float) -> void:
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_skill_cd = maxf(0.0, _skill_cd - delta)
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	_defend_left = maxf(0.0, _defend_left - delta)
	_sync_nests()
	if actor_uid != comp().active_uid and _downed_actor_uid() == "":
		_rebuild_actor(true)
	_scan_tick(delta)
	_actor_tick(delta)
	_refresh_nests()
	_update_hud()
	_last_player_hp = host.player.hp


func _locked_wild() -> WildlifeBody:
	var co = host.player.click_orders
	if co == null or not is_instance_valid(co.target):
		return null
	var t = co.target
	if t is WildlifeBody and (t as WildlifeBody).is_alive() and reg.has_species((t as WildlifeBody).species_id):
		return t
	return null


static func wild_key(b: WildlifeBody) -> String:
	return b.stable_loot_id if b.stable_loot_id != "" else "loot_%s_%s" % [b.species_id, b.name]


func _same_layer(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < 4.0


func _scan_tick(delta: float) -> void:
	var w := _locked_wild()
	if w != _lock_target:
		_lock_target = w
		_lock_ms = 0.0
		if w != null and comp().discover(w.species_id, "observed"):
			host.hud.show_toast("Observed: %s. Keep it locked to scan." % reg.display_name(w.species_id), 2.2)
	if w == null:
		return
	var pp: Vector3 = host.player.global_position
	var d := Vector2(w.global_position.x - pp.x, w.global_position.z - pp.z).length()
	if d > float(reg.tune("scan_range_m", 12.0)) or not _same_layer(pp, w.global_position) \
			or not line_of_sight(pp + Vector3.UP * 0.9, w.aim_center()):
		_lock_ms = 0.0
		return
	_lock_ms += delta * 1000.0
	var key := wild_key(w)
	if _lock_ms >= float(reg.tune("scan_lock_s", 1.4)) * 1000.0 and not _scan_done.has(key):
		_scan_done[key] = true
		var rose := comp().discover(w.species_id, "scanned")
		var card := comp().scan_card(w.species_id)
		var what := "can be captured" if bool(card.get("capturable", false)) else "cannot be captured"
		if bool(card.get("tameable", false)):
			what += ", tames with %s" % String(host._db.item(String(card.preferred_food)).get("name", card.preferred_food))
		host.hud.show_toast("%s %s: %s · %s" % ["Scanned" if rose else "Scan", String(card.name), String(card.get("temperament", "")), what], 3.0)
		host._autosave("scan_4l") if rose else null


# --- Capture / feed ------------------------------------------------------------------

func best_device(sid: String) -> String:
	var bag: Inventory = host.state.bag
	var aquatic: bool = bool(reg.species(sid).get("aquatic_only", false)) or host.player.diving
	if aquatic:
		return "aquatic_capture_module" if bag.count("aquatic_capture_module") > 0 else ""
	for dev in DEVICE_ORDER:
		if bag.count(dev) > 0:
			return dev
	return ""


## Estimated capture odds for the HUD ({} when nothing is locked).
func capture_preview() -> Dictionary:
	var w := _locked_wild()
	if w == null:
		return {}
	var dev := best_device(w.species_id)
	var est := comp().capture_chance(w.species_id, dev if dev != "" else "capture_capsule_basic", w.hp, w.max_hp, wild_key(w), host.player.diving)
	return {"body": w, "device": dev, "chance": float(est.chance), "ok": bool(est.ok) and dev != "", "reason": String(est.reason) if dev != "" or not bool(est.ok) else "No capture device in your bag"}


func try_capture() -> Dictionary:
	var w := _locked_wild()
	if w == null:
		last_capture = "nothing locked"
		return {"ok": false, "reason": "Lock a creature first (RMB)"}
	var pp: Vector3 = host.player.global_position
	if not _same_layer(pp, w.global_position):
		return _say({"ok": false, "reason": "It is on another level"})
	var d := Vector2(w.global_position.x - pp.x, w.global_position.z - pp.z).length()
	if d > float(reg.tune("capture_range_m", 9.0)):
		return _say({"ok": false, "reason": "Too far to capture (%.0f m)" % d})
	if not line_of_sight(pp + Vector3.UP * 0.9, w.aim_center()):
		return _say({"ok": false, "reason": "No clear line to it"})
	var dev := best_device(w.species_id)
	if dev == "":
		return _say({"ok": false, "reason": "No suitable capture device (craft one at the workbench, O)"})
	var key := wild_key(w)
	var r := comp().attempt_capture(key, w.species_id, dev, w.hp, w.max_hp, host.state.bag, _layer_now(), host.player.diving, int(host.state.game_time_ms))
	if not bool(r.ok):
		return _say({"ok": false, "reason": String(r.reason)})
	last_capture = "captured" if bool(r.captured) else "broke free"
	_capsule_fx(w.aim_center(), bool(r.captured))
	if bool(r.captured):
		captures += 1
		host.state.res4j.register_capture(key, w.species_id, w.global_position)
		w.hp = 0
		w.collision_layer = 0
		w.hide()
		host.player.click_orders.cancel()
		var inst := comp().find(String(r.uid))
		host.hud.show_toast("Captured %s! (%d%% chance) · [H] Companions" % [String(inst.nickname), int(float(r.chance) * 100.0)], 3.2)
		host._autosave("capture_4l")
	else:
		host.hud.show_toast("%s broke free (%d%% chance). It is wary for a while." % [reg.display_name(w.species_id), int(float(r.chance) * 100.0)], 2.8)
		host._autosave("capture_4l_fail")
	return r


func _say(r: Dictionary) -> Dictionary:
	last_capture = String(r.get("reason", ""))
	host.hud.show_toast(String(r.reason), 2.4)
	return r


func _capsule_fx(at: Vector3, ok: bool) -> void:
	var col := Color(0.4, 1.0, 0.6, 0.9) if ok else Color(1.0, 0.5, 0.4, 0.9)
	ActionJuice.spawn_burst(host, at, col, 14, 2.4, 0.12, 0.4)


## E with no other E target: feed a locked tameable creature, or revive the
## downed companion beside you. Returns true when E was used.
func interact_fallback() -> bool:
	if try_revive():
		return true
	var w := _locked_wild()
	if w == null:
		return false
	return _feed_locked(w)


## E beside the downed companion revives it (before any other E target).
func try_revive() -> bool:
	var down := _downed_actor_uid()
	if down != "" and actor.global_position.distance_to(host.player.global_position) < 2.4:
		var dc := comp().find(down)
		comp().revive(down)
		# Back on its feet and straight back out with the explorer.
		comp().set_active(down, host.state.legacy_following(), _region_now())
		host.hud.show_toast("%s is back on its feet" % String(dc.nickname), 2.0)
		host._autosave("revive_4l")
		return true
	return false


func _feed_locked(w: WildlifeBody) -> bool:
	var s := reg.species(w.species_id)
	var pp: Vector3 = host.player.global_position
	if Vector2(w.global_position.x - pp.x, w.global_position.z - pp.z).length() > float(reg.tune("feed_range_m", 3.0)):
		return false
	if not bool(s.get("tameable", false)):
		host.hud.show_toast("%s will not take food: capture it instead ([Y])" % String(s.display_name), 2.4)
		return true
	var food := String(s.preferred_food)
	var r := comp().feed_wild(wild_key(w), w.species_id, food, host.state.bag, int(host.state.game_time_ms), _layer_now())
	if not bool(r.ok):
		host.hud.show_toast("%s (it likes %s)" % [String(r.reason), String(host._db.item(food).get("name", food))], 2.4)
		return true
	if bool(r.tamed):
		host.state.res4j.register_capture(wild_key(w), w.species_id, w.global_position)
		w.hp = 0
		w.collision_layer = 0
		w.hide()
		host.player.click_orders.cancel()
		host.hud.show_toast("%s trusts you and joins your companions! · [H]" % String(s.display_name), 3.2)
		host._autosave("tame_4l")
	else:
		host.hud.show_toast("%s eats the %s · trust %d/%d" % [String(s.display_name), String(host._db.item(food).get("name", food)),
			int(r.trust), int(s.get("tame_trust_needed", 30))], 2.2)
	return true


## The companion lying downed in the world (it stays there until revived or
## until it recovers at the ship / is lost on Hardcore).
func _downed_actor_uid() -> String:
	if actor == null or actor_uid == "":
		return ""
	return actor_uid if String(comp().find(actor_uid).get("active_status", "")) == CompanionState.STATUS_DOWNED else ""


# --- Nest interaction ------------------------------------------------------------------

func prompt_for(it: Interactable) -> String:
	if it.kind != "creature_nest":
		return ""
	var n := reg.nest(it.target_id)
	var count := comp().nest_eggs(it.target_id)
	if count <= 0:
		return "%s nest · empty (regrows)" % String(n.kind).capitalize()
	return "[E] Take a %s egg (%d left)" % [reg.display_name(String(n.species_id)), count]


func interact(it: Interactable) -> bool:
	if it.kind != "creature_nest":
		return false
	var r := comp().take_nest_egg(it.target_id)
	if not bool(r.ok):
		host.hud.show_toast(String(r.reason), 2.0)
		return true
	_refresh_nests()
	host.hud.show_toast("Took a %s egg · incubate it at the ship ([H] Companions)" % reg.display_name(String(r.egg.species_id)), 2.8)
	host._autosave("nest_4l")
	return true


func handle_input(pressed: Callable) -> void:
	if pressed.call(&"capture"):
		try_capture()


func cycle_mode() -> String:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]
	return mode


# --- Companion actor ----------------------------------------------------------------------

func _region_now() -> String:
	if region_override != "":
		return region_override
	return "underwater" if host.player.diving else host.state.companion_region()


func _actor_tick(delta: float) -> void:
	if actor == null:
		return
	var c := comp().find(actor_uid)
	if c.is_empty():
		return
	if String(c.active_status) == CompanionState.STATUS_DOWNED:
		actor.velocity = Vector3.ZERO
		actor_sprite.rotation_degrees.z = 80.0
		actor_label.text = "%s · DOWNED  [E] revive" % String(c.nickname)
		return
	if actor_uid != comp().active_uid:
		return
	actor_label.text = "%s Lv%d%s" % [String(c.nickname), int(c.level), "  · DOWNED (E)" if String(c.active_status) == CompanionState.STATUS_DOWNED else ""]
	var pp: Vector3 = host.player.global_position
	# Region gear check: wait in the last safe spot.
	var env := comp().env_check(actor_uid, _region_now())
	if not bool(env.ok):
		var reason := "needs " + ", ".join(env.missing_names)
		if _warned_region != _region_now():
			_warned_region = _region_now()
			host.hud.show_toast("%s waits here: %s" % [String(c.nickname), reason], 3.2)
		waiting_reason = reason
		actor.visible = actor.global_position.distance_to(pp) < 40.0 and _same_layer(actor.global_position, pp)
		return
	waiting_reason = ""
	_warned_region = ""
	actor.visible = true
	# Different layer / far away / fell: come back to the explorer.
	if not _same_layer(actor.global_position, pp) or actor.global_position.distance_to(pp) > 18.0 or actor.global_position.y < pp.y - 6.0:
		_teleport_near_player()
	actor_sprite.rotation_degrees.z = 0.0
	last_safe = actor.global_position
	# Defensive trigger: the explorer was hurt.
	if host.player.hp < _last_player_hp:
		_defend_left = 6.0
	_choose_target(pp)
	var goal := pp
	var stop_at := 2.0
	if mode == "stay":
		goal = actor.global_position
	elif engaged != null:
		goal = engaged.global_position
		stop_at = float(reg.species(String(c.species_id)).get("attack_range", 2.0)) * 0.85
	_move_toward(goal, stop_at, delta, c)
	if engaged != null:
		_attack_tick(c)
	_hostile_contact(c)


func _valid_enemy(n) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Node3D):
		return false
	if n is WildlifeBody:
		return (n as WildlifeBody).is_alive()
	if n.has_method("apply_shot") and n.has_method("is_engaged"):
		return n.visible and float(n.get("hp")) > 0.0 if n.get("hp") != null else n.visible
	return false


func _choose_target(pp: Vector3) -> void:
	if mode in ["passive", "stay"]:
		engaged = null
		return
	if engaged != null and not _valid_enemy(engaged):
		engaged = null
	var locked = host.player.click_orders.target if host.player.click_orders else null
	if mode == "assist" and _valid_enemy(locked) and _same_layer(pp, locked.global_position) \
			and Vector2(locked.global_position.x - pp.x, locked.global_position.z - pp.z).length() < 14.0:
		# A docile creature you only locked to scan or capture is left alone
		# until you shoot it; hostile ones and bosses are fair game at once.
		if not (locked is WildlifeBody) or _hostile_species((locked as WildlifeBody).species_id) \
				or (locked as WildlifeBody).hp < (locked as WildlifeBody).max_hp:
			engaged = locked
		elif engaged == locked:
			engaged = null
		return
	if _defend_left > 0.0 and engaged == null:
		var best: Node3D = null
		var bd := 8.0
		for n in get_tree().get_nodes_in_group("enemy"):
			if n is WildlifeBody and _valid_enemy(n) and _same_layer(pp, n.global_position):
				var d: float = n.global_position.distance_to(pp)
				if d < bd:
					bd = d
					best = n
		engaged = best
	elif _defend_left <= 0.0 and mode == "defensive":
		engaged = null


func _hostile_species(sid: String) -> bool:
	return String(reg.species(sid).get("temperament", "docile")) in ["hostile", "territorial"]


func _move_toward(goal: Vector3, stop_at: float, delta: float, c: Dictionary) -> void:
	var p := actor.global_position
	var to := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
	var spd := maxf(comp().speed(c), 4.6)
	var vel := Vector3.ZERO
	if to.length() > stop_at:
		var dir := to.normalized()
		if _sidestep > 0.0:
			_sidestep -= delta
			dir = Vector3(-dir.z, 0, dir.x)
		vel = dir * spd * (1.3 if to.length() > 6.0 else 1.0)
	actor.velocity.x = vel.x
	actor.velocity.z = vel.z
	actor.velocity.y = -0.5 if actor.is_on_floor() else maxf(actor.velocity.y - 24.0 * delta, -20.0)
	actor.move_and_slide()
	# Stuck on an obstacle: step sideways, then come back to the explorer.
	var moved := actor.global_position.distance_to(_last_pos)
	_last_pos = actor.global_position
	if vel.length() > 0.5 and moved < 0.01:
		_stuck_t += delta
		if _stuck_t > 0.5 and _sidestep <= 0.0:
			_sidestep = 0.6
		if _stuck_t > 2.0:
			_stuck_t = 0.0
			_teleport_near_player()
	else:
		_stuck_t = 0.0
	if vel.length() > 0.1 and actor_sprite.texture != null:
		actor_sprite.flip_h = vel.x < 0.0


func _attack_tick(c: Dictionary) -> void:
	if engaged == null or _atk_cd > 0.0:
		return
	var s := reg.species(String(c.species_id))
	var rng := float(s.get("attack_range", 2.0))
	var tgt_pos: Vector3 = engaged.aim_center() if engaged.has_method("aim_center") else engaged.global_position
	var flat := Vector2(tgt_pos.x - actor.global_position.x, tgt_pos.z - actor.global_position.z).length()
	if flat > rng + 0.6 or not _same_layer(actor.global_position, tgt_pos):
		return
	if not line_of_sight(actor.global_position + Vector3.UP * 0.6, tgt_pos):
		return
	_atk_cd = float(s.get("attack_cooldown", 1.5))
	var dmg := comp().attack(c)
	var skill = s.get("skill")
	if skill is Dictionary and _skill_cd <= 0.0 and String(skill.kind) in ["damage", "heal", "guard", "support", "control"] \
			and comp().use_stamina(actor_uid):
		_skill_cd = float(skill.cooldown)
		skill_uses += 1
		match String(skill.kind):
			"damage", "control":
				dmg += int(skill.power)
			"heal":
				host.player.hp = mini(host.player.max_hp, host.player.hp + 1)
				host.player.health_changed.emit(host.player.hp, host.player.max_hp)
		_popup(String(skill.name) + "!", Color(1.0, 0.85, 0.4))
	var key := wild_key(engaged) if engaged is WildlifeBody else String(engaged.name)
	engaged.apply_shot(dmg, {"source": "companion", "companion": actor_uid})
	hits += 1
	var xp: Dictionary = reg.tune("xp", {})
	comp().add_xp(actor_uid, int(xp.get("assist_hit", 4)), "hit:" + key)
	if not _valid_enemy(engaged):
		kills += 1
		comp().add_xp(actor_uid, int(xp.get("assist_kill", 25)), "kill:" + key)
		comp().add_bond(actor_uid, int((reg.tune("bond", {}) as Dictionary).get("combat_kill", 3)))
		engaged = null


## Hostile creatures right next to the companion hurt it.
func _hostile_contact(c: Dictionary) -> void:
	if _hurt_cd > 0.0:
		return
	for n in get_tree().get_nodes_in_group("enemy"):
		if not (n is WildlifeBody) or not (n as WildlifeBody).is_alive() or not _hostile_species((n as WildlifeBody).species_id):
			continue
		if (n as WildlifeBody).global_position.distance_to(actor.global_position) < 1.4:
			_hurt_cd = 1.6
			var dmg := int(reg.species((n as WildlifeBody).species_id).get("base_attack", 1))
			var r := comp().damage(actor_uid, dmg)
			hits_taken += 1
			_popup("-%d" % dmg, Color(1.0, 0.45, 0.4))
			if r == "downed":
				host.hud.show_toast("%s is downed! Stand beside it and press E to revive" % String(c.nickname), 3.0)
			return


func _popup(text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 30
	l.outline_size = 8
	l.pixel_size = 0.005
	l.no_depth_test = true
	l.modulate = col
	host.add_child(l)
	l.global_position = actor.global_position + Vector3.UP * 1.6
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.7, 0.6)
	tw.tween_callback(l.queue_free)


# --- HUD -----------------------------------------------------------------------------------

func _update_hud() -> void:
	var parts := PackedStringArray()
	var cp := capture_preview()
	if not cp.is_empty():
		var w: WildlifeBody = cp.body
		var card := comp().scan_card(w.species_id)
		var label := String(card.name) + " · " + comp().discovery_of(w.species_id).to_upper()
		if bool(cp.ok):
			label += " · [Y] capture ~%d%%" % int(float(cp.chance) * 100.0)
		elif String(cp.reason) != "":
			label += " · " + String(cp.reason)
		var s := reg.species(w.species_id)
		if bool(s.get("tameable", false)):
			label += " · [E] feed (trust %d/%d)" % [int(comp().trust.get(wild_key(w), 0)), int(s.get("tame_trust_needed", 30))]
		parts.append(label)
	if _downed_actor_uid() != "":
		parts.append("%s is DOWNED · stand beside it and press [E]" % String(comp().find(actor_uid).nickname))
	var c := comp().active()
	if not c.is_empty():
		var line := "%s Lv%d HP %d/%d · food %d · stamina %d · %s" % [String(c.nickname), int(c.level), int(c.health),
			comp().max_health(c), int(c.hunger), int(c.stamina), mode.to_upper()]
		if waiting_reason != "":
			line += " · WAITING: " + waiting_reason
		parts.append(line)
	hud_line.text = "   |   ".join(parts)
	hud_line.visible = not parts.is_empty()


func debug() -> Dictionary:
	var c := comp().active()
	return {"active": comp().active_uid, "actor": actor != null, "actor_pos": [snappedf(actor.global_position.x, 0.01), snappedf(actor.global_position.y, 0.01), snappedf(actor.global_position.z, 0.01)] if actor else null,
		"mode": mode, "engaged": engaged != null, "kills": kills, "hits": hits, "hits_taken": hits_taken, "skill_uses": skill_uses,
		"captures": captures, "last_capture": last_capture, "waiting": waiting_reason, "roster": comp().roster.size(), "capacity": comp().capacity(),
		"nests": nest_nodes.keys(), "hud": hud_line.text if hud_line.visible else "", "status": String(c.get("active_status", "")),
		"discovery": comp().discovery.duplicate(), "eggs": comp().eggs.size(), "wild": _nearest_wild_debug(),
		"actor_dist": snappedf(actor.global_position.distance_to(host.player.global_position), 0.01) if actor else -1.0}


## Web QA: the nearest living registry creature on this level (screen point for a real RMB).
func _nearest_wild_debug() -> Dictionary:
	var pp: Vector3 = host.player.global_position
	var best: WildlifeBody = null
	var bd := 16.0
	for n in get_tree().get_nodes_in_group("enemy"):
		if n is WildlifeBody and (n as WildlifeBody).is_alive() and reg.has_species((n as WildlifeBody).species_id) \
				and _same_layer(pp, (n as WildlifeBody).global_position):
			var d := (n as WildlifeBody).global_position.distance_to(pp)
			if d < bd:
				bd = d
				best = n
	if best == null:
		return {}
	var cam: Camera3D = host.camera_rig.camera
	var sp := cam.unproject_position(best.aim_center())
	return {"name": String(best.name), "species": best.species_id, "dist": snappedf(bd, 0.01), "hp": best.hp,
		"screen": [snappedf(sp.x, 0.1), snappedf(sp.y, 0.1)], "key": wild_key(best)}


# --- Companion UI actions (Phase4JUI "companions" tab calls these) ---------------------------

func at_ship() -> bool:
	return on_forest() and host.state.location == "ship"


## One entry point for every roster/incubator/evolution/breeding button.
## Returns "" on success or the reason shown to the player.
func ui_action(action: String, uid := "", arg: Variant = null) -> String:
	var cs := comp()
	var bag: Inventory = host.state.bag
	var err := ""
	match action:
		"summon":
			err = cs.set_active(uid, host.state.legacy_following(), _region_now())
			if err == "":
				_rebuild_actor(true)
		"recall":
			err = cs.recall(uid)
		"store":
			err = cs.to_storage(uid)
		"rest":
			err = cs.recall(uid)
		"work":
			err = cs.assign_role(uid, String(arg))
		"feed":
			var food := String(arg) if arg != null else String(reg.species(String(cs.find(uid).get("species_id", ""))).get("preferred_food", ""))
			var r := cs.feed_companion(uid, food, bag)
			err = "" if bool(r.ok) else String(r.reason)
		"rename":
			err = cs.rename(uid, String(arg))
		"equip":
			err = cs.equip_gear(uid, String(arg), bag)
		"unequip":
			err = cs.unequip_gear(uid, bag)
		"evolve":
			err = cs.evolve(uid, bag, at_ship())
		"revive":
			err = cs.revive(uid)
		"mode":
			mode = String(arg) if MODES.has(String(arg)) else cycle_mode()
		"insert_egg":
			err = "Incubate eggs at the ship" if not at_ship() else cs.insert_egg(String(arg))
		"energy":
			err = "Charge the incubator at the ship" if not at_ship() else cs.add_incubator_energy(bag)
		"hatch":
			if not at_ship():
				err = "Hatch eggs at the ship"
			else:
				var hr := cs.claim_hatch(int(arg), int(host.state.game_time_ms))
				err = "" if bool(hr.ok) else String(hr.reason)
		"module":
			err = cs.install_incubator_module(String(arg), bag)
		"roster_module":
			err = cs.add_roster_module(bag)
		"habitat":
			err = cs.install_breeding_habitat(bag)
		"breed":
			err = cs.start_breeding(uid, String(arg), bag, at_ship())
		"cancel_breed":
			err = cs.cancel_breeding()
		_:
			err = "Unknown action"
	if err == "":
		host._autosave("comp_" + action)
	return err
