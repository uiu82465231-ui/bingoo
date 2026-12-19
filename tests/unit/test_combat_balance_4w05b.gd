extends RefCounted
## Phase 4W-05B combat balance rule checks. They run the real data (sandbox_4s.json, guardians_4r.json), the real
## SandboxState4S.effective_damage / WeaponCombat4W formulas and the real CreatureVenom status node on a real PrototypeEnemy
## (scene instance under the runner root, real physics frames). No formula is copied: expected values are written out from data.
##   D. Data: shotgun has no knockback claim, Venom / Tidal bases and their UI bonuses agree, field classes hold.
##   V. Venom on ordinary hostile creatures: tick, refresh without stacking, cleanup on death, eligibility, no armour twice.
##   C. Crystal weak point multiplies exactly once; Tidal underwater bonus exactly once and land / water bands.

const ENEMY_SCENE := preload("res://scenes/actors/prototype_enemy.tscn")
var t


func run(runner) -> void:
	t = runner
	_data_rules()
	_band_rules()
	_crystal_weak_point_once()
	_bio_call_sites()
	_difficulty_consumers()
	await _venom_creature_rules()


func _fresh() -> GameState1B:
	var gs := GameState1B.new(ContentDB.load_default())
	for gid in ["vespara", "kryolith", "neravoss"]:
		gs.guardian4r.attuned[gid] = true
	for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		gs.s4s.owned_weapons[wid] = true
	for wid in ["venom_pulse_weapon", "crystal_resonance_weapon", "tidal_pulse_weapon"]:
		gs.guardian4r.crafted_tech[wid] = true
	return gs


func _data_rules() -> void:
	var gs := _fresh()
	var s4s := gs.s4s
	var sg := s4s.weapon_def("plasma_shotgun")
	t.check(String(sg.get("status_effect", "")) != "knockback" and not String(sg.get("desc", "")).to_lower().contains("knocks back")
		and String(sg.get("desc", "")).contains("no knockback"),
		"4W-05B D1: Plasma Shotgun no longer claims knockback (StaticBody3D targets cannot be pushed safely; class D, claim removed)")
	t.check(int(sg.base_damage) == 15 and int(s4s.weapon_def("venom_pulse_weapon").base_damage) == 26 and int(s4s.weapon_def("tidal_pulse_weapon").base_damage) == 25
		and int(s4s.weapon_def("pulse_rifle").base_damage) == 24,
		"4W-05B D2: tuned bases (shotgun 15 / Venom 26 / Tidal 25); Pulse Rifle reference unchanged at 24")
	var g4r := gs.guardian4r
	var rec_v: Dictionary = g4r._recipe_by_id.get("venom_pulse_weapon", {})
	var rec_t: Dictionary = g4r._recipe_by_id.get("tidal_pulse_weapon", {})
	t.check(int(rec_v.effects.damage_bonus) == int(s4s.weapon_def("venom_pulse_weapon").base_damage) - 24
		and int(rec_t.effects.damage_bonus) == int(s4s.weapon_def("tidal_pulse_weapon").base_damage) - 24,
		"4W-05B D3: Guardian recipe UI bonus equals the real base difference over the Pulse Rifle (+2 / +1)")
	t.check(String(rec_v.get("desc", "")).contains("+2") and String(rec_t.get("desc", "")).contains("+1") and String(rec_t.get("desc", "")).contains("+35%"),
		"4W-05B D4: recipe descriptions state the real numbers")
	# field classes: no weapon uses a status that the pipeline does not implement
	var bad := []
	for wid in ["pulse_rifle", "plasma_shotgun", "crystal_resonance_weapon", "venom_pulse_weapon", "arc_blaster", "plasma_blade", "tidal_pulse_weapon"]:
		var se := String(s4s.weapon_def(wid).get("status_effect", "none"))
		if se == "knockback":
			bad.append(wid)
	t.check(bad.is_empty(), "4W-05B D5: no weapon carries the unimplemented knockback status", str(bad))
	t.check(int(s4s.weapon_def("arc_blaster").get("chain_hops", 0)) >= 1 and int(s4s.weapon_def("arc_blaster").get("chain_hops", 0)) <= 3,
		"4W-05B D6: Arc chain stays bounded (chain_hops %d)" % int(s4s.weapon_def("arc_blaster").get("chain_hops", 0)))


