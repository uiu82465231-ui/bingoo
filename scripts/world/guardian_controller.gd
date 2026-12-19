class_name GuardianController
extends Node3D
## Phase 4G Guardian Manager owned by ForestLanding.
## Spawns/syncs all 3 Planet Guardians (Vespara, Kryolith, Neravoss) in their arenas,
## manages Crystal Abyss Oxygen Vent, unique Core reward pedestals, Drone scanning,
## and feeds active Boss HUD data.

const ActionJuiceScript := preload("res://scripts/forest/action_juice.gd")
const SfxSynthScript := preload("res://scripts/audio/sfx_synth.gd")

const ARENAS := {
	"vespara": {
		# 4W-01B: the arena is the carved nest clearing itself (x -14.4..-6.4); the old rect reached 4 m into the WestForest
		# blocker and the Guardian stood against that wall (home was (-14.5, 0, -10.2)). The home keeps 3.7 m from the Phase 2A
		# nest's drop point (-11.1, 0, -8.1), so the pedestal / altar never competes with the nest pickup for [E].
		"home": Vector3(-13.5, 0.0, -10.9),
		"rect": Rect2(-14.4, -12.4, 8.0, 6.6),
		"chunk": "",
		"underwater": false,
	},
	"kryolith": {
		"home": Vector3(53.0, 0.0, -10.5),
		"rect": Rect2(44.5, -16.5, 15.0, 11.0),
		"chunk": "CrystalHighlands",
		"underwater": false,
	},
	"neravoss": {
		"home": Vector3(54.0, 0.0, -72.0),
		"rect": Rect2(44.5, -80.5, 19.0, 15.0),
		"chunk": "CrystalAbyss",
		"underwater": true,
	},
}
const OXYGEN_VENT_POS := Vector3(48.0, 0.0, -68.5)

var host        # ForestLanding
var bosses: Dictionary = {}          # gid -> GuardianBoss
var pedestals: Dictionary = {}       # gid -> Interactable
var altars: Dictionary = {}          # gid -> Interactable (Phase 4R Resonance Altar for Rematches)
var active_boss: GuardianBoss = null
var _vent_bubble_t := 0.0
var _reef_recovery_t := 0.0
var _reef_fixture: Node3D
var _standard_arenas: Dictionary = {}
const STANDARD_COVER := {
	"vespara": [Vector3(-12.75, 0, -6.75), Vector3(-7.4, 0, -11.1)],
	"kryolith": [Vector3(47.8, 0, -14.6), Vector3(57.5, 0, -8.0)],
	"neravoss": [Vector3(47.6, 0, -41.9), Vector3(56.5, 0, -44.1)],
}
const STANDARD_ENTRY := {
	"vespara": Vector3(-6.15, 0, -7.9),
	"kryolith": Vector3(51.8, 0, -17.6),
	"neravoss": ExpeditionS15.REEF_VENT,
}
## Phase 4W-01B rematch confirmation (existing "press E again to confirm" convention, cf. the survey station):
## the altar charges for ALTAR_ARM_S after it appears (it replaces the pedestal on the same spot, so the claim press and a
## mashed E cannot reach it), the first E asks, a second E between CONFIRM_MIN_GAP_S and CONFIRM_WINDOW_S later starts the
## rematch. Walking away, opening the menu or waiting cancels; cancelling changes nothing (no state, no items).
const ALTAR_ARM_S := 1.5
const CONFIRM_MIN_GAP_S := 0.5
const CONFIRM_WINDOW_S := 6.0
const CONFIRM_CANCEL_DIST := 3.6
var _clock := 0.0
var _altar_born: Dictionary = {}    # gid -> _clock when the altar appeared
var confirm_gid := ""
var _confirm_at := 0.0


func setup(p_host) -> void:
	host = p_host


func on_forest() -> bool:
	return host.state.planet_id == Phase2BState.HOME


func apply_world() -> void:
	_clear_all()
	if not on_forest():
		return
	_sync_all()


func _clear_all() -> void:
	for gid in bosses.keys():
		if is_instance_valid(bosses[gid]):
			bosses[gid].queue_free()
	bosses.clear()
	for gid in pedestals.keys():
		if is_instance_valid(pedestals[gid]):
			pedestals[gid].queue_free()
	pedestals.clear()
	for gid in altars.keys():
		if is_instance_valid(altars[gid]):
			altars[gid].queue_free()
	altars.clear()
	for arena in _standard_arenas.values():
		if is_instance_valid(arena):
			arena.queue_free()
	_standard_arenas.clear()
	if is_instance_valid(_reef_fixture):
		_reef_fixture.queue_free()
		_reef_fixture = null
	active_boss = null
	confirm_gid = ""


