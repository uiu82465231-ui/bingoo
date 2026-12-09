# STARLiT — Testing (Phase 4V-III)

All tests write only under `user://test_saves/`. Run `godot --headless --path . --editor --import` first.

## V3-01 real-input migration (bug 4V2-02)

Shipped controls (read from the code, not changed): WASD = `move_left/right/up/down` through `Input.get_vector`; RMB = target lock only
(`PlayerController._unhandled_input` stores the click, `_physics_process` clears move + target and locks an enemy or a mineral);
`ClickOrders.place_order` has **no production caller**. Helper: `tests/support/real_walk.gd` (`RealWalk.walk_to`, `walk_route`): holds the
WASD actions toward a goal, presses a real Dash, never teleports, never edits state.

| Category | Test | Old behaviour | New behaviour | Reason | Before -> after |
|---|---|---|---|---|---|
| B (claims player input) | `test_frontier_floor_minimap_qa` `_run_hold` | on foot, the keys were turned into RMB click orders ("WASD is disabled on foot", a stale claim) | presses the actions, same as the Rover branch | the shipped game moves by actions | 19 / 0 -> 19 / 0 |
| B | `test_phase4n_qa` `_walk_to` (owner spots: dash across z = -3, trunks, marsh edge loop, pod approach) | `place_order` every 20 frames | `RealWalk.walk_to` with a real Dash press | same | 62 / 0 -> 62 / 0 |
| B | `test_forest_route` `_click_to` (swim in / climb out / back) | `place_order` | `RealWalk.walk_to` with sim input off | same | 100 / 0 -> 100 / 0 |
| B | `test_camera_rmb_boss_qa` `_walk_rmb_to` (ramp, river swim, seam, marsh, cave mouth) | RMB click order walk | `RealWalk.walk_to` | same | 42 / 0 -> 42 / 0 |
| B (meaning corrected) | `test_camera_rmb_boss_qa` RMB checks | `place_order` returned `mode: lock / blocked` | a real right-click (press + release through the viewport), then reads `click_orders.target` | the old checks asserted a result type that only the unused function returns | 42 / 0 |
| B (assertion changed) | same file: "Single RMB on ground clears lock AND starts walk order" | asserted a walk order | asserts the lock is cleared and **no** walk order exists | the old text contradicted the owner rule (RMB = lock only) and `test_phase4o_qa` (no walk order); the shipped game never walked on RMB | 42 / 0 |
| B (meaning corrected) | same file: pond click | `mode == "blocked"` | no move order, explorer stays on dry shore | same | 42 / 0 |
| B (setup changed) | same file: focus-out clears orders | a floor click made a pending move + lock | locks the enemy directly (`lock_target`), asserts focus-out clears it | the game has no pending move order | 42 / 0 |
| A (kept) | `test_rover_scene`, `test_drone_scene` | queue an order before boarding / launching and assert it is dropped | unchanged | internal rule test of `ClickOrders`; a player cannot queue one | 106 / 0, 68 / 0 |
| A (kept) | `test_forest_landing`, `test_explorer_field`, `test_phase4o_qa` | only assert that no order exists | unchanged | | 129 / 0, 23 / 0, 130 / 0 |

Remaining limitation: `RealWalk` steers in a straight line; routes that need a detour (the 1 m marsh gap) use waypoints
(`walk_route`) or a straight start inside the open area. No assertion was removed.

`ClickOrders.place_order` was kept and documented as "not a player input path" (4V2-03): two scene tests and the ClickOrders rule tests still call it.

## 4V2-01 negative control (claimed in the 4V-II register, now run)

Scratch script (not committed): an empty bag row makes the `test_overhaul_qa` bag predicate `false`; one cyan ore makes it `true`.

## New suites in 4V-III

| Suite | Command | Checks | What it proves |
|---|---|---:|---|
| `test_audit_4v3` (unit) | `STARLIT_TEST_ONLY=test_audit_4v3 godot --headless --path . -s res://tests/run_tests.gd` | 16 | repair + dismantle refund rules, suit module values |
| `test_acquisition_4v3` (unit) | same pattern | 21 | 7 underwater nodes + 3 route points: right item, tool gate, full bag, charges, timer, save round trip |
| `test_survival_4v3` (unit) | same pattern | 12 | hunger / thirst / oxygen / lamp numbers per difficulty |
| `test_crafting_lifecycle_4v3` (unit) | same pattern | 23 | craft -> equip -> effect -> save -> reload on five paths |
| `test_audit_4v3_qa` (scene) | `godot --headless --path . -s res://tests/qa/test_audit_4v3_qa.gd` | 15 | gear speed / damage-taken effects in play (4V3-01), healing reaches the explorer (4V3-06) |
| `test_guardian_real_4v3_qa` (scene) | `... -- vespara\|kryolith\|neravoss [nododge]` | 16 / 16 / 20 | the three Guardians with no HP help, claim, K + L, rematch (GUARDIAN-COMBAT-QA-4V-III) |
| `test_seed_traversal_4v3_qa` (scene) | `godot --headless --path . -s res://tests/qa/test_seed_traversal_4v3_qa.gd` | 150 | 10 seeds of real WASD / Dash traversal incl. generated features |
| `test_fresh_progression_4v3_qa` (scene) | `godot --headless --path . -s res://tests/qa/test_fresh_progression_4v3_qa.gd` | 13 | the fresh Standard route (PROGRESSION-VALIDATION-4V-III) |
| `tools/qa/audit_tool_gates_4v3.py` | `python3 tools/qa/audit_tool_gates_4v3.py` | — | starter-tool closure: every non-Guardian resource is reachable |

