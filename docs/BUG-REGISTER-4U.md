# STARLiT — Phase 4U Bug Register

Baseline: `origin/playtest` `f0e7ec6` (Phase 4T docs; gameplay `b4f0987`). Clean worktree run: main 3081 / 0, all 18 QA
suites (4T 24, 4S 13, 4R 22, 4Q 12, 4P 23, 4O 130, soak 20, 4N 62, 4M 314, 4E 36, 4L-II 312, 4K 235, 4J 25, 4I 23,
floor/minimap 19, wildlife/cave 21, camera/RMB/boss 42, explorer 23) 0 failed, memory loop PASS.
Severity: **P0** no start / data loss · **P1** progression block, out of map, item dup · **P2** gameplay or UI wrong · **P3** polish.

| ID | Sev | Area | Reproduction | Expected | Actual | Root cause | Fix | Regression | Status |
|---|---|---|---|---|---|---|---|---|---|
| 4U-01 | P2 | E target (`ForestLanding._update_interaction`) | Discovery marker 0.4 m, ore 0.9 m, station 2.0 m in one cluster | A marker never takes E from a station in range | The marker took E (the station lost to the ore on distance, the marker beat the ore) | 4T-D5 rule only compared the marker with the nearest other point | A marker is chosen only when no non-field point (seat, cargo, station, door, NPC, beacon, cave entrance...) is in range; field points (ore, veins, harvest nodes, mineable rock, wild nests) still compete by distance; field points detected by class (`HarvestNode`, `DestructibleWall`, `OreNode`) and kind | `test_interact_priority_4u` (49 checks incl. the real cave seam), rover 106 / 0, survey 56 / 0, Web QA-J 16 / 16 | FIXED |
| 4U-02 | P2 | Same | First version of 4U-01 counted the cave `creature_nest` (1.3 m from the Luminous Hall seam) as a structure | E claims the seam (Web QA-J step 11) | E mined the Basalt Core instead | Wild nests and mineable rock were missing from the field list | `creature_nest`, `crystal_mist`, `destructible_wall` are field points | Same | FIXED |
| 4U-03 | P3 | Beacon visual (`BeaconController4U._style`) | Load the 4U fixture in the Web build | No console errors | `ERROR: The object does not have any 'meta' values with the key 'active'` every sync, on Web console | `get_meta("active", null)`: a `null` default means "no default" in Godot, so the first call errors (headless tests do not fail on engine ERROR lines) | `has_meta` check first | Web QA-K "zero console/page errors" | FIXED |
| 4U-04 | P2 | Web QA-K route (test only) | Walk from the Frontier Gate south of z = -3 at x 44-48 | Reach beacon B | Blocked ~1 m short (Crystal Highlands zone wall) | The fixture put beacon B behind the Highlands wall | Beacon B moved to the Frontier road (52, 0, 5) on the proven 4T route | Web QA-K steps 13-14 | FIXED (test data) |
| 4U-05 | P2 | Beacon destination panel (`BeaconTravelPanel`) | Fast travel with the panel, then press E at the arrival beacon and click a destination while "Arrived at ..." is still shown | The click travels | Nothing happens (Web QA-K step 15) | Panel on CanvasLayer 19 under the HUD toast layer; the toast took the mouse click | Panel moved to layer 50 (above HUD and main menu) | Web QA-K steps 14-15 (real mouse clicks) | FIXED |

Environment limits (not bugs): the public github.io site and an RTX 3050 are not reachable from the agent container;
the live-site check and the real-GPU benchmark are left for a run on the owner's machine (UNVERIFIED here).
