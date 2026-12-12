# STARLiT 4X Playtest Bug Fixes — handoff

Base candidate: `0599791188b1f34dbef4c4f7829de3e0638f31c3` (4W-06 CI-tested SHA; its handoff commit `009563b` is docs-only).
Branch: `claude/starlit-4x-playtest-fixes` (isolated; `main`, `playtest`, the original build and the owner's saves are untouched).
Fix commits: P1-A `1e9561b`, P1-B `e72d179`, P2 (see `git log`); CI-tested SHA and final handoff SHA are recorded in section 6.

## 0. Inputs that were NOT available (gap record)
- The 4X owner report and the evidence bundle were **not accessible** in this session (no file, link or artifact in the repository,
  the scratchpad or the container; nothing under `docs/` mentions a 4X report beyond the checklist `docs/OWNER-PLAYTEST-CHECKLIST-4X.md`).
- The two **reported camera angles** for P1-B are therefore unknown. Method used instead: a triangle-exact scan of every ground cell
  around the ship for the shipped camera, then the cells found hidden are the repro (they include the spots right beside the ramp, which
  every playtest passes, and the east flank). The three rendered shots (A west of the ramp, B east of the ramp, C east flank) are stand-ins:
  **please compare them with the owner's two angles** when the bundle is available.
- The **owner's playtest saves** were not available either: nothing was read from or written to them. The pod repair (P1-A) is
  covered with a synthetic "old save" (pod written inside ThornsNorth). Copy the owner's saves before the first run on the new build:
  the game autosaves into the file it loads.

## 1. P1-A — Lumen's stasis pod inside ThornsNorth
- **Cause (confirmed):** `ForestLanding._finish_death` put the pod where Lumen stood (`_ground_point(pet.global_position)`), which only
  rejects slopes and other heights. Lumen trails the explorer, so a death in/at a thorn patch left the pod on the patch.
- **Reproduction without enemy damage:** `tools/qa/repro_pod_thorns_4x.gd` (enemy AI off, death finished directly, no hit of any kind).
  Before: pod `(13.63, 0.0, -7.36)` = INSIDE ThornsNorth (local 0.43, 0.14 in a 2.4 x 4.0 patch). After: `(15.88, 0.0, -7.36)`, outside,
  2.7 m from the patch centre line (`docs/evidence-4x/p1a-before.txt`, `p1a-after.txt`).
- **Fix:** `scripts/game/pod_placement.gd` (pure rules) + `ForestLanding.safe_pod_ground`: the pod keeps Lumen's spot unless it is on a live
  thorn patch (burned patches are harmless), otherwise the nearest ring spot (0.75 m steps up to 9 m, ties toward the explorer's last
  supported spot) that has 1.0 m clearance from every live patch, solid supported ground at the explorer's height (the save loader's
  `_supported_checkpoint`, slope <= 45 deg, not the river), and no wall or gap between it and the last supported spot. Same world layer:
  surface of the home planet only; caves/underwater/dungeons keep their existing return-to-surface rule. If nothing qualifies the last
  supported spot is used. The Emberling pod uses the same rule (`phase2a_controller.ember_ground`).
- **Old saves:** a pod already inside a live patch is moved on load (`_repair_unsafe_pod`, after the thorn patches are synced). Only the pod
  position changes; items, Beacon and Lumen's state are untouched; a pod on a burned patch is left alone; the repair is stable (a second
  load does not move it again). Saved Emberling pods are not repaired (not reported; open).
- **Tests:** `tests/qa/test_pod_placement_4x_qa.gd` (45 checks): unsafe repro, clearance, same layer, support, reachability (no wall),
  opening the pod from outside with real E and no damage, thorn-damage death (no enemy), two repeated deaths (same single pod, item total
  unchanged, one marker, <= 1 Beacon), save/reload, old-save repair x3, burned patch; `tests/unit/test_pod_placement_4x.gd` (14).

## 2. P1-B — the ship hides the explorer
- **Cause (confirmed):** the roof already went translucent on the ramp apron, but the four hull walls (2.0 m, opaque) and the side
  armour pods stayed opaque. With the shipped camera (pitch -36, yaw -18) their shadow falls north-east: the explorer was fully hidden
  beside the ramp (z 12-12.5, x -3..-1 and 1.5..3.5) and along the east flank (x 4.0, z 13.5-16.5).
