class_name Phase2AController
extends Node3D
## Phase 2A in the forest scene. Rules live in Phase2AState (state.p2); this
## node renders them and turns input into rule calls:
##   Brood Mother boss at the west nest (reuses the bug scene, bigger collider)
##   nest loot pickup (egg or shard), incubator on the ship (E / C),
##   Emberling (EmberPet) follow/rest at the incubator, Ember burn (X) on
##   thorn patches, Critical countdown + revive (E), Emberling stasis Pod.
## Called from ForestLanding: setup, apply_world, tick, interact, prompt_for,
## handle_input, before_player_death, debug.

const ENEMY_SCENE := preload("res://scenes/actors/prototype_enemy.tscn")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")
const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")

var host   # ForestLanding
var boss: PrototypeEnemy
var ember: EmberPet
var drop_point: Interactable
var ember_pod: FieldMarker
var nest: Node3D
var incubator: Node3D
var hud_line: Label
var critical_label: Label
var boss_ai := true
var brood_withdrawn := false   # 4W-05B arena ownership (transient, never saved)
var _brood_layer := 4
var _withdrawn_ref: PrototypeEnemy = null

var _boss_lunge_hit_pet := false
var _boss_down_left := 0.0
var _boss_telegraph_t := 0.0


func setup(p_host) -> void:
	host = p_host
	nest = host.get_node("Level/Nest")
	incubator = host.get_node("Level/Ship/Incubator")
	ember = EmberPet.new()
	ember.name = "Emberling"
	host.add_child(ember)
	ember.setup(host.player, incubator.get_node("EmberBed"))
	# HUD additions (anchored; readable at 1280x720 and small windows).
	var root: Control = host.hud.get_node("Root")
	hud_line = Label.new()
	hud_line.name = "Phase2ALine"
	hud_line.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud_line.offset_left = 12
	hud_line.offset_top = -62
	hud_line.offset_right = 760
	hud_line.offset_bottom = -36
	hud_line.add_theme_font_size_override("font_size", 14)
	hud_line.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))
	hud_line.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_line.add_theme_constant_override("outline_size", 5)
	root.add_child(hud_line)
	critical_label = Label.new()
	critical_label.name = "CriticalWarning"
	critical_label.set_anchors_preset(Control.PRESET_CENTER)
	critical_label.offset_left = -320
	critical_label.offset_right = 320
	critical_label.offset_top = -150
	critical_label.offset_bottom = -110
	critical_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	critical_label.add_theme_font_size_override("font_size", 24)
	critical_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	critical_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	critical_label.add_theme_constant_override("outline_size", 8)
	critical_label.visible = false
	root.add_child(critical_label)


func p2() -> Phase2AState:
	return host.state.p2


# --- World sync ------------------------------------------------------------------

## Make the scene match state.p2 (boot, load, new game, death).
func apply_world() -> void:
	if not p2().event.is_connected(_on_event):
		p2().event.connect(_on_event)
	_sync_boss(true)
	_sync_drop()
	_sync_thorns()
	_sync_ember(true)
	_sync_ember_pod()


func _sync_boss(force := false) -> void:
	var alive: bool = p2().nest.boss_alive and not host.state.habitat.enabled
	if alive:
		if boss == null or not is_instance_valid(boss):
			boss = ENEMY_SCENE.instantiate() as PrototypeEnemy
			boss.name = "BroodMother"
			boss.max_hp = int(p2().cfg("boss.max_hp", 14))
			boss.lunge_damage = int(p2().cfg("boss.lunge_damage", 2))
			boss.windup_range = float(p2().cfg("boss.windup_range", 4.2))
			boss.walk_speed = 1.1
			boss.tint = Color(1.0, 0.55, 0.35)
			host.add_child(boss)
			# Bigger body: a new shape, never a scaled collider.
			var cs := boss.get_node("CollisionShape3D") as CollisionShape3D
			var shape := CylinderShape3D.new()
			shape.radius = 1.0
			shape.height = 1.9
			cs.shape = shape
			cs.position.y = 0.95
			(boss.get_node("Visual") as Node3D).scale = Vector3(1.8, 1.8, 1.8)
			boss.setup(host.player, host.camera_rig.camera)
			boss.downed.connect(_on_boss_downed)
			boss.lunge_started.connect(func() -> void: _boss_lunge_hit_pet = false)
			force = true
		if force:
			var c := (nest.get_node("BossSpawn") as Node3D).global_position
			var pts: Array[Vector3] = [c, c + Vector3(1.6, 0, 0.8), c + Vector3(-1.6, 0, 0.8)]
			boss.reset_at(c, pts)
		boss.ai_enabled = boss_ai and host.enemy.ai_enabled
		_boss_down_left = 0.0
	elif boss != null and is_instance_valid(boss) and (force or boss.state != PrototypeEnemy.State.DOWN):
		boss.queue_free()
		boss = null


