# STARLiT — Phase 4W-01A: Weapon Balance (before / after, measured)

All numbers are **measured** in the real game scene (headless Godot 4.7.2, `--fixed-fps 60` unless noted) with
`tools/qa/measure_weapons_4w1.gd`: real `fire_at` calls, real rays, real Guardians / enemies; nothing is set by hand during a
measurement window. Before = `95243c2`, after = this branch. Raw data: `docs/data/weapon_measure_4w1_before.json`,
`..._after.json`, CSV `docs/data/weapon_measure_4w1_compare.csv`. Regenerate the tables with
`python3 tools/qa/compare_weapons_4w1.py docs/data/weapon_measure_4w1_before.json docs/data/weapon_measure_4w1_after.json`.

"trigger DPS" = damage per trigger × triggers per second (sustained fire, no reload, no misses unless stated).
"Ordinary enemy" values are in **HP units** (the 1B PrototypeEnemy has 5 HP; the rifle does 1 per shot by design).

## Key changes in one line each

- Every weapon used to fire at 250 ms. Now each fires at its own data interval (240–580 ms) with the 4R fire-rate multiplier.
- Shotgun on Guardians: 150 per trigger (5 × flat 30) at 4 / s → 81.25 at 1.72 / s (600 → 149 DPS point blank).
- Ordinary creatures: non-starter weapons dealt their raw `base_damage` as HP units (Lance 48 HP on a 5-HP enemy). Now they are scaled to the rifle (Lance 2 units).
- The Pulse Rifle fired while Venom was the selected Guardian weapon did 46 + Venom. Now it does 30 and applies no Venom.


**Vespara (large target, armour 1.0), 4 m (Blade 2.6 m)**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 30.0 -> 30.0 | 120.0 -> 125.0 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 150.0 -> 81.25 | 600.0 -> 149.0 | 0.0 |
| Crystal Resonance Lance | 460 | 250.0 -> 460.3 | 4.0 -> 2.17 | 54.0 -> 60.0 | 216.0 -> 140.0 | 0.0 |
| Venom Pulse Rifle | 240 | 250.0 -> 218.5 | 4.0 -> 4.58 | 46.0 -> 47.5 | 184.0 -> 221.7 | 48.0 |
| Arc Blaster | 340 | 250.0 -> 340.2 | 4.0 -> 2.94 | 30.0 -> 32.5 | 120.0 -> 97.5 | 0.0 |
| Plasma Blade | 280 | 250.0 -> 280.2 | 4.0 -> 3.57 | 30.0 -> 45.0 | 120.0 -> 165.0 | 0.0 |
| Tidal Pulse Cannon | 240 | 250.0 -> 208.9 | 4.0 -> 4.79 | 50.0 -> 52.5 | 200.0 -> 253.8 | 0.0 |

**Vespara, weak point open**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 52.5 -> 52.5 | 210.0 -> 218.8 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 262.5 -> 142.19 | 1050.0 -> 260.7 | 0.0 |
| Crystal Resonance Lance | 460 | 250.0 -> 460.3 | 4.0 -> 2.17 | 95.63 -> 131.25 | 382.5 -> 306.3 | 0.0 |
| Venom Pulse Rifle | 240 | 250.0 -> 218.5 | 4.0 -> 4.58 | 68.5 -> 83.13 | 274.0 -> 387.9 | 48.0 |
| Arc Blaster | 340 | 250.0 -> 340.2 | 4.0 -> 2.94 | 52.5 -> 56.88 | 210.0 -> 170.6 | 0.0 |
| Plasma Blade | 280 | 250.0 -> 280.2 | 4.0 -> 3.57 | 52.5 -> 78.75 | 210.0 -> 288.8 | 0.0 |
| Tidal Pulse Cannon | 240 | 250.0 -> 208.9 | 4.0 -> 4.79 | 72.5 -> 91.88 | 290.0 -> 444.1 | 0.0 |