## Theoretical sustained output on one unarmoured target (raw per second), relative to the Pulse Rifle = 100 %.
func _rate(gs: GameState1B, wid: String, dist: float, underwater := false) -> float:
	var s4s := gs.s4s
	var fx := WeaponCombat4W.guardian_weapon_effects(gs.guardian4r, wid)
	var interval := WeaponCombat4W.effective_interval_s(s4s.weapon_def(wid), float(fx.get("fire_rate_mult", 1.0)))
	var pellets := maxi(1, int(s4s.weapon_def(wid).get("pellets", 1)))
	var raw := s4s.effective_damage(wid, dist, false, underwater) * pellets
	return raw / interval + float(fx.get("dot_dps", 0.0))


func _band_rules() -> void:
	var gs := _fresh()
	var pulse := _rate(gs, "pulse_rifle", 4.0)
	var tidal_land := _rate(gs, "tidal_pulse_weapon", 4.0) / pulse * 100.0
	var tidal_wet := _rate(gs, "tidal_pulse_weapon", 4.0, true) / pulse * 100.0
	var venom := _rate(gs, "venom_pulse_weapon", 4.0) / pulse * 100.0
	t.check(tidal_land >= 95.0 and tidal_land <= 125.0, "4W-05B C1: Tidal on land %.0f%% of Pulse (band 95-125)" % tidal_land)
	t.check(tidal_wet >= 135.0 and tidal_wet <= 170.0, "4W-05B C2: Tidal underwater %.0f%% of Pulse (band 135-170)" % tidal_wet)
	t.check(venom >= 110.0 and venom <= 135.0, "4W-05B C3: Venom sustained incl. 8/s burn %.0f%% of Pulse (band 110-135)" % venom)
	var wet := gs.s4s.effective_damage("tidal_pulse_weapon", 4.0, false, true)
	t.near(wet, 25.0 * 1.35, 0.051, "4W-05B C4: Tidal underwater bonus applied once (25 x 1.35)")
	t.near(gs.s4s.effective_damage("venom_pulse_weapon", 4.0, false, true), 26.0, 0.001, "4W-05B C5: no underwater bonus for Venom")


func _crystal_weak_point_once() -> void:
	var gs := _fresh()
	# The production raw hit never pre-applies a weak point: player_controller passes weak_point=false and GuardianBoss.take_hit
	# applies the Guardian weak-point multiplier (1.75 x (1 + Lance bonus 0.25)) exactly once. The sandbox_4s per-weapon
	# weak_point_multiplier field is only read by that unused argument (class C, descriptive).
	var src := FileAccess.get_file_as_string("res://scripts/player/player_controller.gd")
	t.check(src.contains("return s4s.effective_damage(wid, dist, false, diving, hop)") and src.count("effective_damage(") == 2,
		"4W-05B C6: the one production raw-hit call passes weak_point=false (no pre-applied weak point)")
	var raw := gs.s4s.effective_damage("crystal_resonance_weapon", 6.0, false, false)
	var fx := WeaponCombat4W.guardian_weapon_effects(gs.guardian4r, "crystal_resonance_weapon")
	var r := WeaponCombat4W.guardian_hit(raw, {"tier_value": 30.0, "reference": 24.0, "weak_point": true, "weak_point_mult": 1.75,
		"weak_point_bonus": float(fx.get("weak_point_bonus", 0.0)), "armor": 1.0})
	t.near(float(r.damage), 48.0 * 30.0 / 24.0 * 1.75 * 1.25, 0.01, "4W-05B C7: Lance weak-point hit = 48 x 30/24 x 1.75 x 1.25 once (%.2f)" % float(r.damage))


