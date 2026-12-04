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
		"home": Vector3(-14.5, 0.0, -10.2),
		"rect": Rect2(-18.5, -13.5, 9.0, 7.5),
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
var active_boss: GuardianBoss = null
var _vent_bubble_t := 0.0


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
	active_boss = null


func _chunk_loaded(chunk_name: String) -> bool:
	if chunk_name == "":
		return true
	return host.rover_ctl != null and host.rover_ctl.resident.has(chunk_name)


func _sync_all() -> void:
	if not on_forest():
		_clear_all()
		return
	for gid: String in GuardianState.GUARDIAN_IDS:
		var cfg: Dictionary = ARENAS[gid]
		var loaded := _chunk_loaded(String(cfg.chunk))
		var defeated: bool = host.state.guardians.is_defeated(gid)
		var claimed: bool = host.state.guardians.is_reward_claimed(gid)
		# Boss node
		if loaded and not defeated:
			if not bosses.has(gid) or not is_instance_valid(bosses[gid]):
				var b := GuardianBoss.new()
				b.name = "Guardian_" + gid.capitalize()
				add_child(b)
				b.setup(host, gid, cfg.home, cfg.rect, cfg.underwater)
				b.defeated.connect(_on_guardian_defeated)
				bosses[gid] = b
		else:
			if bosses.has(gid):
				if is_instance_valid(bosses[gid]):
					bosses[gid].queue_free()
				bosses.erase(gid)
		# Reward pedestal if defeated and unclaimed
		if loaded and defeated and not claimed:
			if not pedestals.has(gid) or not is_instance_valid(pedestals[gid]):
				_spawn_pedestal(gid, cfg.home)
		else:
			if pedestals.has(gid):
				if is_instance_valid(pedestals[gid]):
					pedestals[gid].queue_free()
				pedestals.erase(gid)


func _spawn_pedestal(gid: String, pos: Vector3) -> void:
	var it := Interactable.new()
	it.name = "GuardianCore_" + gid
	it.kind = "guardian_reward"
	it.target_id = gid
	it.prompt = "Claim Guardian Core"
	it.range_m = 2.2
	it.needs_facing = true
	it.position = pos
	add_child(it)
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
	pedestals[gid] = it


func _on_guardian_defeated(gid: String) -> void:
	var gname := String(host.state.guardians.guardian_def(gid).get("name", gid))
	host.hud.show_toast("%s defeated! Claim the Guardian Core [E]" % gname, 4.0)
	SfxSynthScript.play_tone(self, &"pod_open")
	_sync_all()
	host._autosave("guardian_defeated_" + gid)


func tick(delta: float) -> void:
	if not on_forest():
		active_boss = null
		return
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
		var gdef: Dictionary = host.state.guardians.guardian_def(it.target_id)
		var core_name := String(gdef.get("core_id", "core")).replace("_", " ").capitalize()
		return "[E] Claim %s & Guardian Rewards" % core_name
	return ""


func interact(it: Interactable) -> bool:
	if it.kind != "guardian_reward":
		return false
	var res: Dictionary = host.state.guardians.claim_reward(it.target_id, host.state.bag, host.state.locker)
	if not res.ok:
		host.hud.show_toast(String(res.reason), 2.2)
		return true
	var core_name := String(res.core_id).replace("_", " ").capitalize()
	var count: int = host.state.guardians.cores_count()
	var msg := "Obtained %s (%d/3 Cores)!" % [core_name, count]
	if host.state.guardians.all_cores_collected():
		msg += " Return to Ship Cockpit Star Map [E] to Activate Navigation Core!"
	host.hud.show_toast(msg, 4.0)
	SfxSynthScript.play_tone(self, &"lumen_chime")
	_sync_all()
	host._autosave("guardian_core_" + it.target_id)
	return true
