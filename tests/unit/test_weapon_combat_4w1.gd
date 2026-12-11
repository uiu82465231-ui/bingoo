extends RefCounted
## Phase 4W-01A weapon rules (no scene): cooldown per weapon and fire-rate multiplier, cooldown timer at 30 / 60 / 120 Hz,
## Guardian damage formula (10 / 30 / 50 raw at tiers 1-3, weak point, armour + penetration, floor), creature units with
## carry, Guardian weapon effects follow the weapon that fires, one underwater bonus, shotgun per-pellet semantics.

var t

const WEAPONS := ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]


func run(runner) -> void:
	t = runner
	_intervals()
	_timer_tick_rates()
	_timer_exploits()
	_guardian_formula()
	_creature_units()
	_effects_follow_weapon()
	_underwater_once()
	_shotgun_semantics()


func _fresh_with_all_weapons() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	gs.bag.slots = 5
	for iid in ["steel_plate", "ore_cyan", "ore_violet", "crystal_fragment", "battery", "refined_alloy", "lumina_sap",
			"brood_shard", "venom_gland", "titan_shard", "resonant_crystal", "abyssal_shard", "leviathan_scale", "abyssal_resonance_tissue"]:
		gs.locker.add(iid, 40)
	for gid in ["vespara", "kryolith", "neravoss"]:
		gs.guardian4r.attuned[gid] = true
	for wid in WEAPONS:
		if wid != "pulse_rifle":
			gs.s4s.craft_weapon(wid, gs.bag, gs.locker)
	return gs


func _intervals() -> void:
	var gs := _fresh_with_all_weapons()
	var s4s: SandboxState4S = gs.s4s
	t.check(s4s.owned_weapons.size() == 7, "4W1 A3: all seven weapons owned for the interval check")
	# Venom / Tidal data are the 240 ms Pulse chassis; their Guardian fire_rate_mult (1.10 / 1.15) is applied once.
	var want := {"pulse_rifle": 240.0, "plasma_shotgun": 580.0, "crystal_resonance_weapon": 460.0, "venom_pulse_weapon": 240.0 / 1.10,
		"arc_blaster": 340.0, "plasma_blade": 280.0, "tidal_pulse_weapon": 240.0 / 1.15}
	var all_ok := true
	var got := {}
	for wid in WEAPONS:
		var ms := s4s.weapon_interval_s(wid) * 1000.0
		got[wid] = snappedf(ms, 0.1)
		if absf(ms - float(want[wid])) > 0.05:
			all_ok = false
	t.check(all_ok, "4W1 A3: each weapon's interval = attack_interval_ms / its own fire_rate_mult", str(got))
	t.check(is_equal_approx(s4s.fire_rate_mult("venom_pulse_weapon"), 1.10) and is_equal_approx(s4s.fire_rate_mult("tidal_pulse_weapon"), 1.15)
		and is_equal_approx(s4s.fire_rate_mult("pulse_rifle"), 1.0) and is_equal_approx(s4s.fire_rate_mult("crystal_resonance_weapon"), 1.0),
		"4W1 A3: fire_rate_mult is read only for the Guardian weapon that carries it")
	# not crafted -> no multiplier (a weapon owned only through a stale flag gets no Guardian bonus)
	var gs2 := GameState1B.new(ContentDB.load_default())
	gs2.s4s.owned_weapons["venom_pulse_weapon"] = true
	t.check(is_equal_approx(gs2.s4s.weapon_interval_s("venom_pulse_weapon"), 0.24), "4W1 A3: Venom without the crafted Guardian item fires at its 240 ms base")
	# bad data stays safe
	t.check(is_equal_approx(WeaponCombat4W.effective_interval_s({"attack_interval_ms": 0}), 0.24)
		and is_equal_approx(WeaponCombat4W.effective_interval_s({"attack_interval_ms": 240}, -2.0), 0.24)
		and is_equal_approx(WeaponCombat4W.effective_interval_s({"attack_interval_ms": 20}, 4.0), WeaponCombat4W.MIN_INTERVAL_S)
		and is_equal_approx(WeaponCombat4W.effective_interval_s({}), 0.24),
		"4W1 A3: missing / zero / negative values fall back; floor 0.1 s")
	# the UI comparison uses the same effective interval
	var cmp := s4s.compare_weapons("pulse_rifle", "venom_pulse_weapon")
	t.check(is_equal_approx(float(cmp.dps_current), 100.0) and absf(float(cmp.dps_selected) - 26.0 * 1.10 / 0.24) < 0.1,
		"4W1 A3: compare_weapons DPS uses the effective interval (%s vs %s)" % [str(cmp.dps_current), str(cmp.dps_selected)])


