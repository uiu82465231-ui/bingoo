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

## Status
B0 PARTIAL: measurement recorded; B1-B3 not started (blocked on the missing master specification).
