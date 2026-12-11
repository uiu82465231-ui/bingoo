# Phase 4W-05B · Combat Balance — handoff

Branch `neon/starlit-4w05b-combat-balance`, base `cd8818a` (4W-05A, accepted as READY WITH CI RELIABILITY LIMITATIONS;
CI run `48686697404` attempt 2 on `47abe9b`). Base verified: remote SHA, ancestry of `47abe9b`, clean worktree.

## B0 · baseline measurement (static analysis of data + code; no gameplay change)

**Not available in this session:** the "4W-05B master specification" referred to by the brief is not in the repository and was
not supplied in this conversation. B0 therefore records measurements only. No balance target has been chosen; B1+ waits for that spec.

### Seven weapons (data `data/definitions/sandbox_4s.json`, paper DPS = base_damage x pellets / interval, before Guardian
equipment modifiers, distance falloff, weak point and armour)

| Weapon | dmg x pellets | interval ms | paper DPS | range | pattern | data `status_effect` | runtime consumer of the status effect |
|---|---|---|---|---|---|---|---|
| pulse_rifle | 24 x 1 | 240 | 100.0 | 14.0 | hitscan | none | - |
| plasma_shotgun | 13 x 5 | 580 | 112.1 | 7.5 | cone_spread | knockback | none found |
| crystal_resonance_weapon | 48 x 1 | 460 | 104.3 | 19.0 | beam | armor_pierce | via armor_penetration only |
| venom_pulse_weapon | 38 x 1 | 240 | 158.3 | 14.5 | venom_dot | venom_dot_8dps_3s | Guardian equipment `dot_dps` -> GuardianBoss only |
| arc_blaster | 26 x 1 | 340 | 76.5 | 13.0 | chain_arc | chain_lightning | chain_hops in PlayerController |
| plasma_blade | 36 x 1 | 280 | 128.6 | 3.4 | melee_arc | cleave_120deg | melee_arc pattern (string itself unused) |
| tidal_pulse_weapon | 42 x 1 | 240 | 175.0 | 15.0 | hydro_pulse | hydro_surge | underwater_35pct bonus only (string itself unused) |

### Findings (static; to be confirmed at runtime in B1)
1. **Data promises effects that nothing consumes.** No script reads the strings `knockback`, `cleave_120deg`, `hydro_surge`,
   `armor_pierce`, `chain_lightning`, nor the `environment_bonus` values `close_quarters`, `crowd_control`, `melee_dash`,
   `biological`. Some behaviour exists through other fields (cone pellets, melee arc, `chain_hops`, `armor_penetration`,
   `underwater_35pct`); the Plasma Shotgun's knockback has no implementation. `projectile_speed` has no consumer.
2. **Venom DoT reaches Guardians only.** `dot_dps` comes from the Vespara equipment effect and is applied by `GuardianBoss.apply_dot`;
   ordinary creatures, wildlife and AETHRON never receive it. The Venom Rifle's description promises a general 8/s DoT.
3. **No land / underwater trade-off.** The Tidal Pulse has the highest paper DPS (175) and no land penalty; its underwater
   +35 % only adds. Venom (158) is second. Neither has a drawback beyond its craft cost.
4. **Venom armour.** `brood_carapace_armor` gives `bio_resist 0.35` (consumed in `forest_landing.gd` / `player_controller.gd`, cave spore
   gas and Spore Bloom per its description). Whether it applies to Guardian venom attacks on the player is still to be measured.
5. **Guardian arena conflict.** Vespara's arena rect `(-14.4, -12.4, 8.0 x 6.6)` contains the Phase 2A Brood Mother nest drop point
   `(-11.1, -8.1)`; both encounters can share the clearing. Runtime behaviour when both are active is still to be measured.

## B0R · runtime baseline (fixture-based runtime measurement, production pipeline)

Tool: `tools/qa/combat_measure_4w05b.gd` (`--fixed-fps 60`, real held `shoot`, RMB lock through `click_orders.lock_target`,
`PlayerController.fire_at` -> `effective_damage` -> `apply_shot` / `take_hit`). 30 s windows of simulation time (8 s underwater: one breath).
Fixtures, labelled: target AI off; durable targets get a large HP pool; Guardian weapons crafted through the state; armoured Guardian =
Vespara with Kryolith's armour 0.65; weak point forced open; underwater = `UnderwaterState.enter_dive` at the Neravoss arena with oxygen
and HP restored before each weapon's window (not inside it). Guardian weapons fire faster than their data interval because their crafted
recipe carries `fire_rate_mult` (Venom 1.10 -> 218 ms, Tidal 1.15 -> 209 ms).

Ordinary target = `PrototypeEnemy` (1 unit = one Pulse Rifle hit; 1B bug HP 5). % = vs Pulse Rifle in the same condition.

| Weapon | interval s | ordinary units/s (best range) | % | at 6 m | TTK 5-HP bug | 3 clustered bugs, total units/s | Vespara neutral HP/s | armoured 0.65 | weak point open | Neravoss underwater HP/s (8 s) |
|---|---|---|---|---|---|---|---|---|---|---|
| Pulse Rifle | 0.240 | 4.17 | 100 | 4.17 | 0.98 s | 4.17 (1 target) | 125 | 81 | 219 | 89 |
| Plasma Shotgun | 0.580 | 4.67 (2 m) | 112 | 0.73 (18 %) | 6.4 s at 6 m | 4.67 (1 target) | 125 | 95 | 243 | 121 |
| Crystal Lance | 0.460 | 4.40 | 106 | 4.40 | 0.95 s | - | 132 | 104 | 289 | 123 |
| Venom Rifle | 0.218 | 7.27 | 174 | 7.27 | 0.68 s | - | 227 (DoT 8.7/s of it) | 162 | 391 | 200 |
| Arc Blaster | 0.340 | 3.20 | 77 | 3.20 | 1.38 s | 7.40 (96 / 54 / 72) = 178 % | 96 | 69 | 169 | 86 |
| Plasma Blade | 0.280 | 5.40 (2 m) | 130 | - | 0.87 s | 16.2 (162 each) = 389 % | 162 | 122 | 284 | 146 |
| Tidal Pulse | 0.209 | 8.40 | 202 | 8.40 | 0.45 s | 8.4 (1 target) | 252 | 186 | 441 | 307 (pulse 89: 344 %) |

Confirmed at runtime:
- Every attack cycle respects its interval (shots per 30 s = 30 / interval); each shotgun pellet counts once (2 m: 52 triggers x 5 x 13 / 24 = 140).
- Venom DoT runs on Guardians only and is not tier-scaled: 8 HP/s against the Pulse Rifle's 125 HP/s on Vespara; ordinary enemies get none.
- Tidal Pulse is the strongest weapon on land (202 %) and its underwater edge is 344 % of the Pulse Rifle underwater.
- Venom (174 %) is above its band (110-135 %); Shotgun close range (112 %) is just below its band (115-145 %).
- Arc chaining works (2 hops, decay 25 %); Plasma Blade's 120-degree arc already hits every target in front (multi 389 %).
- Underwater sustained fire is bounded by oxygen: a 30 s window drowned the explorer, which then respawned at the Clone Bay.

## Status
B0R complete (runtime baseline recorded). B1 next.
