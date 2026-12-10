# Handoff · Phase 4W-02E · Companion lifecycle and environmental integrity

- Model: Claude Sonnet 5.5
- Base: `claude/starlit-4w02d-equipment-integration` @ `bab75ed` (CI run 48484342124 tested `0560213`; `bab75ed` differs
  from it only in `docs/HANDOFF-4W-02D.md`)
- Branch: `claude/starlit-4w02e-companion-integrity`

## Confirmed defects (reproduced on `bab75ed`: 36 of the new checks failed, commit E0)

| | Where / trigger | Expected | Actual | Cause |
|---|---|---|---|---|
| A morale decay | `CompanionState.tick_ms`, hunger 0, every physics frame | slow loss over time | 60 -> 0 within 10 s | -1 per call |
| B morale recovery | same line, fed companion | recovers with care | passive +1 never ran (needed a frame longer than 30 s). Feeding and the Habitat did work, so B was only partly true | `minutes > 0.5` |
| B2 habitat care | `CompanionAdvanced._habitat_minutes` | no recovery while hungry | +1 / min even at hunger 0 | no hunger condition |
| C labour | role work, habitat jobs, Processor Assistant | `time x efficiency` | fraction dropped every frame, so it depended on frame rate (20 s miner job: 32 000 or 32 200 of 32 670 ms) | `int(dt * eff)` |
| D water pressure | `CompanionState.env_check`, Abyssal Companion Suit crafted | no extra pressure gear needed (docs) | suit ignored for 4L creatures | no caller |
| E Python | `tests/qa/test_phase4v_qa.gd` on Windows | runs Python 3 | `python3` is the Store alias: 28 / 1 | hard-coded name |

## Morale rules now

| Companion | Condition | Rate |
|---|---|---|
| active, base worker, resting, breeding | hunger 0 | -0.1 / s |
| resting | hunger above 50 | +0.2 / s |
| creature in a Habitat (resting or working, right climate) | hunger above 50 | +1 / min (existing) |
| any, feeding | per food item | +10 preferred, +4 other (existing) |
| storage, downed | | no change |
| dead (Hardcore) | | never touched |

- Tuning: `morale_decay_per_s`, `morale_recovery_per_s`, `morale_care_hunger_min` in `creatures_4l.json`
  (`tools/data/make_creatures_4l.py`). Provisional, not final balance. The wrong-climate Habitat penalty is unchanged.
- Morale 0..100. It currently has no gameplay effect: only the companion panel reads it.
- No new save fields. Part points are kept in memory and dropped on load (under one point, either direction).
- There is no offline simulation and no gameplay pause in the game (menus do not pause it); a paused tree changes nothing.

30 / 60 / 120 Hz, exact whole-millisecond frames:

| Scenario | 10 s | 60 s | 300 s |
|---|---|---|---|
| starving, from 60 | 59 | 54 | 30 |
| fed and resting, from 20 | 22 | 32 | 80 |

Identical at all three rates. Through `GameState1B.tick` the 60 s result is within 1 point.

## Labour

`CompanionState.work_units(key, ms, rate)` carries the part millisecond (rate to 1/10000). Role work, habitat jobs and
the assistant match within 1 ms at 30 / 60 / 120 Hz. Six save / loads during 300 s of mining lose at most 6 ms and
never gain; one item per finished cycle. The carry is not saved.

**Not changed:** `IndustryLabor` and `IndustryState` run fixed 100 ms steps, so they do not depend on frame rate. They
still truncate per step (operator boost can lose up to about 2 % of the boost). Fixing it would add unsaved carry to
the factory simulation, which is exact across reloads today.

## Abyssal Companion Suit

One item, `pressure_companion_gear`, shown as "Abyssal Companion Suit". Earlier reports called its 20 % reduction
"Pressure Gear"; it is the same item. The separate 4L item is `pressure_pet_armor` ("Pressure Resistant Pet Armor",
per-creature gear), unchanged.

- Crafted: the water **pressure** requirement is met for the creature going out. 20 % damage reduction unchanged.
- It does not teach swimming, and does nothing for heat, gas, cold or oxygen. Companions take no pressure damage or
  oxygen drain; the rule is whether they may follow.
- Who gains: `pale_shellback`, creatures with the aquatic trait, and creatures wearing the Aquatic Harness.
- Tested: with / without, land creature, real dive and surface, recall / redeploy, load, downed, dead.
- The description was reworded. The Guardian Arsenal rows do not wrap: a longer description pushed the Equip / Unequip
  buttons off the panel (caught by the 4W-02D scene QA, 48 / 7, then 55 / 0 with a shorter one). Keep these
  descriptions under about 115 characters until the rows wrap.

## Results (local, Godot 4.7.2 headless)

| Run | Result |
|---|---|
| main runner | 4138 passed, 0 failed, no SCRIPT ERROR |
| 4W-02E scene QA / 4W-02D / 4W-02C | 11 / 55 / 30, 0 failed |
| 4L advanced / 4M / 4F / 4K / 4P / 4R / 4S / 4G | 312 / 314 / 37 / 235 / 23 / 22 / 13 / 24, 0 failed |
| Industry / Equipment HP / Guardian combat | 23 / 25 / 308, 0 failed |
| 4V-III audit / reload soak / 4V (art, audio, saves) | 40 / 20 / 30, 0 failed |
| Weapon 4W-01A | exit 0, no FAIL or SCRIPT ERROR line |

## CI

**Not dispatched**, as instructed: CI is to be consolidated with the next gameplay checkpoint. No web export or browser
run has covered this branch. The 4V QA step now fails, instead of skipping, if Python 3 or Pillow is missing; the
workflow installs Pillow earlier in that job.

## Limits

No human playtest, no real GPU check.

## 4W-03B

Branch from this branch's head. Run CI at the first integration checkpoint. Early Game Improvements has not started.

## Status and commits

**READY** for 4W-03B on local evidence; CI deferred.

- E0 reproduction tests, E1-E4 gameplay, E5/E6 QA and `.uid` files.
- Last commit that changes game data or code: `bd08cc3`. Anything after it on this branch is documentation only; take the
  branch head as the base.
- All commits pushed. `main` and `playtest` not touched; no merge, deploy or force-push.