## Brood Carapace bio_resist reaches only the approved biological sources (static guard; the HP effect is measured in the scene QA).
func _bio_call_sites() -> void:
	t.check(GuardianBoss.BIO_ATTACKS == ["spore_bloom"], "4W-05B K4: only Guardian spore_bloom is biological (claws stay physical)")
	var spores := _hazard_event("underground_l2", "spore_gas")
	var volcano := _hazard_event("underground_l4", "volcanic_gas")
	var heat := _hazard_event("underground_l4", "thermal_heat")
	var suffocation := _hazard_event("underground_l4", "", 0.0)
	t.check(spores.get("hazard_dmg") == 1 and spores.get("hazard_bio") == true
		and volcano.get("hazard_dmg") == 1 and volcano.get("hazard_bio") == false
		and heat.get("hazard_dmg") == 1 and heat.get("hazard_bio") == false
		and suffocation.get("hazard_dmg") == 1 and suffocation.get("hazard_bio") == false,
		"4W-05B K5: underground hazard is biological only for spores (not volcanic gas, heat or oxygen loss)")
	var space_spores := _hazard_event("underground_l2", "spore_gas", 0.0, false)
	var space_air := _hazard_event("underground_l4", "", 0.0, false)
	t.check(space_spores.get("hazard_dmg") == 1 and space_spores.get("hazard_bio") == true
		and space_air.get("hazard_dmg") == 0,
		"4W-05B K5b: shared suit oxygen leaves underground biology intact and is handled independently")
	var fl := FileAccess.get_file_as_string("res://scripts/world/forest_landing.gd")
	t.check(fl.contains("player.take_hit(int(ev.oxygen_dmg), player.global_position)") and fl.contains("player.take_hit(int(ev.pressure_dmg), player.global_position)")
		and fl.contains('player.take_hit(int(_db.tune("thorns.damage", 1)), player.global_position)'),
		"4W-05B K6: oxygen, pressure and thorn damage pass no bio flag")
	var gs := _fresh()
	gs.guardian4r.crafted_tech["brood_carapace_armor"] = true
	gs.guardian4r.select_guardian_equipment("brood_carapace_armor")
	t.check(is_equal_approx(gs.guardian4r.armor_bio_resist(), 0.35) and is_equal_approx(gs.guardian4r.armor_damage_reduction(), 0.22),
		"4W-05B K7: Brood Carapace keeps bio_resist 0.35 and 22%% reduction")


func _hazard_event(layer: String, kind: String, oxygen := 100.0, simulate_oxygen := true) -> Dictionary:
	var gs := _fresh()
	gs.ug.enter_layer(layer)
	gs.ug.ug_oxygen = oxygen
	var pos := Vector3(1000.0, 0.0, 1000.0)
	for zone: Dictionary in gs.ug.current_spec().get("hazard_zones", []):
		if zone.kind == kind:
			var center := (zone.rect as Rect2).get_center()
			pos = Vector3(center.x, 0.0, center.y)
			return gs.ug.tick(14.0, pos, false, false, false, false, gs.uw, false, simulate_oxygen)
	if kind.is_empty():
		return gs.ug.tick(14.0, pos, false, false, false, false, gs.uw, false, simulate_oxygen)
	return {}


## Every Explorer / Standard / Hardcore parameter has a runtime consumer and the profiles order the challenge.
func _difficulty_consumers() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/game/guardian_attacks_4w.gd") + FileAccess.get_file_as_string("res://scripts/world/guardian_boss.gd")
	var missing := []
	for k in ["telegraph_mult", "recover_mult", "gap_mult", "turn_rate_mult", "hazard_count_delta", "hazard_duration_mult", "damage_cap", "heavy_damage_add"]:
		if src.count('"%s"' % k) < 1:
			missing.append(k)
	t.check(missing.is_empty(), "4W-05B Y1: all eight difficulty parameters are read by GuardianAttacks4W / GuardianBoss", str(missing))
	var ex := GuardianAttacks4W.profile("explorer")
	var hc := GuardianAttacks4W.profile("hardcore")
	t.check(float(ex.telegraph_mult) > 1.0 and float(hc.telegraph_mult) < 1.0 and int(hc.hazard_count_delta) > 0 and int(ex.damage_cap) == 1
		and int(hc.heavy_damage_add) > 0, "4W-05B Y2: Explorer is gentler, Hardcore harder (telegraph, hazards, damage)")


func _spawn_bug(root: Node) -> PrototypeEnemy:
	var en := ENEMY_SCENE.instantiate() as PrototypeEnemy
	en.ai_enabled = false
	root.add_child(en)
	en.global_position = Vector3(0.0, 0.0, -400.0)
	return en