**Ordinary enemy (1B PrototypeEnemy), static, 4 m (Blade 2.4 m) - HP units**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 1.0 -> 1.0 | 4.0 -> 4.2 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 33.0 -> 1.55 | 132.0 -> 2.8 | 0.0 |
| Crystal Resonance Lance | 460 | 250.0 -> 460.3 | 4.0 -> 2.17 | 48.0 -> 2.0 | 192.0 -> 4.7 | 0.0 |
| Venom Pulse Rifle | 240 | 250.0 -> 218.5 | 4.0 -> 4.58 | 38.0 -> 1.61 | 152.0 -> 7.5 | 0.0 |
| Arc Blaster | 340 | 250.0 -> 340.2 | 4.0 -> 2.94 | 26.0 -> 1.06 | 104.0 -> 3.2 | 0.0 |
| Plasma Blade | 280 | 250.0 -> 280.2 | 4.0 -> 3.57 | 36.0 -> 1.5 | 144.0 -> 5.5 | 0.0 |
| Tidal Pulse Cannon | 240 | 250.0 -> 208.9 | 4.0 -> 4.79 | 42.0 -> 1.76 | 168.0 -> 8.5 | 0.0 |

**Ordinary enemy moving 2 m/s sideways - HP units**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 1.0 -> 1.0 | 4.0 -> 4.2 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 33.0 -> 1.64 | 132.0 -> 3.0 | 0.0 |
| Crystal Resonance Lance | 460 | 250.0 -> 460.3 | 4.0 -> 2.17 | 48.0 -> 2.0 | 192.0 -> 4.7 | 0.0 |
| Venom Pulse Rifle | 240 | 250.0 -> 218.5 | 4.0 -> 4.58 | 38.0 -> 1.57 | 152.0 -> 7.3 | 0.0 |
| Arc Blaster | 340 | 250.0 -> 340.2 | 4.0 -> 2.94 | 26.0 -> 1.11 | 104.0 -> 3.3 | 0.0 |
| Plasma Blade | 280 | 250.0 -> 280.2 | 4.0 -> 3.57 | 36.0 -> 1.5 | 144.0 -> 5.5 | 0.0 |
| Tidal Pulse Cannon | 240 | 250.0 -> 208.9 | 4.0 -> 4.79 | 42.0 -> 1.72 | 168.0 -> 8.3 | 0.0 |

**Kryolith (armour 0.65), 4 m**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 17.06 -> 17.94 | 68.3 -> 74.8 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 96.69 -> 49.58 | 386.8 -> 90.9 | 0.0 |
| Crystal Resonance Lance | 460 | 250.0 -> 460.3 | 4.0 -> 2.17 | 35.1 -> 47.4 | 140.4 -> 110.6 | 0.0 |

**Neravoss underwater (armour 0.85), 4 m**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 24.44 -> 24.48 | 97.8 -> 102.0 | 0.0 |
| Tidal Pulse Cannon | 240 | 250.0 -> 208.9 | 4.0 -> 4.79 | 54.98 -> 58.56 | 219.9 -> 283.1 | 0.0 |
| Plasma Shotgun | 580 | 250.0 -> 580.0 | 4.0 -> 1.72 | 127.5 -> 66.45 | 510.0 -> 121.8 | 0.0 |

**Pulse Rifle fired while Venom is the selected Guardian weapon**

| Weapon | data ms | interval ms before -> after | shots/s before -> after | dmg/trigger before -> after | trigger DPS before -> after | DoT during fire (after) |
|---|---:|---|---|---|---|---:|
| Pulse Rifle | 240 | 250.0 -> 240.3 | 4.0 -> 4.16 | 46.0 -> 30.0 | 184.0 -> 125.0 | 0.0 |

**Shotgun vs distance, Vespara**

| Distance m | dmg/trigger before -> after | triggers that hit (after) | trigger DPS before -> after |
|---:|---|---|---|
| 1.5 | 150.0 -> 81.25 | 11 / 11 | 600.0 -> 149.0 |
| 3.0 | 150.0 -> 81.25 | 11 / 11 | 600.0 -> 149.0 |
| 4.2 | 150.0 -> 81.25 | 11 / 11 | 600.0 -> 149.0 |
| 6.0 | 90.0 -> 42.88 | 11 / 11 | 360.0 -> 78.6 |
| 7.4 | 90.0 -> 30.88 | 11 / 11 | 360.0 -> 56.6 |

