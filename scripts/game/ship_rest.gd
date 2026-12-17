class_name ShipRest
extends RefCounted
## Phase 4W-04 provisional ship recovery ("Rest at the Clone Bay", [E]).
##
## No recovery facility was documented before this phase, so this is a conservative, data-driven interaction on the existing
## Clone Bay prop (no new room, no new currency, no sleep / day cycle):
##   * explicit: the explorer presses [E] at the Clone Bay; entering or leaving the ship never heals;
##   * simulation time: +1 HP every `rest.seconds_per_hp` seconds of physics time while resting, stops at effective Max HP;
##   * free of items (no cost), but hunger, thirst and the lamp keep running exactly as usual, so resting is a real choice;
##   * only on the ship (the safe zone), not downed, not in a vehicle, not hurt in the last `rest.hurt_cooldown_s` seconds,
##     no hostile hunting nearby, no raid, no Guardian fight, no dungeon / cave;
##   * moving away, taking damage or losing any condition ends it; a menu or lost window focus freezes (never advances) it;
##   * runtime only: nothing is saved, so a reload or re-entering the ship can neither repeat nor duplicate a recovery.
## Healing goes through `PlayerController.heal` (the one HP-up path), so a downed explorer can never be revived by it.

var host
var resting := false
var last_refusal := ""
## One-shot message for the HUD when a rest ends by itself (moved, hurt, a condition changed, fully rested).
var notice := ""
var healed_total := 0
var _acc := 0.0
var _anchor := Vector3.ZERO
var _hp_at_last_tick := 0


func _init(p_host = null) -> void:
	host = p_host


func cfg(key: String, fallback: Variant) -> Variant:
	return host._db.tune("rest." + key, fallback)


func seconds_per_hp() -> float:
	return maxf(0.5, float(cfg("seconds_per_hp", 6.0)))


## "" when the explorer may rest right now, otherwise the reason shown to the player.
func refusal() -> String:
	var p = host.player
	var st: GameState1B = host.state
	if host.dying or p.is_down or st.hp <= 0:
		return "You are down"
	if p.hp >= p.max_hp:
		return "Already at full health"
	if p.in_vehicle or p.remote_control:
		return "Leave the vehicle first"
	# Sprint 11: the walk-in camp home (HomeControllerS11, explorer inside its footprint) is a second safe place to rest.
	var at_home: bool = host.get("home_ctl") != null and host.home_ctl.player_inside
	if (st.location != "ship" and not at_home) or st.planet_id != Phase2BState.HOME or st.cave.in_cave or st.ug.is_underground() or st.in_dungeon():
		return "Rest is only possible aboard the ship"
	if host._hurt_left > 0.0:
		return "You were just hurt: wait a few seconds"
	if st.defense != null and st.defense.raid_active():
		return "A raid is under way: no rest now"
	var bc = host.beacon_ctl
	if bc != null:
		var reason := String(bc.combat_reason())
		if reason != "":
			return "Not now: %s" % reason
		var ctx: Dictionary = bc.travel_context()
		if bool(ctx.get("boss", false)):
			return "A Guardian fight is under way"
	return ""


func start() -> bool:
	if resting:
		last_refusal = "Already resting"
		return false
	last_refusal = refusal()
	if last_refusal != "":
		return false
	resting = true
	_acc = 0.0
	_anchor = host.player.global_position
	_hp_at_last_tick = host.player.hp
	return true


func cancel(reason := "") -> void:
	if resting and reason != "":
		notice = reason
	resting = false
	_acc = 0.0


## Called once per physics frame with the physics delta; `frozen` = a menu / modal / lost focus (time does not advance).
## Returns the HP healed this frame (0 or 1).
func tick(delta: float, frozen := false) -> int:
	if not resting:
		return 0
	var p = host.player
	if p.hp < _hp_at_last_tick:
		cancel("Rest interrupted: you were hurt")
		return 0
	_hp_at_last_tick = p.hp
	if p.global_position.distance_to(_anchor) > float(cfg("move_cancel_m", 0.75)):
		cancel("Rest ended: you moved away")
		return 0
	var why := refusal()
	if why == "Already at full health":
		cancel("Fully rested")
		return 0
	if why != "":
		cancel("Rest ended: %s" % why)
		return 0
	if frozen:
		return 0
	_acc += delta
	if _acc < seconds_per_hp():
		return 0
	_acc -= seconds_per_hp()
	var before: int = p.hp
	p.heal(1)
	var gained: int = p.hp - before
	host.state.hp = p.hp
	_hp_at_last_tick = p.hp
	healed_total += gained
	if p.hp >= p.max_hp:
		cancel("Fully rested")
	return gained


func progress() -> float:
	return clampf(_acc / seconds_per_hp(), 0.0, 1.0) if resting else 0.0