func _chunk_loaded(chunk_name: String) -> bool:
	if chunk_name == "":
		return true
	return host.rover_ctl != null and host.rover_ctl.resident.has(chunk_name)


func arena_for(gid: String) -> Dictionary:
	if host.state.habitat.enabled and gid == "neravoss":
		return ExpeditionS15.TIDAL_ARENA
	return ARENAS[gid]


func _sync_all() -> void:
	if not on_forest():
		_clear_all()
		return
	var standard: bool = host.state.habitat.enabled
	var show_fixture := standard and _chunk_loaded("ShallowGlowReef")
	if show_fixture and not is_instance_valid(_reef_fixture):
		_reef_fixture = Node3D.new()
		_reef_fixture.position = ExpeditionS15.REEF_VENT + Vector3.LEFT * 1.6
		add_child(_reef_fixture)
		ExpeditionS15.geometry(_reef_fixture, "hex", Vector3.UP * 0.30, Vector3(1.0, 0.6, 1.0), Color("24394d"))
		ExpeditionS15.geometry(_reef_fixture, "ring", Vector3.UP * 0.68, Vector3(0.9, 0.5, 0.9), Color("59e9ff"), true)
	elif not show_fixture and is_instance_valid(_reef_fixture):
		_reef_fixture.queue_free()
		_reef_fixture = null
	for gid: String in GuardianState.GUARDIAN_IDS:
		var cfg := arena_for(gid)
		var loaded := _chunk_loaded(String(cfg.chunk))
		_sync_release_arena(gid, standard and loaded)
		var defeated: bool = host.state.guardians.is_defeated(gid)
		var claimed: bool = host.state.guardians.is_reward_claimed(gid)
		if standard:
			claimed = ExpeditionS15.ENCOUNTERS[gid].part in host.state.habitat.claimed_parts
		var g4r: GuardianProgression4R = host.state.guardian4r if host.state else null
		var rematch_on: bool = g4r != null and g4r.rematch_active.has(gid)
		var rematch_pend: bool = g4r != null and g4r.rematch_pending.has(gid)
		# Boss node (first encounter OR active Phase 4R Rematch)
		if loaded and (not defeated or rematch_on):
			if not bosses.has(gid) or not is_instance_valid(bosses[gid]):
				var b := GuardianBoss.new()
				b.name = "Guardian_" + gid.capitalize()
				add_child(b)
				b.setup(host, gid, cfg.home, cfg.rect, cfg.underwater, rematch_on)
				b.defeated.connect(_on_guardian_defeated)
				bosses[gid] = b
		else:
			if bosses.has(gid):
				if is_instance_valid(bosses[gid]):
					bosses[gid].queue_free()
				bosses.erase(gid)
		# Reward pedestal if defeated and first-clear unclaimed
		if loaded and defeated and not claimed:
			if not pedestals.has(gid) or not is_instance_valid(pedestals[gid]):
				_spawn_pedestal(gid, cfg.home)
		else:
			if pedestals.has(gid):
				if is_instance_valid(pedestals[gid]):
					pedestals[gid].queue_free()
				pedestals.erase(gid)
		# Phase 4R Resonance Altar (Rematch & Rematch Reward Claim) once first-clear is claimed
		if loaded and defeated and claimed and not rematch_on:
			if not altars.has(gid) or not is_instance_valid(altars[gid]):
				_spawn_altar(gid, cfg.home)
			if altars.has(gid) and is_instance_valid(altars[gid]):
				(altars[gid] as Interactable).prompt = "Claim Rematch Materials" if rematch_pend else "Resonance Altar (Rematch)"
		else:
			if altars.has(gid):
				if is_instance_valid(altars[gid]):
					altars[gid].queue_free()
				altars.erase(gid)


