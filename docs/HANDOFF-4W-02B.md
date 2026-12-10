# Handoff — Phase 4W-02B: Guardian industrial effects

Branch `claude/starlit-4w02b-industrial-effects`, base `f406af8` (`neon/starlit-4w02a-equipment-hp`).
Not merged, not deployed; `main` and `playtest` untouched. No new items, machines, recipes or values.

## The four effects

All four are **permanent unlocks**: crafted once in the Guardian Arsenal (the family's Guardian attuned + materials),
never equipped, removed or consumed. The factory reads `guardian4r.crafted_tech` live through a `WeakRef`
(`IndustryState.bind_guardian4r`), so the `industry_4m` save block gained no field and nothing can stack.
Costs and values are unchanged in `data/definitions/guardians_4r.json`.

| Item id | Cost (guardian) | Before | After |
|---|---|---|---|
| `advanced_bio_reactor` | 2 brood_shard, 1 venom_gland, 2 resonant_bio_tissue (Vespara) | Bio-Fuel Generator 20 kW | 25 kW (`biofuel_generator`) |
| `crystal_power_upgrade` | 2 titan_shard, 1 titan_heart_fragment, 1 resonant_crystal (Kryolith) | Crystal Resonance Generator 60 kW | 75 kW (`crystal_resonance_gen`) |
| `advanced_energy_storage` | 2 titan_shard, 2 resonant_crystal (Kryolith) | battery capacity 1 / 2 / 3 / 5 / 10 MJ | x1.25 on all five batteries |
| `industrial_cooling_module` | 2 abyssal_shard, 2 abyssal_resonance_tissue (Neravoss) | 100 ms of progress per powered step | 115 ms on smelter + 3 fabricators |

Measured steps at full power (100 ms each): Industrial Smelter 80 -> 70, Circuit Fabricator 100 -> 87,
Composite Fabricator 80 -> 70, Ancient Technology Fabricator 300 -> 261.

## Rules

- **Generators:** output (W) goes up; the joules inside a fuel unit do not. A boosted generator burns fuel faster and
  never creates energy. Integer: `(w * dt / 1000) * 125 / 100`.
- **Batteries:** only capacity changes (`IndustryState.battery_cap`, now public and used by the gauge and label too).
  Crafting adds room, not charge. Charge/discharge rates are unchanged. A Power Controller's percentage reserve is taken
  of the boosted capacity.
- **Cooling:** same power per second, so a recipe costs about 13 % less energy. No yield change. It also scales a
  creature operator's boost / hand-crank. `eff = dt * sat * 115 / 100000`; with no module this is the old formula.
- **Load order:** `GameState1B.load_dict` now restores `guardians_4r` **before** `industry_4m`. Without that, a save with
  a battery above its base capacity was rejected (`charge over capacity`), reproduced by the new test.

## Ambiguities (decided from the item text; owner may overrule)

1. "+15 % ... on industrial **smelters & fabricators**": applied to `industrial_smelter`, `circuit_fabricator`,
   `composite_fabricator`, `ancient_tech_fabricator` only. Crusher, assemblers, workbench, bio processor and refinery
   are not covered. The list is `IndustryState.COOLED_MACHINES`.
2. "**Crystal Resonance Generators**": the 4P building of that name only, not the 4M "Crystal Energy Generator".
3. "industrial **battery banks**": every `kind: battery` building, including the Emergency Backup Unit.

## Tests

- `tests/unit/test_industry_effects_4w02b.gd` (in `run_tests.gd`): each effect before / after / not stacked after loads,
  fuel and energy ledger, full / empty battery, full output, missing input, zero and low power, off-grid, stopped
  generator, underground, all four together with reloads mid-cycle vs an uninterrupted run.
- `tests/qa/test_industry_effects_4w02b_qa.gd` (real scene, 23 checks): chunk unload / reload, battery label and gauge,
  the game's save and load twice. Buildings are placed by the rules API, not Build Mode input.

## Results (local, Godot 4.7.2 headless)

- Main runner: **3868 / 0**, exit 0, no `SCRIPT ERROR` (3593 before + 275 new checks).
- Scene QA, each exit 0 with its result line and no `SCRIPT ERROR`: 4W-02B 23 / 0, 4M 314 / 0, 4P 23 / 0,
  4L advanced 312 / 0, 4R 22 / 0, 4S 13 / 0, audit 4V-III 40 / 0, equipment HP 25 / 0, reload soak 4O 20 / 0.
- **Flaky, not from this phase:** `test_ux_4v` "tracker updates to 1/3 when a Guardian falls". The first full run was
  3857 / 1 on it. On the untouched base `f406af8` the same suite failed 4 of 6 runs, then 1 of 3. Left for its own
  phase (`Hud1B._refresh_guardians` and the test's two-frame wait are the place to look).

## Limits

- CI was not dispatched on this branch. No Web run, no human playtest.
- A cycle's overshoot is still dropped at completion (existing behaviour), so the speed-up is step-quantised.
- Items already crafted in older saves start working on the next load.

## 4W-02C

Companion Guardian effects from Package B (`docs/NEON-HANDOFF-EQUIPMENT-4W.md` rows 5-6):
`companion_bio_harness` (`companion_damage_mult()` exists, no consumer in `CompanionController._attack_tick`; damage is an
int, so state a rounding rule; the +25 % stamina has no rule function) and `pressure_companion_gear` (+20 % companion
armour has no consumer; aquatic safety already works). Branch from this branch's head. `bio_resist` (row 7) and
`fire_rate_mult` (Package A) remain separate.
