class_name CreatureVenom
extends Node
## Phase 4W-05B: the Venom burn on an ordinary hostile creature (PrototypeEnemy, Enemy4O, WildlifeBody.combat_hostile). Same rule as GuardianBoss.apply_dot:
## the burn rate comes from the crafted Venom equipment (dot_dps, weapon units per second), lasts DOT_DURATION_S, ticks every
## DOT_TICK_S, a new hit refreshes the duration and keeps the stronger rate, and it never stacks (one child node per creature).
## Each tick goes through the creature's own apply_shot in integer creature units with the shared damage carry, so the creature's
## existing defences (Crystal Warden halving, Ancient Defender guard) apply once, exactly as for a direct hit. Passive wildlife and
## AETHRON are not eligible. A child node pauses with the SceneTree (true pause), is freed with its creature (scene unload) and
## frees itself when the creature dies or the burn ends. Nothing is saved: a reload starts without a burn.

const NODE_NAME := &"Venom4W05B"

var target: Node3D
var dps := 0.0
var left := 0.0
var acc := 0.0
var reference := WeaponCombat4W.REFERENCE_DAMAGE_FALLBACK
var units_per_reference := 1.0
var units_dealt := 0
var ticks := 0


static func is_eligible(node: Object) -> bool:
	return is_hostile_creature(node)


## An ordinary hostile creature: a 1B bug / Brood Mother, a Phase 4O enemy, or wildlife flagged combat_hostile at its spawn.
static func is_hostile_creature(node: Object) -> bool:
	if node is PrototypeEnemy or node is Enemy4O:
		return true
	return node is WildlifeBody and (node as WildlifeBody).combat_hostile


static func find_on(node: Node) -> CreatureVenom:
	return node.get_node_or_null(NodePath(String(NODE_NAME))) as CreatureVenom if node != null else null


## Apply or refresh the burn on `node`. Returns the status node, or null when the creature is not eligible / not alive.
static func apply_to(node: Node3D, rate: float, ref: float, units_per_ref: float) -> CreatureVenom:
	if rate <= 0.0 or not is_eligible(node) or not ClickOrders.is_target_alive(node):
		return null
	var v := find_on(node)
	if v == null:
		v = CreatureVenom.new()
		v.name = NODE_NAME
		v.target = node
		v.dps = rate
		node.add_child(v)
	else:
		v.dps = maxf(v.dps, rate)
	if v.left <= 0.0:
		v.acc = 0.0
	v.left = WeaponCombat4W.DOT_DURATION_S
	v.reference = ref
	v.units_per_reference = units_per_ref
	return v


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not ClickOrders.is_target_alive(target):
		queue_free()
		return
	var step := minf(delta, left)
	left = maxf(0.0, left - delta)
	acc += step
	while acc >= WeaponCombat4W.DOT_TICK_S - 1e-6:
		acc -= WeaponCombat4W.DOT_TICK_S
		ticks += 1
		var carry := float(target.get_meta(WeaponCombat4W.CARRY_META, 0.0))
		var cu := WeaponCombat4W.creature_units(dps * WeaponCombat4W.DOT_TICK_S, reference, units_per_reference, carry)
		target.set_meta(WeaponCombat4W.CARRY_META, float(cu[1]))
		if int(cu[0]) > 0:
			units_dealt += int(cu[0])
			target.call("apply_shot", int(cu[0]), {"venom": true, "weapon_id": "venom_pulse_weapon"})
			if not ClickOrders.is_target_alive(target):
				queue_free()
				return
	if left <= 0.0:
		queue_free()