## Simulates the player's physics order (tick, then fire if ready and held) and returns shot ticks.
func _hold_fire(interval: float, hz: int, seconds: float) -> Array:
	var c := CooldownTimer.new(0.24)
	var dt := 1.0 / float(hz)
	var shots: Array = []
	for i in int(round(seconds * hz)):
		c.tick(dt)
		if c.is_ready():
			c.trigger(interval)
			shots.append(i)
	return shots


func _timer_tick_rates() -> void:
	var rows: Array = []
	var ok := true
	for hz in [30, 60, 120]:
		for iv in [0.21, 0.218182, 0.24, 0.28, 0.34, 0.46, 0.58]:
			var shots := _hold_fire(iv, hz, 20.0)
			var mean := float(shots[-1] - shots[0]) / float(hz) / float(shots.size() - 1)
			var expected_n := int(floor(20.0 / iv - 1e-6)) + 1
			if absf(mean - iv) > 0.004 or absi(shots.size() - expected_n) > 1:
				ok = false
				rows.append("%d Hz %.3f: mean %.4f n %d/%d" % [hz, iv, mean, shots.size(), expected_n])
	t.check(ok, "4W1 A3: held fire averages the configured interval at 30 / 60 / 120 Hz (within 4 ms) for all seven cadences", str(rows))
	# old behaviour for the record: 0.24 s at 60 Hz without credit = 15 ticks = 0.25 s; now 0.24 s
	var s60 := _hold_fire(0.24, 60, 10.0)
	t.check(s60.size() == 42, "4W1 A3: 0.24 s at 60 Hz = 42 shots in 10 s (was 40 when every gap rounded up to 15 ticks)", str(s60.size()))


func _timer_exploits() -> void:
	# a frame spike (huge delta) never banks more than one shot
	var c := CooldownTimer.new(0.24)
	c.trigger(0.24)
	c.tick(5.0)
	var n := 0
	for i in 3:
		if c.is_ready():
			c.trigger(0.24)
			n += 1
	t.check(n == 1 and c.time_left() >= 0.24 - CooldownTimer.MAX_CARRY_S - 1e-6, "4W1 A3: a 5 s frame spike gives exactly one shot, then a full cooldown", "left %.3f" % c.time_left())
	# idle ticks drop the credit (release and re-press cannot fire early)
	var c2 := CooldownTimer.new(0.24)
	c2.trigger(0.24)
	for i in 15:
		c2.tick(1.0 / 60.0)
	c2.tick(1.0 / 60.0)   # idle tick after becoming ready
	c2.trigger(0.24)
	t.check(is_equal_approx(c2.time_left(), 0.24), "4W1 A3: credit is dropped after an idle tick (no banking across a pause)")
	# never negative
	var c3 := CooldownTimer.new(0.24)
	for i in 100:
		c3.tick(0.7)
	t.check(c3.time_left() == 0.0 and c3.is_ready(), "4W1 A3: time left never goes negative")
	# switching weapons keeps the running cooldown (one timer for the explorer)
	var c4 := CooldownTimer.new(0.24)
	c4.trigger(0.58)
	c4.tick(0.1)
	t.check(not c4.is_ready() and absf(c4.time_left() - 0.48) < 1e-5, "4W1 A3: a slow weapon's cooldown keeps running whatever is equipped next")
	t.check(absf(c4.fraction_left() - 0.48 / 0.58) < 1e-4, "4W1 A13: fraction_left for the HUD cooldown bar")