- **Before / after (`tools/qa/scan_ship_occlusion_4x.gd`, 686 cells, 0.5 m grid, feet/middle/head vs. the triangles of every opaque
  ship mesh along the camera forward vector):** fully hidden 26 -> 0; two of three body points hidden 39 -> 0
  (`docs/evidence-4x/p1b-scan-before.txt`, `p1b-scan-after.txt`). Rendered (Xvfb, OpenGL 3, llvmpipe) before/after:
  `docs/evidence-4x/p1b-before-after.png` (rows A, B, C, then D = clear trail, unchanged).
- **Fix (smallest):** `ShipInterior.hull_hidden_points` (camera-forward ray vs. the wall/pod/roof boxes, >= 2 of 3 body points) extends the
  existing TRANSLUCENT state: roof 0.18 and now also the walls + side pods 0.22. Old ramp-apron rule kept. Inside the cabin the roof hides as
  before and the walls stay solid. Visual materials only.
- **Preserved:** wall colliders (layer 1) untouched while faded; a ray through a faded wall is still blocked; the battery station cannot
  be used through the wall from outside; clear-view cells (south, far west, trail, west of the pods) keep alpha 1.0 and the camera
  transform is unchanged; walking in and back out restores opaque materials.
- **Tests:** `tests/qa/test_ship_occlusion_4x_qa.gd` (24 checks). Existing ramp checks in `test_forest_landing` unchanged.
- **Open:** the capture is llvmpipe, not a real GPU. The faded walls use the existing roof-fade shader (same look as the roof).

## 3. P2 — Work objective after role selection and reload
- **Verified:** reproduced, cause local. When the demo asks for the other role ("Trip 1 done with Follow. Now try Work at the pet pad"),
  `GameState1B.objective()` looked only at the last trip's role, so the text stayed after Work was selected, after 5 s and after save +
  reload (the saved state was right: `pet_status` working; only the derived text was stale) until a Work trip was deposited.
- **Fix:** if the pet's current role is one that was not tried yet, the objective is `Head north for violet ore (Lumen: Work)`
  (same line the first trip uses); selecting Follow again reopens "try Work". Out in the field the existing "Find violet ore" text takes over.
- **Tests:** `tools/qa/repro_work_objective_4x.gd` (before/after in `docs/evidence-4x/p2-*.txt`),
  `tests/qa/test_work_objective_4x_qa.gd` (17), two checks in `tests/unit/test_1b_rules.gd`.
- **Shortcut guidance (record for retest, unchanged):** selecting Follow toasts "FOLLOW. Its mint light opens the dark shortcut; the station
  stops."; Work toasts "WORK. It makes battery cells for your flashlight; the shortcut stays sealed." and re-seals the shortcut
  (`assign_role`). The objective after Work says "Head north for violet ore" without saying that the shortcut is sealed: a tester who
  picks Work first has to take the thorn detour. Retest: does a first-time player understand that without the toast?
- **Onboarding priority (record for retest, unchanged):** Opening Sequence (`ExperienceState.OPENING_STEPS`): ship_landed -> tools_ready ("Visit
  the Pet Pad") -> lumen_ready ("Step Outside") -> first_harvest -> first_craft; it advances from state (pet role set, left the ship,
  bag, structures), so choosing Work counts the same as Follow. HUD objective order (`ForestLanding._objective_text`): Beacon / Pod rescue,
  then survey, rover, drone, forest-route hints, then `GameState1B.objective()`. State tips (`AUTO_TIP_ORDER`): first_damage, first_ore,
  bag_full, guardians_intro, first_dive, first_egg, first_machine, first_npc, planet_ready, then the paced guidance tips lamp_power,
  companion_optional, guardians_goal. Retest the first 5 minutes with Work chosen first.

## 4. Verification
Section 6 (filled in after the final run).

## 5. Open findings
- The 4X report/bundle and the owner's saves were unavailable (section 0); P1-B angles are stand-ins.
- Saved Emberling pods inside a thorn patch are not repaired on load (the new-death rule covers them).
- P1-B needs a look on a real GPU / the owner's two angles. Partial overlap by the south thrusters and the roof canopy rim from other
  positions was not reported and is not changed.
- Carried from 4W-06: Web QA groups `boot-save-frontier`, `commercial-4u`, `civilization-4o` are slow-runner flaky; Issue M; Esc closes the whole menu.