func _sync_drop() -> void:
	var d = p2().ground_drop
	if d == null:
		if drop_point and is_instance_valid(drop_point):
			drop_point.queue_free()
		drop_point = null
		return
	if drop_point == null or not is_instance_valid(drop_point):
		drop_point = Interactable.new()
		drop_point.name = "NestDrop"
		drop_point.kind = "nest_drop"
		drop_point.target_id = "nest_drop"
		drop_point.range_m = 1.8
		host.field_markers.add_child(drop_point)
		var vis := Node3D.new()
		vis.name = "Visual"
		drop_point.add_child(vis)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mi.mesh = sm
		mi.material_override = mat
		vis.add_child(mi)
		var l := OmniLight3D.new()
		l.omni_range = 3.0
		l.light_energy = 1.4
		l.position.y = 0.6
		vis.add_child(l)
	var egg: bool = d.item_id == Phase2AState.EGG_ID
	var vis_node := drop_point.get_node("Visual")
	var mesh_i := vis_node.get_child(0) as MeshInstance3D
	var sphere := mesh_i.mesh as SphereMesh
	sphere.radius = 0.28 if egg else 0.14
	sphere.height = 0.75 if egg else 0.28
	mesh_i.position.y = 0.38 if egg else 0.16
	var m := mesh_i.material_override as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.6, 0.3) if egg else Color(1.0, 0.8, 0.5)
	m.emission = Color(1.0, 0.45, 0.15)
	m.emission_energy_multiplier = 1.2
	(vis_node.get_child(1) as OmniLight3D).light_color = Color(1.0, 0.55, 0.25)
	drop_point.prompt = "Pick up %s" % host._db.item(String(d.item_id)).get("name", "loot")
	drop_point.global_position = d.position


func _sync_thorns() -> void:
	for id in p2().cfg("thorn_ids", []):
		var patch := host.get_node_or_null("Level/Detour/%s" % id) as ThornPatch
		if patch == null:
			continue
		var burned: bool = p2().cleared_thorns.has(id)
		patch.visible = not burned
		if burned and patch.is_in_group("thorns"):
			patch.remove_from_group("thorns")
		elif not burned and not patch.is_in_group("thorns"):
			patch.add_to_group("thorns")


func _sync_ember(snap := false) -> void:
	var e := p2().ember()
	if e.is_empty():
		ember.set_status("none", null, snap)
		return
	ember.set_trait(String(p2().traits.get(e.instance_id, "ember_red")))
	ember.set_status(String(e.status), p2().incident_position(), snap)


func _sync_ember_pod() -> void:
	var in_pod := p2().ember_status() == Phase2AState.STATUS_IN_POD
	if in_pod:
		if ember_pod == null or not is_instance_valid(ember_pod):
			ember_pod = FieldMarker.new()
			ember_pod.name = "EmberPod"
			ember_pod.kind = "ember_pod"
			ember_pod.target_id = "ember_pod"
			ember_pod.asset_key = "ship/stasis_pod"
			ember_pod.light_color = Color(1.0, 0.55, 0.25)
			ember_pod.prompt = "Open stasis pod (Emberling)"
			host.field_markers.add_child(ember_pod)
		ember_pod.global_position = p2().incident_position()
		ember_pod.set_text("POD · EMBERLING")
	elif ember_pod != null and is_instance_valid(ember_pod):
		ember_pod.queue_free()
		ember_pod = null


