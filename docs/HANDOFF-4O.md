# STARLiT Phase 4O — Handoff (Alien Civilization, Economy, Dungeons, Base Defense)

Branch `feature/starlit-phase-4o-alien-civilization` from `origin/playtest` `8ed44e2` (Phase 4N).
Godot 4.7.2, GL Compatibility, Jolt. The checkpoint log below is updated at every checkpoint (O0–O10).

## Checkpoint log

| Checkpoint | Commit | State |
|---|---|---|
| O0 Stabilization | `689359f` | Marsh gap widened; controls audit; 10-loop memory check; Phase 4O QA suite + CI step |
| O1–O4 rules | `22fdae4` | Factions, reputation, economy, quests (rules + data + SaveV3 blocks, 71 unit checks) |
| O1–O4 scene | `27010da` | 4 settlements + 16 NPCs (routines), dialogue/trade window, Journal [F2] / Factions [F4] / Atlas, HUD tracker, minimap markers (66 integration checks) |
| O5–O7 | (this commit) | 4 dungeons (5 puzzle types), 6 enemy kinds (telegraphed attacks), 10 defense buildings in Build Mode, raids, turrets, patrols; dungeons_4o / defense_4o (101 unit + 56 integration checks) |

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

## O1–O4 — Factions, settlements, NPCs, economy, quests

| Piece | File |
|---|---|
| Data (generated) | `data/definitions/civilization_4o.json` ← `python3 tools/data/make_civilization_4o.py .` (also appends the 10 Phase 4O items to `content_1b.json`, idempotent) |
| Data access | `scripts/game/civ_db.gd` (`CivDB.load_default()`) |
| Factions / reputation / settlements / NPC routine | `scripts/game/civilization_state.gd` (`state.civ`, SaveV3 `civilization_4o`) |
| Star Credits, shops, dynamic prices | `scripts/game/economy_state.gd` (`state.market`, SaveV3 `economy_4o`) |
| Quest Manager | `scripts/game/quest_state.gd` (`state.quests`, SaveV3 `quests_4o`) |
| Settlements + NPC actors (scene) | `scripts/world/settlement_controller.gd` (`ForestLanding.settlement_ctl`, node `Level/Settlements`) |
| Dialogue + trade window | `scripts/ui/dialogue_panel.gd` (`ForestLanding.dialogue_ui`) |
| Journal / Factions / Atlas / Defense window + HUD tracker | `scripts/ui/civ_panel.gd` (`ForestLanding.civ_ui`) |
| Frontier clearings | `FrontierState.in_civ_clearing()` drops procedural nodes/props/wildlife inside settlements and round dungeon gates |

Settlements (all on full Frontier chunks, away from core floors):

| Id | Faction | Rect (x, z, w, d) | Entrance |
|---|---|---|---|
| `verdari_grove` | Verdari | 38, 15, 12, 12 (south of the road, chunk 0,1) | (44, 14.6) |
| `kharuun_forgehold` | Kharuun | 70, -17, 12, 12 (highlands, chunk 2,-1) | (76, -4.6) |
| `nymari_haven` | Nymari | 68.5, 13.5, 15, 15 around the glow pool (chunk 2,1) | (70, 13) |
| `ashen_outpost` | Ashen Syndicate | 86, -1, 12, 12 astride the road (chunk 3,0) | (86.4, 5) |

Keys: **F2** Quest Journal, **F4** Faction Directory (every letter and digit was already bound). E on an NPC
talks. Esc closes / goes back from Trade. The Nomad Micro-Camp trader is untouched.

Economy invariant (tested over every shop × item × pressure × tier): buy multiplier is clamped to 0.60–1.80
after reputation, sell multiplier to 0.20–0.55, buy rounds up and sell rounds down, so no sell price anywhere
reaches any buy price anywhere.

Old saves: no 4O blocks → fresh standing (start reputations), 40 Star Credits, empty journal. Predicate
objectives (guardian bosses, AETHRON, nav core, dungeons, settlements, scans, items) credit the moment the
quest unlocks, so earlier progress counts. The nav core / Cinder Spire unlock is not gated by quests.

## O5–O7 — Dungeons, enemies, base defense

| Piece | File |
|---|---|
| Dungeon rules (puzzles, doors, fights, reward, inside) | `scripts/game/dungeon_state.gd` (`state.dungeons`, SaveV3 `dungeons_4o`) |
| Enemy loot RNG + kill awards | `scripts/game/enemy_rules.gd` (`EnemyRules`) |
| Defense HP / ammo / power / filters, raids, patrols | `scripts/game/defense_state.gd` (`state.defense`, SaveV3 `defense_4o`) |
| Enemy actor (6 kinds) | `scripts/world/enemy_4o.gd` (`Enemy4O extends WildlifeBody`) |
| Gates + instanced zones | `scripts/world/dungeon_controller.gd` (`ForestLanding.dungeon_ctl`, `Level/DungeonGates`, `DungeonCtl/Dungeon_<id>`) |
| Defense buildings, turrets, traps, raiders, patrols, Defense tab | `scripts/world/defense_controller.gd` (`ForestLanding.defense_ctl`, `Level/Defense`) |

- Dungeons are zones at y -200 (x 0 / 80 / 160 / 240), rooms 12 × 10 m along +x. While inside,
  `GameState1B.in_dungeon()` is true: Frontier chunks, settlements, weather, Build Mode and the drone are off,
  the floor base is the zone floor, and a save made inside reloads inside (`DungeonController.safe_load_point`
  checks the spot against the room layout). Death inside drops the Beacon at the gate.
- Puzzles: light (turn mirrors until the beam passes), crystal (turning one turns its right neighbour),
  power (a switch flips its neighbours), pressure (walk the plates in the mural's glyph order), repair (pick up
  the spare parts; a Repair Kit replaces one). Start states are hashed from the ids, never solved, always solvable
  (tested by solving every room through the public moves).
- Enemies: melee / ranged / slam, each telegraphed on the floor (ring or line) and resolved where the explorer
  stands when it ends. Scout falls back below 30 %, Defender guards after 3 hits, Warden takes half damage
  except while recovering, Drone hovers. Kills: civ counter, reputation (Ashen −2 / rivals +1), quest `defeat`
  event, Star Credits, loot on the saved RNG.
- Defense buildings are outpost modules (Build Mode [B] → [9] → Defense; surface only; X dismantles). E loads
  ammo / changes a turret's target filter / repairs with a Repair Kit. Turrets need power (a charged Power Unit
  in range), ammo and line of sight on the world layer; Ammo Depots refill empty turrets in 8 m.
- Raids: WARNING → APPROACH → ASSAULT → RETREAT → RECOVERY → COMPLETED → IDLE (8 min cooldown). Scheduled when
  "Ashen Threat" is active with a turret built, or after the Archive quest while the Ashen are Distrusted or worse.
  Raider HP is saved, so a reload mid-raid restores the same raid. Won → `defend` objective; lost → defend quests fail.
- Ashen patrols: Burnt Road (62, 6), Slag Ridge (96, −10), Ash Wallow (58, 30); a wiped squad returns after 5–7 min.