func _guardian_formula() -> void:
	var base := {"reference": 24.0, "weak_point_mult": 1.75}
	var ok := true
	var rows: Array = []
	for tier_value in [30.0, 52.0, 85.0]:
		for raw in [10.0, 30.0, 50.0]:
			var p := base.duplicate()
			p["tier_value"] = tier_value
			var d: float = WeaponCombat4W.guardian_hit(raw, p).damage
			var exp_d: float = raw * tier_value / 24.0
			rows.append("%d/%d=%.2f" % [int(raw), int(tier_value), d])
			if absf(d - exp_d) > 1e-4:
				ok = false
	t.check(ok, "4W1 A2: Guardian damage = raw x tier / 24 for raw 10 / 30 / 50 at tiers 30 / 52 / 85", str(rows))
	var p1 := {"tier_value": 30.0, "reference": 24.0, "weak_point_mult": 1.75}
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(24.0, p1).damage, 30.0), "4W1 A2: one Pulse Rifle shot (24) = the old tier value 30")
	var pw := p1.duplicate()
	pw["weak_point"] = true
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(24.0, pw).damage, 52.5), "4W1 A5: weak point x1.75 applied once (52.5)")
	pw["weak_point_bonus"] = 0.25
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(48.0, pw).damage, 48.0 * 1.25 * 1.75 * 1.25), "4W1 A5: Crystal Lance weak point = 1.75 x 1.25 (one Guardian bonus, no 4S 1.65 on top)")
	var pa := p1.duplicate()
	pa["armor"] = 0.65
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(24.0, pa).damage, 19.5), "4W1 A2: Kryolith armour 0.65 (19.5)")
	pa["armor_pen"] = 0.4
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(24.0, pa).damage, 30.0 * (0.65 + 0.35 * 0.4)), "4W1 A5: armour penetration 0.4 -> factor 0.79")
	pa["armor_ignored"] = true
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(24.0, pa).damage, 30.0), "4W1 A2: armour ignored while the weak point is open / after a scan")
	t.check(is_equal_approx(WeaponCombat4W.guardian_hit(0.2, p1).damage, WeaponCombat4W.MIN_GUARDIAN_HIT)
		and is_equal_approx(WeaponCombat4W.guardian_hit(-50.0, p1).damage, WeaponCombat4W.MIN_GUARDIAN_HIT),
		"4W1 A2: floor 1 per delivery (was 5 per call), negative raw is not healing")
	# order independence of the multiplicative chain (no hidden double application)
	var pall := {"tier_value": 52.0, "reference": 24.0, "weak_point": true, "weak_point_mult": 1.75, "weak_point_bonus": 0.25, "armor": 0.65, "armor_pen": 0.4}
	var r: Dictionary = WeaponCombat4W.guardian_hit(30.0, pall)
	t.check(is_equal_approx(float(r.damage), 30.0 * 52.0 / 24.0 * 1.75 * 1.25 * 0.79) and bool(r.armored),
		"4W1 A2: modifier order tier -> weak point -> armour, each once (%.2f)" % float(r.damage))


func _creature_units() -> void:
	var carry := 0.0
	var total := 0
	for i in 24:
		var cu := WeaponCombat4W.creature_units(24.0, 24.0, 1.0, carry)
		total += int(cu[0])
		carry = float(cu[1])
		if int(cu[0]) != 1:
			total = -999
	t.check(total == 24, "4W1 A2: the Pulse Rifle still deals exactly 1 per shot to ordinary creatures (24 shots = 24)")
	carry = 0.0
	total = 0
	var mx := 0.0
	for i in 100:
		var cu := WeaponCombat4W.creature_units(65.0, 24.0, 1.0, carry)
		total += int(cu[0])
		carry = float(cu[1])
		mx = maxf(mx, carry)
	t.check(total == int(floor(100.0 * 65.0 / 24.0)) and mx < 1.0, "4W1 A4: a 5-pellet point-blank shotgun trigger averages 65/24 = 2.71 units, carry < 1 (%d in 100)" % total)
	var cu0 := WeaponCombat4W.creature_units(5.0, 24.0, 1.0, 0.0)
	t.check(int(cu0[0]) == 0 and is_equal_approx(float(cu0[1]), 5.0 / 24.0), "4W1 A4: a weak far pellet is carried, not rounded up to 1")
	var cu1 := WeaponCombat4W.creature_units(48.0, 24.0, 1.0, 0.0)
	t.check(int(cu1[0]) == 2, "4W1 A2: Crystal Lance (48) = 2 units per hit")


