# STARLiT — Bug Register (Phase 4V-III)

Continues BUG-REGISTER-4V-II (IDs 4V2-xx). New IDs here are 4V3-xx. States: OBSERVED / SUSPECTED / CONFIRMED.

## Status of the 4V-II rows

| ID | Now |
|---|---|
| 4V2-01 | CONFIRMED, fixed in 4V-II; the negative control claimed there was **run in 4V-III** and holds (empty row -> false, one ore -> true) |
| 4V2-02 | **fixed in 4V-III** for the player-input claims: floor / minimap QA, 4N QA, forest route test and camera / RMB / boss QA now use the real actions or a real mouse event (TESTING-4V-III) |
| 4V2-03 | resolved by documentation: `ClickOrders.place_order` kept, marked "not a player input path"; still called by two scene tests and the ClickOrders rule tests |
| 4V2-04 | fixed: AGENTS.md phase scope now says Explorer / Standard / Hardcore |

## New findings

| ID | Sev | State | SHA | Seed | Coordinates | Finding | Root cause | Fix | Regression test | Model |
|---|---|---|---|---|---|---|---|---|---|---|

| 4V3-01 | P2 | **CONFIRMED, fixed** | a6db069 (before) | 40291 | open ground (-30, 0, -14); river (-12.2, 0.035, 8.6) | Guardian gear's advertised effects did nothing: Thruster Mobility Module (+14 % speed), Titan Guard Armor (-5 %), Abyssal Pressure Suit (+25 % swim), Brood / Titan / Abyssal armour (-22 / -32 / -25 % damage taken), Kinetic Shield Module (-15 %) | the rules (`GuardianProgression4R.move_speed_mult`, `swim_speed_mult`, `armor_damage_reduction`) existed since 4R but had no caller outside tests; `player.speed_scale` was set only by thorns and `take_hit` ignored armour. Only `bonus_hp`, weapon, mining, harvest and oxygen effects were wired | `ForestLanding` sets `player.speed_scale` (x gear speed, swim / dive use the swim value) and `player.damage_reduction` each frame; `PlayerController.take_hit` absorbs the share with a carried fraction (HP is whole numbers: 100 hits of 1 take 78 HP with -22 %, never negative) | `tests/qa/test_audit_4v3_qa.gd` G (11 checks). Before: 6 pass / **5 fail** (x1.000 speed, scale 1.00 vs 1.25, 100 HP lost per 100 hits). After: 11 / 0 | Sonnet |
| 4V3-02 | P2 | CONFIRMED by caller count, **open, escalation** | a6db069 | n/a | n/a | other advertised Guardian item effects have no consumer: 4 industry items (`bio_power_bonus_pct` +25 %, `crystal_power_bonus_pct` +25 %, `battery_cap_bonus_pct` +25 %, `machine_speed_bonus_pct` +15 %), companion items (`companion_damage_mult` +30 %, stamina +25 %, armour 0.2), brood armour `bio_resist` 35 % | same: functions exist in `GuardianProgression4R`, no production caller. The industry ones need a hook inside `IndustryState` whose power step conserves energy in integer joules (4M / 4P QA, determinism); the companion damage is an integer, so +30 % needs a rounding rule | not fixed: would change 4M / 4P conservation tests and companion balance. Escalation package below | none yet | Neon / Opus |

### Escalation package 4V3-02 (industry + companion Guardian bonuses)

- **Problem:** crafting `advanced_bio_reactor`, `crystal_power_upgrade`, `advanced_energy_storage`, `industrial_cooling_module`, `companion_bio_harness` succeeds and spends Guardian materials, but nothing changes in play.
- **Repro:** read `crafted_tech` consumers: `grep -rn "bio_power_bonus_pct\|machine_speed_bonus_pct\|companion_damage_mult" scripts` finds only the definitions in `scripts/game/guardian_progression_4r.gd`.
- **Files:** `scripts/game/guardian_progression_4r.gd` (rules), `scripts/game/industry_state.gd` (`_gen_cap_j`, `_battery_cap`, machine step), `scripts/world/companion_controller.gd` `_attack_tick`.
- **Expected:** the stated bonus applies once, is removed when the item is not crafted, survives save / reload (`crafted_tech` is saved), and energy is still conserved exactly (`generated + discharged == used + charged`).
- **Acceptance:** a rule test per item (before / after output), 4M QA 314 / 0 and 4P QA 23 / 0 still green, determinism tests green, companion +30 % defined for integer damage (carry or round-up).
- **Failed attempts:** none; not tried, to avoid changing conservation tests inside a gameplay-QA phase.