In CI (headless job): `test_audit_4v2_qa`, `test_overhaul_qa`, `test_audit_4v3_qa`, `audit_resources_4v2.py`, `audit_tool_gates_4v3.py`. Not in CI because of run time:
`test_guardian_real_4v3_qa` (~2.5 min each), `test_seed_traversal_4v3_qa` (~4 min), `test_fresh_progression_4v3_qa` (~2 min); the unit suites run inside `run_tests.gd`.

Helpers: `tests/support/real_walk.gd` (`walk_to`, `walk_route` with a per-frame hook, `plan`: A* over a grid from physics queries, thorn / hazard callback).

## Game changes made in 4V-III (the first gameplay code of the 4V-II / III audit)

| Change | Files | Why |
|---|---|---|
| Guardian armour / module speed and damage-taken effects applied | `forest_landing.gd` (`_apply_gear_effects`), `player_controller.gd` (`damage_reduction`, carried fraction in `take_hit`) | 4V3-01 |
| Healing items reach the explorer | `sandbox_state_4s.gd` (`consume_supply` queues `pending_heal`), `game_state_1b.gd` (`pending_heal`), `player_controller.gd` (`heal`), `forest_landing.gd` | 4V3-06 |
| comment only | `click_orders.gd` (`place_order` is not a player input path) | 4V2-03 |

Balance impact of 4V3-01: Brood Carapace Armor (-22 %), Titan (-32 %), Abyssal (-25 %) and the Kinetic Shield module (-15 %) now work as their descriptions say; a boss lunge of 1-2 damage is absorbed
about one time in four to six. No Guardian HP, damage or telegraph value changed. Not re-measured: Guardian fights with armour equipped.

## Full regression (this container, headless, after the last game change `de9a0ed`)

| Check | Result |
|---|---|
| Main regression `tests/run_tests.gd` | **3444 passed / 0 failed** (3368 at the 4V-II baseline + 76 new unit checks: audit_4v2 4, audit_4v3 16, acquisition 21, survival 12, crafting lifecycle 23) |
| `tests/qa/test_*.gd`, all 31 suites (28 old + 3 added in 4V-II / III, plus the 4 new 4V-III scene suites counted among them) | every one exit 0; e.g. 4M 314 / 0, 4L-II 312 / 0, 4K 235 / 0, 4O 130 / 0, 4N 62 / 0, camera / RMB / boss 42 / 0, floor + minimap 19 / 0, overhaul 31 / 0 |
| New scene suites | audit_4v2 26 / 0, audit_4v3 15 / 0, Guardian (vespara) 16 / 0, seed traversal 150 / 0, fresh progression 13 / 0 (Kryolith 16 / 0 and Neravoss 20 / 0 run separately) |
| Memory soak | the 100-load soaks inside the 4O / 4P / 4Q / 4R / 4S / 4V QA suites pass; the 300-load audit was **not** re-run in 4V-III |
| Web QA | not run locally in 4V-III; the GitHub dispatch of the last commit is listed in PROGRESS-4V-III |

## Performance (CPU / HEADLESS ONLY, not a GPU benchmark; RTX 3050 PENDING HARDWARE)

`tools/qa/benchmark_4v.gd -- 1`, same container, same session, A / B on the commit before the game changes (`ee9aada`) and on this branch:

| Scenario | `ee9aada` p99 / physics ms | branch p99 / physics ms | branch, second run |
|---|---|---|---|
| 13 factory, 242 buildings | 24.57 / 18.5 | 25.96 / 20.3 | 23.12 / 18.1 |
| 14 factory + raid + rain + capsule | 22.95 / 21.1 | 25.19 / 64.7 (spike) | 23.86 / 23.3 |
| 15 settlement with NPCs | 25.21 / 21.8 | 25.54 / 28.4 | 25.45 / 23.4 |
| 17 underwater reef | 23.64 / 39.6 | 23.91 / 33.6 | 24.44 / 37.4 |

No regression from the 4V-III changes: the per-frame additions are a few multiplications and one integer test. These one-round numbers are higher than the 4V-II three-round run (p99 19-21 ms)
because this session's machine was slower and noisier (the unchanged commit shows the same), so compare A with B, never with the older table. `transit_result=PASS`, nodes / orphans / objects +0.