func _sync_release_arena(gid: String, resident: bool) -> void:
	if not resident:
		var arena: Node3D = _standard_arenas.get(gid)
		if is_instance_valid(arena):
			arena.queue_free()
		_standard_arenas.erase(gid)
		return
	if _standard_arenas.has(gid):
		return
	var arena := Node3D.new()
	arena.name = "ExpeditionArena_" + gid
	add_child(arena)
	_standard_arenas[gid] = arena
	var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
	var tint: Color = encounter.tint
	for at: Vector3 in STANDARD_COVER[gid]:
		var cover := StaticBody3D.new()
		cover.name = "BasaltCover"
		cover.position = at + Vector3.UP * 0.6
		cover.collision_layer = 1
		cover.collision_mask = 0
		var size := Vector3(1.15, 1.2, 0.94)
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		cover.add_child(collider)
		ExpeditionS15.geometry(cover, "block", Vector3.ZERO, size, tint.darkened(0.83))
		ExpeditionS15.geometry(cover, "hex", Vector3.UP * 0.66, Vector3(0.85, 0.20, 0.66), tint.darkened(0.28), true)
		arena.add_child(cover)
	var entry: Vector3 = STANDARD_ENTRY[gid]
	var label := Label3D.new()
	label.text = encounter.name if gid != "neravoss" else "Tidal Conduit · Reef Vent"
	label.font_size = 29
	label.outline_size = 7
	label.pixel_size = 0.008
	label.modulate = tint
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = entry + Vector3.UP * 1.55
	label.visibility_range_end = 13.0
	arena.add_child(label)


func _spawn_pedestal(gid: String, pos: Vector3) -> void:
	var it := Interactable.new()
	it.name = "GuardianCore_" + gid
	it.kind = "guardian_reward"
	it.target_id = gid
	it.prompt = "Claim Guardian Core"
	it.range_m = 2.2
	it.needs_facing = not host.state.habitat.enabled
	it.position = pos
	add_child(it)
	pedestals[gid] = it
	if host.state.habitat.enabled:
		var tint: Color = ExpeditionS15.ENCOUNTERS[gid].tint
		ExpeditionS15.geometry(it, "hex", Vector3.UP * 0.36, Vector3(0.98, 0.72, 0.98), tint.darkened(0.74))
		ExpeditionS15.geometry(it, "crystal", Vector3.UP * 1.06, Vector3(0.58, 0.68, 0.58), tint, true)
		return
	var fp := ForestProp.new()
	fp.name = "Prop"
	if ResourceLoader.exists("res://assets/sprites/starlit_night/guardian_core_pedestal.png"):
		fp.custom_texture = load("res://assets/sprites/starlit_night/guardian_core_pedestal.png")
		fp.glow_texture = load("res://assets/sprites/starlit_night/guardian_core_pedestal_glow.png")
	fp.custom_pivot_px = Vector2(56.0, 112.0)
	fp.smooth_alpha = true
	fp.pixel_size = 0.011
	it.add_child(fp)
	var l := OmniLight3D.new()
	l.position = Vector3(0.0, 0.9, 0.0)
	l.light_color = Color(1.0, 0.84, 0.34)
	l.light_energy = 2.0
	l.omni_range = 5.5
	it.add_child(l)


func _spawn_altar(gid: String, pos: Vector3) -> void:
	_altar_born[gid] = _clock
	var it := Interactable.new()
	it.name = "ResonanceAltar_" + gid
	it.kind = "guardian_altar"
	it.target_id = gid
	it.prompt = "Resonance Altar (Rematch)"
	it.range_m = 2.4
	it.needs_facing = false
	it.position = pos
	add_child(it)
	var pillar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.56
	cm.height = 0.95
	pillar.mesh = cm
	pillar.position.y = 0.48
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.22, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.30, 0.68) if gid == "vespara" else (Color(0.68, 0.40, 1.0) if gid == "kryolith" else Color(0.24, 0.92, 1.0))
	mat.emission_energy_multiplier = 1.2
	pillar.material_override = mat
	it.add_child(pillar)
	altars[gid] = it


func _on_guardian_defeated(gid: String) -> void:
	var gname := String(host.state.guardians.guardian_def(gid).get("name", gid))
	if host.state.habitat.enabled:
		var encounter: Dictionary = ExpeditionS15.ENCOUNTERS[gid]
		var reward: String = HabitatControllerS14.PART_NAMES[encounter.part]
		if host.state.guardian4r.rematch_pending.has(gid):
			host.hud.show_toast("%s rematch complete · claim materials [E]" % encounter.name, 4.0)
		elif reward != "":
			host.hud.show_toast("%s defeated · claim %s [E]" % [encounter.name, reward], 4.0)
	else:
		host.hud.show_toast("%s defeated! Claim the Guardian Core [E]" % gname, 4.0)
	SfxSynthScript.play_tone(self, &"pod_open")
	_sync_all()
	host._autosave("guardian_defeated_" + gid)


