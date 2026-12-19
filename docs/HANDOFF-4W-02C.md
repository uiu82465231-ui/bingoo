# Handoff — Phase 4W-02C: Guardian companion effects

Branch `claude/starlit-4w02c-companion-effects`, base `38c38f9` (4W-02B). Not merged, not deployed; `main` and
`playtest` untouched. No new items, creatures or values.

## What changed

Both items are **permanent unlocks** (crafted once with the Guardian attuned; never equipped on a creature).
`CompanionState.bind_guardian4r` reads them live through a `WeakRef`; the companion save blocks gained no field.
Percentages come from the recipe's configured `effects`.

| Effect | Before | After | Applies to |
|---|---|---|---|
| Bio Harness damage | 10 hits of 1 = 10 | 13 | the companion that is out (`STATUS_ACTIVE`) |
| Bio Harness stamina | capacity 100 (level 1) | 125 | every companion |
| Abyssal Companion Suit | 10 hits of 1 (after defence) = 10 | 8 | the companion that is out |

## Rounding

- **Damage dealt:** hundredths accumulate per creature and pay out as whole points (floor, carry starts at 0). Any run
  of hits is at or below +30 %, exact over long runs. Applied once to the whole hit (attack + skill power).
- **Damage taken:** applied after the existing `defense / 2` reduction, carry starts at 99 (round up). The first hit
  always lands; five 1-point hits cost 4. Never immunity, never healing.
- Neither carry is saved, so a reload can only cost the player a fraction of a point.

## Decisions the owner may overrule

1. **Stamina goes to every companion**, although the text says "active companion ... labor stamina". The active
   companion cannot do labour, and a capacity granted only to working companions could never be filled (see below).
   One pool serves labour, skills and riding, so ride and skill endurance grow too. Speed, costs and recovery do not.
2. "+20 % defense" is read as 20 % less damage taken (Package B's acceptance line), not the `defense` stat x1.2.

## Pre-existing defects found (not fixed)

- **Companion stamina does not recover in live play.** `CompanionState.tick_ms` adds `int(4 * dt / 1000)`, which is 0
  for a 16 ms frame. Measured in the scene: 50 stamina is still 50 after 600 frames. Only the Companion Rest Pad (and
  resting while riding) restores it, so the raised capacity is only refilled that way. Worth fixing early.
- The Abyssal Companion Suit's underwater safety reaches only Lumen and the Emberling
  (`forest_landing.gd`); `CompanionState.env_check` never consults it for 4L companions.
- Against Kryolith (armour 0.65) an attack of 1 gains only +19 % from the harness, because the existing 1.0 minimum
  Guardian hit already lifts the unboosted attack. Attacks of 2 or more, and both other Guardians, gain +30 %.
- Integer halving in `Enemy4O` (crystal_warden) distorts small hits, so +30 % raw is not +30 % dealt there.
- The `-N` popup on a hurt companion shows the attacker's raw attack, before defence and the suit.

## Tests

- `tests/unit/test_companion_effects_4w02c.gd` (in `run_tests.gd`, 98 checks).
- `tests/qa/test_companion_effects_4w02c_qa.gd` (real scene, 30 checks): the actor's own attack and contact ticks,
  Vespara, docile / dead / unloaded targets, downed, cave round trip, diving, save and load. Creatures are placed by the test.

## Results (local, Godot 4.7.2 headless)

| Run | Result |
|---|---|
| main runner | 3965 passed, 1 failed (`test_ux_4v`, below), no SCRIPT ERROR |
| 4L advanced / 4M / 4P / 4R / 4S QA | 312 / 314 / 23 / 22 / 13, 0 failed |
| 4V3 audit / equipment HP / 4W-02B QA / reload soak | 40 / 25 / 23 / 20, 0 failed |
| 4W-02C scene QA | 30 passed, 0 failed |

`test_ux_4v` "tracker updates to 1/3 when a Guardian falls" fails the same way on the untouched base `38c38f9`
(4 of 4 runs). Not changed here.

## Limits

No CI dispatch, no Web run, no human playtest.

## 4W-02D

Remaining from Package B (`docs/NEON-HANDOFF-EQUIPMENT-4W.md`): row 7, `brood_carapace_armor` `bio_resist` 0.35 has no
consumer (spore / toxin hazards in `underground_controller.gd`, spore haze). `fire_rate_mult` (Venom / Tidal Pulse)
belongs to Package A. Branch from this branch's head.
