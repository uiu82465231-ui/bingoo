class_name WeaponCombat4W
extends RefCounted
## Phase 4W-01A: the one place where weapon data becomes a cooldown and hit damage (no nodes; unit-tested).
##
## Ownership (see docs/WEAPON-SYSTEM-4W-01A.md):
##   SandboxState4S.effective_damage()  -> "raw" damage of one pellet / hit in weapon units (Pulse Rifle = 24):
##        base_damage x distance falloff x chain decay x underwater bonus (Tidal, while diving) x suit modules x Hunter buff
##   PlayerController.fire_at()         -> cooldown (effective_interval_s), rays / melee arc / chain, sums pellets per target
##   guardian_hit()                     -> Guardian / AETHRON damage from the raw value (tier scale, weak point, armour)
##   creature_units()                   -> integer damage for ordinary creatures (1B / 4O enemies, wildlife), with carry
## Every modifier is applied exactly once, in that order.

## Shortest cooldown any weapon can reach, whatever its data and modifiers say.
const MIN_INTERVAL_S := 0.10
## Fallback cadence when a weapon definition has no attack_interval_ms (the old universal 0.24 s).
const DEFAULT_INTERVAL_MS := 240.0
## The weapon whose base_damage defines one "reference shot": a Pulse Rifle hit on a Guardian costs the 4G tier value
## (30 / 52 / 85) and a Pulse Rifle hit on an ordinary creature costs PlayerController.shot_damage (1).
const REFERENCE_WEAPON := "pulse_rifle"
const REFERENCE_DAMAGE_FALLBACK := 24.0
## A Guardian / AETHRON hit never does less than this (old code used 5 per call, which made low pellets worth more).
const MIN_GUARDIAN_HIT := 1.0
## Venom (Guardian equipment dot_dps): duration and tick period. Re-applying refreshes the duration; it never stacks.
const DOT_DURATION_S := 3.0
const DOT_TICK_S := 0.5
## Meta key on an ordinary creature: the fraction of a damage unit not yet dealt (always 0 <= carry < 1).
const CARRY_META := &"w4_dmg_carry"


## Effective time between two attacks of one weapon. `fire_rate_mult` is a frequency multiplier (+10 % fire rate = 1.10),
## so it divides the interval. Non-positive or missing values fall back to safe defaults; the result is never below MIN_INTERVAL_S.
static func effective_interval_s(wdef: Dictionary, fire_rate_mult := 1.0) -> float:
	var ms := float(wdef.get("attack_interval_ms", DEFAULT_INTERVAL_MS))
	if ms <= 0.0:
		ms = DEFAULT_INTERVAL_MS
	var rate := fire_rate_mult if fire_rate_mult > 0.0 else 1.0
	return maxf(MIN_INTERVAL_S, ms / 1000.0 / rate)


static func reference_damage(s4s) -> float:
	if s4s == null:
		return REFERENCE_DAMAGE_FALLBACK
	var d := float(s4s.weapon_def(REFERENCE_WEAPON).get("base_damage", REFERENCE_DAMAGE_FALLBACK))
	return d if d > 0.0 else REFERENCE_DAMAGE_FALLBACK


## Guardian (or AETHRON) damage of one delivery (one ray, one swing, or the sum of a shotgun trigger's pellets on that target).
## p keys (all optional):
##   tier_value       4G weapon_damage for the current weapon tier (30 / 52 / 85)
##   reference        reference_damage() (Pulse Rifle base_damage, 24)
##   weak_point       the target's weak point is open
##   weak_point_mult  4G weak_point_multiplier (1.75)
##   weak_point_bonus 4R weak_point_bonus of the weapon that fired (Crystal Lance 0.25), else 0
##   armor            damage factor of the target (Kryolith 0.65, Neravoss 0.85, AETHRON shield 0.45; 1.0 = none)
##   armor_ignored    weak point open or the Guardian was scanned: armour does not apply
##   armor_pen        4S armor_penetration of the weapon that fired (0..1): factor = armor + (1 - armor) * pen
## Returns {damage, scale, weak_mult, armor_factor, armored}. Damage is a float (Guardian HP is a float, not rounded).
static func guardian_hit(raw: float, p: Dictionary) -> Dictionary:
	var tier_value := float(p.get("tier_value", 30.0))
	var ref := float(p.get("reference", REFERENCE_DAMAGE_FALLBACK))
	if ref <= 0.0:
		ref = REFERENCE_DAMAGE_FALLBACK
	var scale := tier_value / ref
	var dmg := maxf(0.0, raw) * scale
	var weak_mult := 1.0
	if bool(p.get("weak_point", false)):
		weak_mult = float(p.get("weak_point_mult", 1.75)) * (1.0 + maxf(0.0, float(p.get("weak_point_bonus", 0.0))))
		dmg *= weak_mult
	var armor := clampf(float(p.get("armor", 1.0)), 0.0, 1.0)
	var armor_factor := 1.0
	var armored := false
	if not bool(p.get("armor_ignored", false)) and armor < 0.999:
		var pen := clampf(float(p.get("armor_pen", 0.0)), 0.0, 1.0)
		armor_factor = armor + (1.0 - armor) * pen
		armored = true
	dmg *= armor_factor
	dmg = maxf(MIN_GUARDIAN_HIT, dmg)
	return {"damage": dmg, "scale": scale, "weak_mult": weak_mult, "armor_factor": armor_factor, "armored": armored}


## Ordinary creatures keep small integer HP (3..70). Raw weapon damage is converted to creature units:
##   units = raw / reference * units_per_reference + carry;  dealt = floor(units);  carry = units - dealt
## so the starter Pulse Rifle deals exactly 1 per shot (as before), and stronger or weaker hits keep their real ratio over time
## instead of rounding every pellet up. Returns [dealt: int, carry: float].
static func creature_units(raw: float, reference: float, units_per_reference: float, carry: float) -> Array:
	var ref := reference if reference > 0.0 else REFERENCE_DAMAGE_FALLBACK
	var total := maxf(0.0, raw) / ref * maxf(0.0, units_per_reference) + clampf(carry, 0.0, 0.999999)
	var dealt := int(floor(total + 1e-6))
	var rest := clampf(total - float(dealt), 0.0, 0.999999)
	return [dealt, rest]


## Effects of the Guardian equipment that matches the weapon actually firing (empty for other weapons or when not crafted).
static func guardian_weapon_effects(g4r, wid: String) -> Dictionary:
	if g4r == null or wid == "":
		return {}
	return g4r.weapon_effects_for(wid)