# --- Per frame -------------------------------------------------------------------

## 4W-05B arena ownership: true while the Brood Mother is alive and present in the nest (not withdrawn).
func brood_holds_nest() -> bool:
	return boss != null and is_instance_valid(boss) and p2().nest.boss_alive and boss.hp > 0 and not brood_withdrawn


## 4W-05B: while Vespara's encounter runs in the nest clearing, the Brood Mother withdraws into the nest (hidden, no collision,
## not processed: it cannot attack, be targeted or be hit). It returns unchanged (same HP, nothing granted) the moment the
## Vespara encounter ends (reset, explorer leaves or dies, defeat). Nothing is saved: a reload starts with the Brood Mother in place.
func _sync_brood_ownership() -> void:
	if boss == null or not is_instance_valid(boss):
		brood_withdrawn = false
		_withdrawn_ref = null
		return
	if brood_withdrawn and _withdrawn_ref != boss:
		brood_withdrawn = false   # a new Brood Mother node (world rebuilt / trip respawn) starts in place
	var gc = host.guardian_ctl if "guardian_ctl" in host else null
	var vesp: GuardianBoss = null
	if gc != null and gc.bosses.has("vespara") and is_instance_valid(gc.bosses["vespara"]):
		vesp = gc.bosses["vespara"]
	var want: bool = vesp != null and (vesp.is_engaged() or vesp.boss_state == GuardianBoss.BossState.RESETTING) and p2().nest.boss_alive
	if want == brood_withdrawn:
		return
	brood_withdrawn = want
	_withdrawn_ref = boss if want else null
	if want:
		_brood_layer = boss.collision_layer
		boss.collision_layer = 0
		boss.visible = false
		boss.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		boss.process_mode = Node.PROCESS_MODE_INHERIT
		boss.visible = true
		if boss.hp > 0:
			boss.collision_layer = _brood_layer if _brood_layer != 0 else 4


func tick(delta: float, events: Dictionary) -> void:
	_sync_brood_ownership()
	if events.get("hatch_ready", false):
		host.hud.show_toast("Incubator: the egg hatched! Claim it (E)", 3.0)
		_autosave("hatch_ready")
	var lost := String(events.get("critical_expired", ""))
	if lost != "":
		_announce_lost(lost, "timeout")
	if boss and is_instance_valid(boss) and boss.can_process():
		boss.ai_enabled = boss_ai and host.enemy.ai_enabled and p2().nest.boss_alive
		_tick_boss_vs_pet()
		if boss.state == PrototypeEnemy.State.WINDUP:
			_boss_telegraph_t += delta
			if _boss_telegraph_t >= 0.16:
				_boss_telegraph_t = 0.0
				ActionJuiceScript.spawn_burst(host, boss.global_position + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.22, 0.38, 0.85), 8, 2.5, 0.14, 0.28)
		else:
			_boss_telegraph_t = 0.0
		if boss.state == PrototypeEnemy.State.DOWN:
			_boss_down_left += delta
			if _boss_down_left > 2.5 and not p2().nest.boss_alive:
				boss.queue_free()
				boss = null
	if ember.status != p2().ember_status() or (p2().ember_status() == "critical" and ember.incident_position == null):
		_sync_ember(p2().ember_status() != "following")
	if p2().ember_status() == Phase2AState.STATUS_CRITICAL:
		var left := float(p2().ember().incident.remaining_ms) / 1000.0
		ember.set_countdown(left)
		critical_label.text = "EMBERLING DOWN · reach it in %ds (E)" % int(ceil(left))
		critical_label.visible = true
	else:
		critical_label.visible = false
	hud_line.text = _hud_text()


func _tick_boss_vs_pet() -> void:
	if not p2().ember_following() or boss.state != PrototypeEnemy.State.LUNGE or _boss_lunge_hit_pet:
		return
	var d := Vector2(boss.global_position.x - ember.global_position.x, boss.global_position.z - ember.global_position.z).length()
	if d <= boss.lunge_hit_radius + 0.8:
		_boss_lunge_hit_pet = true
		var went_down := p2().damage_ember(boss.lunge_damage, host._ground_point(ember.global_position))
		if went_down:
			ember.on_hit()
			_sync_ember(true)
			host.hud.show_toast("Emberling is down! Get to it within %ds" % int(p2().cfg("critical.duration_ms", 25000) / 1000), 3.0)
			_autosave("critical")
		else:
			ember.on_hit()
			host.hud.show_toast("Emberling hit (%d HP)" % int(p2().ember().hp), 1.5)