## True once the altar has charged (ALTAR_ARM_S after it appeared).
func altar_armed(gid: String) -> bool:
	return _clock - float(_altar_born.get(gid, -INF)) >= ALTAR_ARM_S


func cancel_rematch_confirm() -> void:
	confirm_gid = ""


func _tick_confirm() -> void:
	if confirm_gid == "":
		return
	var altar = altars.get(confirm_gid)
	var away: bool = altar == null or not is_instance_valid(altar) or host.player == null \
		or host.player.global_position.distance_to((altar as Node3D).global_position) > CONFIRM_CANCEL_DIST
	var menu: bool = host.menu_ui != null and host.menu_ui.is_open
	if away or menu or _clock - _confirm_at > CONFIRM_WINDOW_S:
		confirm_gid = ""


## 4W-04: while a pause screen is open the encounter clock stands still, but opening the menu must still cancel an
## outstanding rematch confirmation (4W-01B rule).
func pause_tick() -> void:
	_tick_confirm()


func tick(delta: float) -> void:
	_clock += delta
	if not on_forest():
		active_boss = null
		confirm_gid = ""
		return
	_tick_confirm()
	_sync_all()
	active_boss = null
	var best_dist := INF
	var locked_boss: GuardianBoss = null
	if host.player and host.player.click_orders and host.player.click_orders.has_locked_target() and host.player.click_orders.target is GuardianBoss:
		locked_boss = host.player.click_orders.target as GuardianBoss
	for gid in bosses:
		var b: GuardianBoss = bosses[gid]
		if is_instance_valid(b) and (b.is_engaged() or b == locked_boss):
			var d: float = b.global_position.distance_to(host.player.global_position)
			if d < best_dist:
				best_dist = d
				active_boss = b
	# Drone scanning of Kryolith reveals weakness in Guardian Codex & breaks armor
	if host.drone_ctl and host.drone_ctl.flying() and host.drone_ctl.body:
		var dp: Vector3 = host.drone_ctl.body.global_position
		if dp.distance_to(ARENAS["kryolith"].home) <= 9.0:
			if host.state.guardians.mark_scanned("kryolith"):
				host.hud.show_toast("Drone scanned Kryolith! Weak point unlocked in Guardian Codex", 3.5)
	if host.state.habitat.enabled:
		if host.state.uw.diving and _chunk_loaded("ShallowGlowReef") and not host.combat_paused() \
				and not host.player.is_down and host.player.global_position.distance_to(ExpeditionS15.REEF_VENT) <= 2.1:
			var air: UnderwaterState = host.state.uw
			if air.oxygen < air.max_oxygen():
				air.oxygen = minf(air.max_oxygen(), air.oxygen + 22.0 * delta)
				_vent_bubble_t += delta
				if _vent_bubble_t >= 0.5:
					_vent_bubble_t = 0.0
					ActionJuiceScript.spawn_burst(self, ExpeditionS15.REEF_VENT + Vector3.UP * 0.35,
						Color("64ecff"), 4, 1.25, 0.08, 0.4)
			if host.player.hp < host.player.max_hp:
				_reef_recovery_t += delta
				if _reef_recovery_t >= 1.8:
					_reef_recovery_t -= 1.8
					host.player.heal(1)
		else:
			_reef_recovery_t = 0.0
		return
	# Crystal Abyss Oxygen Vent refills O2 during Neravoss underwater battle
	if host.state.uw.diving and _chunk_loaded("CrystalAbyss"):
		if host.player.global_position.distance_to(OXYGEN_VENT_POS) <= 2.8:
			host.state.uw.oxygen = minf(host.state.uw.max_oxygen(), host.state.uw.oxygen + 35.0 * delta)
			_vent_bubble_t += delta
			if _vent_bubble_t >= 0.30:
				_vent_bubble_t = 0.0
				ActionJuiceScript.spawn_burst(self, OXYGEN_VENT_POS + Vector3(0.0, 0.4, 0.0), Color(0.45, 0.98, 1.0, 0.85), 5, 1.6, 0.09, 0.45)