**Shotgun vs distance, ordinary enemy (HP units)**

| Distance m | dmg/trigger before -> after | triggers that hit (after) | trigger DPS before -> after |
|---:|---|---|---|
| 1.5 | 55.0 -> 2.73 | 11 / 11 | 220.0 -> 5.0 |
| 3.0 | 33.0 -> 1.64 | 11 / 11 | 132.0 -> 3.0 |
| 4.2 | 33.0 -> 1.64 | 11 / 11 | 132.0 -> 3.0 |
| 6.0 | 8.05 -> 0.33 | 3 / 9 | 25.5 -> 0.5 |
| 7.4 | 6.0 -> 0.33 | 3 / 9 | 21.0 -> 0.5 |

## Guardian real-input fights (A7)

Harness: `tests/qa/test_guardian_real_4v3_qa.gd` (`weapon=<id>` argument added in 4W-01A). The agent walks, aims and fires with
real input events. Nothing is edited during combat: no HP or boss-HP edits, no infinite oxygen, no invulnerability, no debug kill,
no cooldown reset, no teleport, no healing (healing used = 0 in every run). Setup **fixtures**, done before the fight and labelled
as such in the output: craft the weapon from granted materials, and set the other Guardians' attunement so the target can be
fought. Guardian HP and AI are unchanged from 95243c2.

| Fight (dodge agent) | First clear | Player damage taken | Rematch |
|---|---|---|---|
| Vespara, Pulse Rifle (starter) | won 6.05 s (before 6.78 s), 99 DPS | 0 | 6.77 s |
| Kryolith, Pulse Rifle | won 8.92 s (before 10.3 s), 101 DPS | 2 | 10.12 s |
| Neravoss, Pulse Rifle | won 9.40 s (before 9.3 s), 128 DPS | 0 | 9.17 s |
| Vespara, Plasma Shotgun (upgraded) | won 6.68 s | 0 | 4.10 s |
| Kryolith, Plasma Shotgun | won 10.72 s | 1 | 8.60 s |
| Kryolith, Venom Pulse Rifle (Guardian-derived) | won 6.37 s | 0 | 5.50 s |
| Neravoss, Crystal Lance (Guardian-derived) | won 7.87 s | 0 | 7.87 s |
| Vespara, Arc Blaster | won 8.88 s | 0 | 5.82 s |

No-dodge agent (stands and shoots, starter rifle): Vespara won in 5.57 s (HP 5 → 4); Kryolith killed the player at 7.8 s;
Neravoss killed the player at 4.62 s. So the two later Guardians still require movement.

Rewards in every run: the first clear gives the Guardian Core once (one Core). A rematch gives rematch loot (+5 items) and no
second Core. Reloading keeps the items (13 items before and after the reload in the reward check). Energy Capsule rules are unchanged (4R tests green).
**UNVERIFIED:** Kryolith + Venom, the real E-press claim. The test agent's walk stopped 2.3 m short of the pedestal (it approached
from the west and the geometry blocked it), so the claim was not reached by real input. The claim, rematch and reload rules pass
in every other run and in QA R1–R8. This is a test-agent navigation issue, recorded for 4W-01B.

## Balance concerns (not changed here, for 4W-01B)

1. **Tidal Pulse Cannon is about 2× the rifle on land** (254 vs 125 trigger DPS on Vespara). Its `base_damage` 42 embeds the 4R
   +20, and the runtime fire-rate multiplier ×1.15 now applies as designed. Consider a land penalty or a lower base.
2. **Venom Pulse Rifle**: 222 trigger DPS + 8 dps DoT, about 1.8× the rifle. Same cause (base 38 embeds +16, plus ×1.10 rate).
3. Arc Blaster is below the rifle on a single target (97.5 vs 125). That is intended (crowd weapon, chains), but it has no niche against a Guardian.
4. Ordinary creatures die in 1–5 units, so per-weapon differences there are mostly cadence. A creature HP pass belongs with 4W-01B.
5. `energy_cost` is still not consumed when firing (no mandatory ammunition, per the brief).

Human combat feel: **NEEDS HUMAN REVIEW** (headless agents only; nothing here claims release readiness).