func _hud_text() -> String:
	var parts := PackedStringArray()
	var e := p2().ember()
	if not e.is_empty():
		var lvl := int(e.level)
		var next := p2().level_floor_xp(lvl + 1)
		var xp_txt := "XP %d/%d" % [int(e.xp), next] if lvl < 2 else "XP %d (max)" % int(e.xp)
		var cd := p2().skill_cooldown_ms
		parts.append("Emberling Lv%d · %s · HP %d · %s · Ember burn [X] %s" % [lvl, xp_txt, int(e.hp),
			String(e.status).to_upper(), "ready" if cd <= 0.0 else "%ds" % int(ceil(cd / 1000.0))])
	match p2().incubator_state():
		"hatching":
			parts.append("Incubator %ds" % int(ceil(float(p2().incubator.remaining_ms) / 1000.0)))
		"ready":
			parts.append("Incubator: READY")
	if host.state.bag.count(Phase2AState.SHARD_ID) + host.state.locker.count(Phase2AState.SHARD_ID) > 0:
		parts.append("Shards %d/3" % (host.state.bag.count(Phase2AState.SHARD_ID) + host.state.locker.count(Phase2AState.SHARD_ID)))
	if p2().difficulty == "hardcore":
		parts.append("HARDCORE")
	return "   ".join(parts)


# --- Input -------------------------------------------------------------------------

func handle_input(pressed: Callable) -> void:
	if pressed.call(&"pet_skill"):
		use_skill()


func use_skill() -> void:
	var target := ""
	var best := INF
	if p2().ember_following():
		for id in p2().cfg("thorn_ids", []):
			if p2().cleared_thorns.has(id):
				continue
			var patch := host.get_node_or_null("Level/Detour/%s" % id) as ThornPatch
			if patch == null or not patch.can_process():
				continue
			var d := _distance_to_patch(patch, ember.global_position)
			if d <= p2().skill_range() and d < best:
				best = d
				target = id
	var err := p2().use_skill(target)
	if err != "":
		host.hud.show_toast(err, 1.5)
		return
	var patch := host.get_node("Level/Detour/%s" % target) as ThornPatch
	ember.flare()
	ActionJuice.spawn_burst(host, patch.global_position + Vector3.UP * 0.4, Color(1.0, 0.5, 0.15, 0.9), 18, 3.0, 0.16, 0.5)
	SfxSynthScript.play_tone(host, &"ore_hit")
	_sync_thorns()
	host.hud.show_toast("Ember burn cleared the thorns for good (+%d XP)" % int(p2().cfg("pet.xp_skill_use", 10)), 2.0)
	_autosave("skill")


static func _distance_to_patch(patch: ThornPatch, from: Vector3) -> float:
	var l := patch.global_transform.affine_inverse() * from
	var nearest := Vector3(clampf(l.x, -patch.size.x * 0.5, patch.size.x * 0.5), 0.0,
		clampf(l.z, -patch.size.z * 0.5, patch.size.z * 0.5))
	var w := patch.global_transform * nearest
	return Vector2(w.x - from.x, w.z - from.z).length()


func prompt_for(it: Interactable) -> String:
	match it.kind:
		"nest_drop":
			return "[E] %s" % it.prompt
		"ember_revive":
			return "[E] Revive Emberling (%ds left)" % int(ceil(float(p2().ember().incident.remaining_ms) / 1000.0))
		"ember_pod":
			return "[E] Open stasis pod (Emberling)"
		"incubator":
			return _incubator_prompt()
	return ""


