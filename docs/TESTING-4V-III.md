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
