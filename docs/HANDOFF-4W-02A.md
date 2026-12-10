# Handoff — Phase 4W-02A: Equipment Max HP & Save Integrity

Branch `neon/starlit-4w02a-equipment-hp`, base `75a3ef1` (4W-01B; CI-tested `a6a1be1`, run 48434323022).

## Root cause of 4W0-08

Max HP was computed in three places with three formulas and refreshed only at load / respawn:
`ForestLanding._apply_world` (5 + 4G tier + 4R armour), and the two 4G craft paths (`phase4j_ui.gd`, `outpost_controller.gd`)
plus `GameState1B.craft`, which wrote `5 + 4G tier` and **dropped the 4R armour bonus**. Selecting a Guardian armour
(`select_guardian_equipment`) called nothing, so `player.max_hp` and `state.max_hp` stayed stale until a load or death,
and a save written in between stored the stale number. `state.hp` was also a stale copy that the craft paths wrote back
into `player.hp`.

## The calculation (one place)

`GameState1B.effective_max_hp()` = `BASE_MAX_HP` 5 + `guardians.bonus_max_hp()` (4G plate tier x 2) + `guardian4r.bonus_max_hp()`
(bonus of the crafted, equipped 4R armour: Brood +3, Titan +5, Abyssal +4). The 4G plates and the 4R armour add (existing
design, unchanged). A pure function of equipment: no saved number feeds it, so nothing stacks on reload.

## Lifecycle

- `GameState1B.sync_max_hp()`: sets `max_hp`; **raising never touches HP**, lowering clamps HP, HP 0 stays 0.
- `ForestLanding.sync_max_hp()` mirrors it onto the player and runs **every physics frame (before the downed branch)**, in
  `_sync_player_into_state` (before any save), in `_apply_world` (load / respawn / new game) and in both craft paths. This covers
  equip, unequip, swap, craft, downed, surface / underground / dungeon without a hook per UI button.
- `GameState1B.to_dict()` and `die()` also sync, so a save or respawn in the frame of a change never uses the stale maximum.
- Craft paths: the +2 heal of crafting a 4G plate is unchanged, but is now relative to the live HP (they used to copy a stale
  `state.hp` back into the player), and is skipped while downed.
- The game has no armour-off button; "unequip" in tests is `active_armor = ""`.

## Save normalisation policy (SaveV3 and legacy)

The 5..64 range check and the HP checks stay (0, 4, 65, non-numeric, HP above saved max are still rejected). After every
block is loaded and validated, `load_dict` **re-derives** Max HP from the equipment in the same file and replaces the saved
number (`max_hp_normalized_from` records the claimed value, never saved): stale low -> raised, HP unchanged (no free heal);
inconsistent high -> lowered, HP clamped. Nothing is rejected and no item is deleted. `guardian4r.load_dict` also leaves the
armour slot empty when it names an item that was not crafted or is not an armour recipe (the crafted item stays). Legacy
SaveV1 / V2 fixtures load with max 5.

## Tests

- `tests/unit/test_equipment_hp_4w02a.gd` (33 checks, in `run_tests.gd`): calculation, lifecycle, die / to_dict, normalisation,
  rejections, legacy fixtures, craft keeps the 4R bonus.
- `tests/qa/test_equipment_hp_4w02a_qa.gd` (scene, 25 checks): equip w/o reload, unequip while damaged, repeated and swapped
  armour, save -> load twice, no-armour save, equip + save in one frame, downed equip / unequip, respawn, surface <-> cave,
  broth + immediate save.
- Before the fix the scene QA: 9 passed / 16 failed (max HP stayed 5 after equip, stale 9/5 HP after unequip, hp above max,
  save rejected, no respawn bonus). After: 25 / 0 (see TESTING in the final report for the regression list).
- `tests/unit/test_audit_4v3.gd` `_save_with_bonus_hp`: its fixture wrote max HP 10 with no armour (what a range-only check
  accepted); it now wears Titan armour. Assertions are the same; the reasoning is the policy above.

## Findings, not fixed (out of scope)

- Entering or leaving a cave (and any `PlayerController.reset_to`) sets HP to the maximum: a free full heal on layer change.
- Two armour systems (4G plate tier and 4R Guardian armour) both give Max HP and add up (14 with tier 2 + Titan).
- The 4G craft heal (+2) is still given on every weapon / armour craft (intentional, unchanged).
- Still open from earlier reviews: 4W0-04/05/06, industrial / companion Guardian effects, Mobility on mounts.

## Deferred issues (recorded, not fixed here)

- HP is restored to the maximum when changing cave layers (`reset_to` on enter / exit cave).
- There is no player-facing unequip button for Guardian armour (only "Equip" of another armour).
- Combined 4G plate + 4R Guardian armour Max HP (e.g. 14 with tier 2 + Titan) needs real combat playtesting.

## Integrated fix: recipe categories (c77706b, from `gemini/starlit-4w03b01-recipe-category`)

Cherry-picked alone (not the Carbon audit branch). `resources_4j.json` `recipe_categories`: `craft_underwater_mining_tool` ->
`craft_uw_mining_tool` (tools) and `craft_advanced_oxygen_tank` -> `craft_oxygen_tank` (equipment); the real recipe ids are in
`content_1b.json`, which is untouched (no cost, ingredient, unlock or effect change). `run_tests.gd` conflict: both suite
registrations kept. The cherry-picked test called `ContentDB.has_recipe`, which does not exist, so it crashed after its first
check while the runner still printed `FAILED 0`; it now uses `recipe_ids().has(...)` (9 checks, all run).

## CI

Run 48449937483 on `212d3e9` (one feature-branch dispatch): build-and-headless success, all 10 Web QA groups success,
deploy skipped. Local: main 3584 / 0 (3551 + 33), equipment scene QA 25 / 0, audit 4V-III 40 / 0, 4G 24 / 0, 4R 22 / 0,
4S 13 / 0, 4V 29 / 0, Weapon QA 40 / 0.

## Runner integrity hotfix (false "PASSED 1 FAILED 0")

- **Cause:** a runtime script error (nonexistent method, null access) aborts the suite's `run()`; `await suite.run(self)` then
  returns like a normal finish, only failed `check()` calls were counted, and the exit code came from that counter alone. Not a CI log
  or exit-status problem: the process really exited 0.
- **Fix (`tests/run_tests.gd`):** a `Logger` (`OS.add_logger`) records engine errors of type `ERROR_TYPE_SCRIPT` with the running suite;
  each one recorded during a suite becomes a failure (`suite terminated by a script error`), so exit is 1. Warnings and other engine
  messages stay non-fatal. `STARLIT_TEST_SUITE=<res path>` runs one explicit suite (used by the controls).
- **Controls** (`tests/support/runner_controls/`, not in `SUITES`): `ctl_pass` -> PASSED 2 FAILED 0, exit 0; `ctl_fail_assert` -> exit 1;
  `ctl_missing_method` (before: `PASSED 1 FAILED 0`, exit 0; after: FAILED 1, exit 1); `ctl_null_call` after an await (same, before 0, after 1).
- Full main suite unchanged: 3593 / 0, exit 0 (no latent script errors). Recipe categories 9 / 0, equipment HP 33 / 0.
- **Limits:** only the main runner is covered; the scene QA scripts under `tests/qa/` have their own counters and the same blind spot.
  Errors raised outside any suite window (before the loop) are not attributed. A script error in a callback during a suite counts
  against that suite.