func _incubator_prompt() -> String:
	var bag: Inventory = host.state.bag
	match p2().incubator_state():
		"ready":
			return "[E] Claim the hatchling"
		"hatching":
			var t := "Hatching %ds" % int(ceil(float(p2().incubator.remaining_ms) / 1000.0))
			if not p2().incubator.boosted:
				t += "   [C] Boost (1 battery cell)"
			if p2().has_ember() and p2().ember_status() in ["ship", "following"]:
				t += "   [E] Emberling: %s" % ("REST" if p2().ember_following() else "FOLLOW")
			return t
	if bag.count(Phase2AState.EGG_ID) > 0:
		return "[E] Place the Ember egg"
	var shards: int = bag.count(Phase2AState.SHARD_ID) + host.state.locker.count(Phase2AState.SHARD_ID)
	var craft := "   [C] Craft egg (3 shards)" if shards >= 3 else ""
	if p2().has_ember() and p2().ember_status() in ["ship", "following"]:
		return "[E] Emberling: %s%s" % ["REST" if p2().ember_following() else "FOLLOW", craft]
	return "Incubator: bring an egg from the brood nest%s" % craft


## Returns true when the interactable was a Phase 2A one.
func interact(it: Interactable) -> bool:
	match it.kind:
		"nest_drop":
			var item_id := String(p2().ground_drop.item_id) if p2().ground_drop != null else ""
			var err := p2().pickup_drop()
			if err != "":
				host.hud.show_toast(err, 1.5)
			else:
				host._play_recover_pose()
				SfxSynthScript.play_tone(host, &"deposit")
				host.hud.show_toast("Picked up %s" % host._db.item(item_id).get("name", item_id), 2.0)
				_sync_drop()
				_autosave("pickup")
		"incubator":
			_incubator_e()
		"ember_revive":
			if p2().revive_ember():
				host._play_recover_pose()
				_sync_ember(true)
				host.hud.show_toast("Emberling is back on its feet (%d HP)" % int(p2().ember().hp), 2.0)
				_autosave("revive")
		"ember_pod":
			if p2().release_ember_pod():
				host._play_recover_pose()
				if ember_pod:
					ember_pod.play_recover()
				_sync_ember_pod()
				_sync_ember(true)
				host.hud.show_toast("Emberling is back and following you", 2.0)
				_autosave("ember_pod")
		_:
			return false
	return true


func _incubator_e() -> void:
	match p2().incubator_state():
		"ready":
			var r := p2().claim_hatch()
			if r.result == "new_pet":
				_sync_ember(true)
				SfxSynthScript.play_tone(host, &"lumen_chime")
				host.hud.show_toast("An Emberling hatched! E here sends it out with you; X uses Ember burn on thorns.", 5.0)
			elif r.result == "xp":
				host.hud.show_toast("The hatchling joined Emberling's flame (+%d XP)" % int(p2().cfg("pet.xp_extra_hatch", 40)), 3.0)
			_autosave("claim")
			return
		"empty":
			if host.state.bag.count(Phase2AState.EGG_ID) > 0:
				var err := p2().insert_egg()
				host.hud.show_toast("Egg placed: hatching in %ds" % int(float(p2().incubator.remaining_ms) / 1000.0) if err == "" else err, 3.0)
				if err == "":
					_autosave("egg_in")
				return
	if p2().has_ember():
		var want := not p2().ember_following()
		var err := p2().set_ember_follow(want, host.state.location == "ship", host.state.pet_status == GameState1B.STATUS_FOLLOWING)
		if err != "":
			host.hud.show_toast(err, 3.0)
		else:
			_sync_ember(true)
			host.hud.show_toast("Emberling: %s" % ("FOLLOW. X burns thorns near it." if want else "resting on the ship"), 2.5)
			_autosave("ember_role")
	elif p2().incubator_state() == "hatching":
		host.hud.show_toast("Still hatching", 1.2)
	else:
		host.hud.show_toast("Bring an egg from the brood nest (west of the violet clearing)", 2.5)