func prompt_for(it: Interactable) -> String:
	if it.kind == "guardian_reward":
		if host.state.habitat.enabled:
			var part: String = ExpeditionS15.ENCOUNTERS[it.target_id].part
			return "[E] Claim %s · routed to Ship Locker" % HabitatControllerS14.PART_NAMES[part]
		var gdef: Dictionary = host.state.guardians.guardian_def(it.target_id)
		var core_name := String(gdef.get("core_id", "core")).replace("_", " ").capitalize()
		return "[E] Claim %s & Guardian Materials" % core_name
	if it.kind == "guardian_altar":
		var g4r: GuardianProgression4R = host.state.guardian4r
		if g4r != null and g4r.rematch_pending.has(it.target_id):
			return "[E] Claim %s Rematch Materials" % it.target_id.capitalize()
		if not altar_armed(it.target_id):
			return "Resonance Altar charging..."
		if confirm_gid == it.target_id:
			return "[E] CONFIRM: start the %s rematch (walk away to cancel)" % it.target_id.capitalize()
		return "[E] Resonance Altar — %s Rematch (asks to confirm)" % it.target_id.capitalize()
	return ""


func interact(it: Interactable) -> bool:
	if it == null:
		return false
	if it.kind == "guardian_altar":
		var g4r: GuardianProgression4R = host.state.guardian4r
		if g4r == null:
			return false
		if g4r.rematch_pending.has(it.target_id):
			var rres := g4r.claim_rematch_reward(it.target_id, host.state.bag, host.state.locker)
			if bool(rres.ok):
				host.hud.show_toast("Claimed %s Rematch Materials!" % it.target_id.capitalize(), 3.2)
				SfxSynthScript.play_tone(self, &"lumen_chime")
				_sync_all()
				host._autosave("guardian_rematch_claim_" + it.target_id)
			return true
		var gid := String(it.target_id)
		if not altar_armed(gid):
			host.hud.show_toast("The Resonance Altar is still charging...", 1.4)
			return true
		if confirm_gid != gid:
			confirm_gid = gid
			_confirm_at = _clock
			host.hud.show_toast("Start a %s rematch? Press [E] again to confirm. Walk away to cancel." % gid.capitalize(), 3.0)
			return true
		if _clock - _confirm_at < CONFIRM_MIN_GAP_S:
			return true   # the same burst of presses: not a confirmation
		confirm_gid = ""
		var sres := g4r.start_rematch(gid)
		if bool(sres.ok):
			host.hud.show_toast("Resonance Altar Awakened: %s Rematch!" % it.target_id.capitalize(), 3.2)
			SfxSynthScript.play_tone(self, &"pod_open")
			_sync_all()
		else:
			host.hud.show_toast(String(sres.reason), 2.2)
		return true
	if it.kind != "guardian_reward":
		return false
	if host.state.habitat.enabled:
		if host.state.claim_ship_part(it.target_id):
			var part: String = ExpeditionS15.ENCOUNTERS[it.target_id].part
			var bonus: Dictionary = host.state.guardians.claim_reward(it.target_id, host.state.bag, host.state.locker)
			if bonus.ok and host.state.guardian4r != null:
				host.state.guardian4r.on_first_clear_claimed(it.target_id, host.state.bag, host.state.locker)
			host.hud.show_toast("%s secured in the Ship Locker" % HabitatControllerS14.PART_NAMES[part], 4.2)
			SfxSynthScript.play_tone(self, &"lumen_chime")
			_sync_all()
			host._autosave("ship_part_" + it.target_id)
		return true
	var res: Dictionary = host.state.guardians.claim_reward(it.target_id, host.state.bag, host.state.locker)
	if not res.ok:
		host.hud.show_toast(String(res.reason), 2.2)
		return true
	if host.state.guardian4r != null:
		host.state.guardian4r.on_first_clear_claimed(it.target_id, host.state.bag, host.state.locker)
	var core_name := String(res.core_id).replace("_", " ").capitalize()
	var count: int = host.state.guardians.cores_count()
	var msg := "Obtained %s + Guardian Materials (%d/3 Cores)!" % [core_name, count]
	if host.state.guardians.all_cores_collected():
		msg += " Return to Ship [Esc] -> Guardian Arsenal to build the Guardian Energy Capsule!"
	host.hud.show_toast(msg, 4.2)
	SfxSynthScript.play_tone(self, &"lumen_chime")
	_sync_all()
	host._autosave("guardian_core_" + it.target_id)
	return true
