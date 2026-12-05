# STARLiT Phase 4O — Handoff (Alien Civilization, Economy, Dungeons, Base Defense)

Branch `feature/starlit-phase-4o-alien-civilization` from `origin/playtest` `8ed44e2` (Phase 4N).
Godot 4.7.2, GL Compatibility, Jolt. The checkpoint log below is updated at every checkpoint (O0–O10).

## Checkpoint log

| Checkpoint | Commit | State |
|---|---|---|
| O0 Stabilization | (this commit) | Marsh gap widened; controls audit; 10-loop memory check; Phase 4O QA suite + CI step |

## O0 — Stabilization

### Baseline (clean worktree of `8ed44e2`)

- Main suite: **2215 / 2215**, 0 failed (same as the 4N report).
- QA suites: see the table in [TESTING-4O](TESTING-4O.md) once O10 lands; O0 re-ran the suites that touch the
  marsh, the frontier and RMB on this branch (`test_phase4n_qa`, `test_wetland_ecology`,
  `test_frontier_wildlife_cave_qa`, `test_frontier_floor_minimap_qa`, `test_camera_rmb_boss_qa`).

### 1.1 Marsh gap (explorer stuck at (43.5, 0, -18))

Root cause: three wall boxes left a single 0.25 m capsule-centre row free at z = -18.0:

| Wall | Was | Now |
|---|---|---|
| `CrystalHighlands/WallWest` | x 43..44, z -17.5..-4.5 | z -16.6..-4.5 (`Vector3(43.5, 1.1, -10.55)`, size `(1, 2.2, 12.1)`) |
| `GiantRootForest/WallSouthEast` | x 34.8..44.0, z -19.2..-18.4 | x 34.8..41.6 (`Vector3(38.2, 0.7, -18.8)`, size `(6.8, 1.4, 0.8)`) |
| `GiantRootForest/WallEastSouth` | x 43.8..44.6, z -22.1..-18.9 | z -22.1..-20.1 (`Vector3(44.2, 0.7, -21.1)`, size `(0.8, 1.4, 2)`) |

- The free capsule-centre band is now ≥ 2 m (actual clear width ≈ 2.6 m) between the south Frontier, the
  Bioluminescent Wetlands and the Giant Root Forest. A circle of the rover's half width (r 0.85) also has a
  connected path (`tools/qa/probe_marsh_gap.gd -- 36 48 -22 -14 0.85`).
- Edited in `tools/build_forest_landing.gd` and, by hand, in `crystal_highlands.tscn` /
  `giant_root_forest.tscn` (transform, BoxShape3D, BoxMesh size and subdivision only). The generator is not
  deterministic (it re-rolls `unique_id`s and auto-names in ~17 scenes), so a full regenerate would bury the
  change in noise; the hand edit matches what the generator writes for the new sizes.
- Visual = collision (same box). The minimap and streaming read the chunk scenes, so nothing else changes.
  Wildlife homes are not near the gap.
- Test: `tests/qa/test_phase4o_qa.gd` holds real WASD (and Dash) both ways south ↔ wetlands and south ↔ Giant
  Root. On the old walls 3 of 5 walks stall at x ≈ 44.3, z ≈ -17.6; on the new walls all pass.

### 1.2 Controls audit

- RMB (`click_order`) never issues a walk order any more: `PlayerController._physics_process` clears the move
  and the lock, then locks an enemy/mineral under the cursor. `ClickOrders.place_order` has no live caller
  (only tests). RMB on empty ground therefore clears the lock and does not move the explorer (tested).
- A modal panel (`ui_modal_open`) swallows RMB: no lock, no walk (tested with the Inventory open).
- Build Mode reads RMB as an action and still cancels on RMB (tested).
- I / O / J / H / 8 / M open their tabs, Esc closes them (tested). F, K tested. All letter keys A–Z and 0–9
  are bound; Phase 4O UI keys must use free keys (F1, F2, F4–F7, `,` `.` `/` `;` `'` `[` `]` `-` `=` `` ` ``).

### 1.3 Memory (10 loops Surface → Frontier → Wetlands → Underground → Surface)

`godot --headless --path . -s res://tools/qa/memory_loop_4o.gd -- 10` (headless, no 4M factory loaded):

| Sample | Nodes | Orphans | Objects | Resources | Static MB |
|---|---|---|---|---|---|
| After warm-up loop | 2396 | 0 | 6185 | 1238 | 183.9 |
| Loops 1–10 | 2396 (every loop) | 0 | 6185 | 1238 | 184.0 |
| Growth | +0 | +0 | +0 | +0 | +0.1 |

The 4N figure (4786 nodes) includes a 242-building factory; this loop measures the base world. CI runs it.
