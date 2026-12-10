# Handoff — Phase 4W-02D: Equipment and Companion Completion

Branch `claude/starlit-4w02d-equipment-integration`, base `df299e0` (4W-02C). Not merged, not deployed; `main` and
`playtest` untouched. No new items, creatures, values or save fields.

## Fixed

| Item | Before | After |
|---|---|---|
| Companion passive stamina | `int(4 /s x 16 ms)` = 0: 50 stayed 50 | +40 per 10 s at 30, 60 and 120 Hz; a quarter when starving |
| Brood Carapace `bio_resist` 0.35 | no consumer | 35 % less biological damage while worn |
| Guardian armour | no way to take it off | `Unequip` in Guardian Arsenal, with the worn armour, bonuses and Max HP shown |
| Companion damage popup | the attacker's raw attack | HP actually lost; nothing when nothing is lost |
| `test_ux_4v` tracker 1/3 | failed 4/4 on the base | passes; checks 0/3 to 3/3 |

## Rules as built

- **Stamina:** thousandths carry per creature (runtime only, none kept at the cap or across a load). Downed and dead do
  not recover. The ridden mount gets no passive recovery (`CompanionState.ridden_uid`): riding keeps its own drain and
  rest rate, otherwise a 4 /s recovery would outrun a 2 /s drain and mounts would never tire.
- **Biological damage** means the L-2 spore gas hazard (only when it is the sole cause of that point) and Vespara's
  Spore Bloom. It multiplies with the armour's 22 % reduction: `amount x 0.78 x 0.65`, floor with the existing carry.
  Not biological: volcanic gas, heat, oxygen, pressure, thorns, claws, Brood Mother, Ashen and ancient enemies.
  **Owner may overrule:** volcanic gas is "toxic" in a loose sense but not biological.
- **Tracker root cause:** a test timing fault, not a game fault. The HUD redraws in `_process`; the test waited two
  physics frames and one `process_frame` signal, which can all happen before that redraw when several physics steps share
  one process step. It now waits two `process_frame` signals.
- **Approved item semantics** (descriptions updated in `guardians_4r.json` and its generator): harness stamina for all
  companions, harness damage and suit protection for the companion that is out.

## Underwater

- A companion follows underwater only if its own profile passes `env_check("underwater")`: Glowfin, Shellback, Lantern
  Stalker, Abyss Manta, Cave Glowfin, Subterranean Jelly. The others wait.
- The Abyssal Companion Suit gives no 4L creature swimming or environmental protection. Its underwater flag still covers
  only Lumen and the Emberling; its 20 % combat protection applies to whichever companion is out.

## Companion damage against armour (inspected, not changed)

- **Kryolith:** an attack of 1 gains about +19 %, not +30 %, because the documented 1.0 minimum Guardian hit lifts the
  unboosted attack (0.81 -> 1.0). Order of modifiers is scale, weak point, armour, floor: intended.
- **Crystal Warden:** outside its recovery window damage is `max(1, dmg / 2)` in integers. Attacks of 1 or 2 deal 1 with
  or without the harness, so the harness adds nothing there. This is integer truncation shared with player weapons;
  changing it would rebalance that fight, so it is an owner decision.

## Results (local, Godot 4.7.2 headless)

| Run | Result |
|---|---|
| main runner | 4059 passed, 0 failed, no SCRIPT ERROR |
| Weapon 4W-01A / Guardian combat 4W-01B | 40 / 308, 0 failed |
| Equipment HP / Industry / Companion / 4W-02D scene QA | 25 / 23 / 30 / 55, 0 failed |
| 4L advanced / 4M / 4P / 4R / 4S / 4G | 312 / 314 / 23 / 22 / 13 / 24, 0 failed |
| 4V-III audit / reload soak | 40 / 20, 0 failed |
| 4V QA | 28 / 1: the importer self-test calls `python3`, a Microsoft Store stub on this PC; run with `python` it is 8 / 8 |

Save compatibility is covered by the main runner (legacy SaveV1 / V2 fixtures, Max HP normalisation, rejections, the
4W-02B battery, mid-production and Guardian-before-Industry order cases) plus a new check that a rejected file applies
nothing.


## CI

Run [48484342124](https://github.com/uiu82465231-ui/bingoo/actions/runs/48484342124), dispatched once on `0560213`
(all code of this phase; later commits are docs only): success. `build-and-headless` and all 10 Web QA groups passed
(alpha-4v, boot-save-frontier, cave-camera-resources, civilization-4o, commercial-4u, core-gameplay-4r,
engineering-4p, industry-living-planet, underground-companions, world-4t). `deploy` was skipped.

## Not done here

Deferred by scope: cave transition HP restoration, broth while downed, Medpatch, ship passive recovery, mounted
Mobility, hunger and thirst, crafting UI, weapon balance, arenas.

Found while working, not fixed:

- `CompanionState.tick_ms` morale: a starving companion loses 1 morale **per frame**, and the +1 branch (`minutes > 0.5`)
  can never run in live play (read from the code; same per-frame family as the stamina fault).
- `work_ms` truncates `dt x efficiency` each frame, so fractional work efficiency is partly lost.
- 4L companions never get pressure protection from the Abyssal Companion Suit.

## Limits

No human playtest.

## 4W-03B

Branch from this branch's head. Start with the morale tick above (small, same fix pattern as `_recover_stamina`), then
the Early Game Improvements scope. Run the main runner plus `tests/qa/test_equipment_completion_4w02d_qa.gd`.