func _venom_creature_rules() -> void:
	var root: Node = t.root
	var en := _spawn_bug(root)
	await t.physics_frames(2)
	en.max_hp = 1000
	en.hp = 1000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	# V1 one application: 8/s for 3 s = 24 raw = 1.0 creature unit at reference 24 -> exactly 1 unit, 6 ticks, then freed
	var v := CreatureVenom.apply_to(en, 8.0, 24.0, 1.0)
	t.check(v != null and CreatureVenom.find_on(en) == v, "4W-05B V1: Venom burn attaches to a hostile bug")
	await t.physics_frames(200)
	t.check(v == null or not is_instance_valid(v), "4W-05B V2: the burn frees itself after 3 s")
	t.check(en.hp == 999, "4W-05B V3: one burn = 6 ticks x 4 raw = 24 raw = 1 creature unit (hp %d)" % en.hp)
	# V4 refresh, no stacking: re-apply at 1 s -> duration runs to 4 s -> 8 ticks = 32 raw; two nodes never exist
	en.hp = 1000
	en.set_meta(WeaponCombat4W.CARRY_META, 0.0)
	var v1 := CreatureVenom.apply_to(en, 8.0, 24.0, 1.0)
	await t.physics_frames(60)
	var v2 := CreatureVenom.apply_to(en, 8.0, 24.0, 1.0)
	var count := 0
	for c in en.get_children():
		if c is CreatureVenom:
			count += 1
	t.check(v1 == v2 and count == 1, "4W-05B V4: a second hit refreshes the same burn (no stack, %d node)" % count)
	await t.physics_frames(260)
	t.check(not is_instance_valid(v1), "4W-05B V5: refreshed burn ends 3 s after the last hit")
	var carry := float(en.get_meta(WeaponCombat4W.CARRY_META, 0.0))
	t.check(en.hp == 999 and absf(carry - 32.0 / 24.0 + 1.0) < 0.01,
		"4W-05B V6: refresh = 8 ticks = 32 raw -> 1 unit dealt + 0.33 carried (hp %d carry %.2f)" % [en.hp, carry])
	# V7 a stronger rate wins, never the sum
	var v3 := CreatureVenom.apply_to(en, 4.0, 24.0, 1.0)
	CreatureVenom.apply_to(en, 8.0, 24.0, 1.0)
	CreatureVenom.apply_to(en, 6.0, 24.0, 1.0)
	t.check(is_equal_approx(v3.dps, 8.0), "4W-05B V7: the stronger rate is kept, rates never add (%.1f)" % v3.dps)
	# V8 death cleans up the burn and stops ticks
	en.apply_shot(en.hp)
	await t.physics_frames(3)
	t.check(not is_instance_valid(v3) and en.hp == 0, "4W-05B V8: the burn is removed when the creature dies")
	t.check(CreatureVenom.apply_to(en, 8.0, 24.0, 1.0) == null, "4W-05B V9: no burn on a dead creature")
	# V10 passive wildlife is not eligible
	var wb := WildlifeBody.new()   # not added to a scene: eligibility is a class rule
	t.check(not CreatureVenom.is_eligible(wb) and CreatureVenom.apply_to(wb, 8.0, 24.0, 1.0) == null,
		"4W-05B V10: passive wildlife (plain WildlifeBody) never takes a Venom burn")
	var hw := WildlifeBody.new()
	hw.combat_hostile = true
	t.check(CreatureVenom.is_eligible(hw) and CreatureVenom.is_hostile_creature(hw), "4W-05B V10b: wildlife flagged combat_hostile (cave hunters, lantern stalker, Crystal Guardian, AETHRON drones) is eligible")
	hw.free()
	var srcs := ""
	for f in ["res://scripts/world/underground_controller.gd", "res://scripts/world/underwater_zone.gd", "res://scripts/world/crystal_guardian.gd", "res://scripts/world/aethron_boss.gd"]:
		srcs += FileAccess.get_file_as_string(f)
	t.check(srcs.count(".combat_hostile = ") == 4 and srcs.contains('combat_hostile = int(cdef.get("damage", 1)) > 0'),
		"4W-05B V10c: combat_hostile is set at exactly the four attacking-creature spawn sites (frontier / cave / wetland wildlife stay passive)")
	var e4o := Enemy4O.new()
	t.check(CreatureVenom.is_eligible(e4o), "4W-05B V11: Phase 4O hostiles are eligible")
	e4o.free()
	# V12 true pause freezes the burn
	var en2 := _spawn_bug(root)
	await t.physics_frames(2)
	en2.max_hp = 1000
	en2.hp = 1000
	var vp := CreatureVenom.apply_to(en2, 48.0, 24.0, 1.0)   # 1 unit per 0.5 s tick
	t.root.get_tree().paused = true
	await t.physics_frames(120)
	var paused_hp := en2.hp
	var paused_left := vp.left
	t.root.get_tree().paused = false
	t.check(paused_hp == 1000 and is_equal_approx(paused_left, WeaponCombat4W.DOT_DURATION_S),
		"4W-05B V12: true pause freezes the burn (hp %d, left %.2f)" % [paused_hp, paused_left])
	await t.physics_frames(200)
	t.check(en2.hp == 994, "4W-05B V13: after pause the burn finishes its 6 ticks (hp %d)" % en2.hp)
	en.queue_free()
	en2.queue_free()
	wb.free()
	await t.physics_frames(2)