func _effects_follow_weapon() -> void:
	var gs := _fresh_with_all_weapons()
	var g4r: GuardianProgression4R = gs.guardian4r
	g4r.select_guardian_equipment("venom_pulse_weapon")
	t.check(g4r.active_weapon == "venom_pulse_weapon", "4W1 A5: Venom selected as the Guardian weapon")
	t.check(WeaponCombat4W.guardian_weapon_effects(g4r, "pulse_rifle").is_empty()
		and WeaponCombat4W.guardian_weapon_effects(g4r, "plasma_shotgun").is_empty(),
		"4W1 A5: firing the Pulse Rifle / Shotgun with Venom selected carries no Venom effects (was: +16 and DoT on every weapon)")
	var fx := WeaponCombat4W.guardian_weapon_effects(g4r, "venom_pulse_weapon")
	t.check(is_equal_approx(float(fx.get("dot_dps", 0.0)), 8.0) and is_equal_approx(float(fx.get("fire_rate_mult", 0.0)), 1.10),
		"4W1 A5: firing Venom carries dot 8/s and fire rate x1.10")
	var fxl := WeaponCombat4W.guardian_weapon_effects(g4r, "crystal_resonance_weapon")
	t.check(is_equal_approx(float(fxl.get("weak_point_bonus", 0.0)), 0.25), "4W1 A5: firing the Lance carries its weak-point bonus even when another Guardian weapon is selected")
	var gs3 := GameState1B.new(ContentDB.load_default())
	t.check(gs3.guardian4r.weapon_effects_for("venom_pulse_weapon").is_empty(), "4W1 A5: no effects before the Guardian weapon is crafted")


func _underwater_once() -> void:
	var gs := _fresh_with_all_weapons()
	var s4s: SandboxState4S = gs.s4s
	var dry := s4s.effective_damage("tidal_pulse_weapon", 6.0, false, false)
	var wet := s4s.effective_damage("tidal_pulse_weapon", 6.0, false, true)
	t.check(is_equal_approx(dry, 25.0) and absf(wet - 33.75) <= 0.051, "4W1 A5: Tidal +35%% underwater applied once (%.1f -> %.1f)" % [dry, wet])
	var rifle_wet := s4s.effective_damage("pulse_rifle", 6.0, false, true)
	t.check(is_equal_approx(rifle_wet, 24.0), "4W1 A5: no underwater bonus for other weapons")


func _shotgun_semantics() -> void:
	var gs := _fresh_with_all_weapons()
	var s4s: SandboxState4S = gs.s4s
	var w := s4s.weapon_def("plasma_shotgun")
	t.check(int(w.pellets) == 5 and is_equal_approx(float(w.base_damage), 15.0), "4W1 A4: shotgun data: 5 pellets, base_damage 15 PER PELLET (4W-05B)")
	t.check(is_equal_approx(s4s.effective_damage("plasma_shotgun", 2.0), 15.0) and is_equal_approx(s4s.effective_damage("plasma_shotgun", 4.2), 15.0),
		"4W1 A4: full pellet damage up to the 4.2 m falloff start")
	var far_d := s4s.effective_damage("plasma_shotgun", 7.5)
	t.check(absf(far_d - 6.75) <= 0.051, "4W1 A4: 45 percent at the 7.5 m maximum range (15 x 0.45 = 6.75, snapped to 0.1: %.1f)" % far_d)
	t.check(absf(s4s.weapon_paper_dps("plasma_shotgun") - 75.0 / 0.58) < 0.01 and absf(s4s.weapon_paper_dps("pulse_rifle") - 100.0) < 0.01,
		"4W1 A4: paper DPS shotgun %.1f vs rifle %.1f (close-range premium)" % [s4s.weapon_paper_dps("plasma_shotgun"), s4s.weapon_paper_dps("pulse_rifle")])