## C at the incubator: boost the hatch with a cell, or craft an egg from shards.
func craft_at_incubator() -> bool:
	var use := incubator.get_node("Use") as Interactable
	if not use.can_use_from(host.player.global_position, host.player.aim_dir):
		return false
	var err := ""
	if p2().incubator_state() == "hatching" and not p2().incubator.boosted:
		err = p2().boost_incubator()
		host.hud.show_toast("Battery cell fed to the incubator: %ds left" % int(float(p2().incubator.remaining_ms) / 1000.0) if err == "" else err, 2.5)
	else:
		err = p2().craft_egg()
		host.hud.show_toast("Fused 3 shards into an Ember egg" if err == "" else err, 2.5)
	if err == "":
		_autosave("incubator_c")
	return true


# --- Boss, death, events ------------------------------------------------------------

func _on_boss_downed() -> void:
	var at := (nest.get_node("DropPoint") as Node3D).global_position
	var drop := p2().boss_defeated(at)
	if drop.is_empty():
		return
	_sync_drop()
	var egg: bool = drop.item_id == Phase2AState.EGG_ID
	host.hud.show_toast("Brood Mother defeated! It left %s" % ("an EMBER EGG" if egg else "an egg shard (no egg this time)"), 4.0)
	ActionJuice.spawn_burst(host, at + Vector3.UP * 0.5, Color(1.0, 0.55, 0.2, 0.9), 22, 3.4, 0.16, 0.6)
	_autosave("boss")


## Called by ForestLanding right before GameState1B.die().
func ember_ground() -> Vector3:
	return host.safe_pod_ground(host._ground_point(ember.global_position))


func after_player_death(result: Dictionary) -> String:
	_sync_ember(true)
	_sync_ember_pod()
	match String(result.get("ember", "")):
		"pod":
			return " Emberling waits in its own stasis pod."
		"recovered":
			return " Emberling was left down: it is back on the ship (-%d XP)." % int(p2().cfg("pet.xp_loss_standard", 10))
		"dead":
			return " Emberling was left down and is gone (Hardcore)."
	return ""


func _announce_lost(result: String, cause: String) -> void:
	_sync_ember(true)
	if result == "dead":
		host.hud.show_toast("Emberling was lost (Hardcore, %s)." % cause.replace("_", " "), 5.0)
	else:
		host.hud.show_toast("Emberling recovered to the ship (%s, -%d XP)." % [cause.replace("_", " "), int(p2().cfg("pet.xp_loss_standard", 10))], 5.0)
	_autosave("critical_lost")


func _on_event(kind: String, info: Dictionary) -> void:
	match kind:
		"boss_respawn":
			_sync_boss(true)
		"level_up":
			host.hud.show_toast("Emberling reached Lv%d: Ember burn reaches further and recharges faster" % int(info.level), 3.5)
		"pet_recovered", "pet_dead":
			if String(info.get("cause", "")) == "left_area":
				_announce_lost("recovered" if kind == "pet_recovered" else "dead", "left area")


func _autosave(reason: String) -> void:
	host._autosave(reason)


func debug() -> Dictionary:
	var cam: Camera3D = host.camera_rig.camera
	var e := p2().ember()
	var out := {
		"difficulty": p2().difficulty,
		"nest": p2().nest.duplicate(),
		"drop": p2().ground_drop.item_id if p2().ground_drop != null else "",
		"incubator": p2().incubator_state(),
		"incubator_ms": int(p2().incubator.remaining_ms),
		"ember": String(e.get("status", "")),
		"ember_level": int(e.get("level", 0)),
		"ember_xp": int(e.get("xp", 0)),
		"ember_hp": int(e.get("hp", 0)),
		"critical_ms": int(e.incident.remaining_ms) if e.get("incident") is Dictionary and e.incident.get("remaining_ms") != null else -1,
		"skill_cd_ms": int(p2().skill_cooldown_ms),
		"cleared_thorns": p2().cleared_thorns.duplicate(),
		"hatched_total": p2().hatched_total,
		"boss_hp": boss.hp if boss and is_instance_valid(boss) else 0,
		"boss_state": boss.state_name() if boss and is_instance_valid(boss) else "",
	}
	if boss and is_instance_valid(boss):
		out["boss_pos"] = host._vec(boss.global_position)
		out["boss_screen"] = host._v2(cam.unproject_position(boss.global_position + Vector3.UP * 1.0))
	if ember.visible:
		out["ember_pos"] = host._vec(ember.global_position)
	return out
