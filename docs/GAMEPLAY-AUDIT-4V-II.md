# STARLiT — Gameplay Audit (Phase 4V-II)

Status: PASS · BUG FOUND · PARTIAL · NOT TESTED · BLOCKED · NEEDS HUMAN REVIEW.
A system is PASS only with a named test or run behind it. Code existing in the repository is not evidence.
Agent runs are not human playtests.

## How to read this table

- **PASS** = a named test ran green on this branch in this session, or CI 48180437356 on identical game code (the diff
  `ee9aada..HEAD` touches no file under `scripts/`, `scenes/`, `data/`, `shaders/`, `assets/`).
- **PARTIAL** = part of the system has a test; the gap column says what does not.
- Not one system is NOT TESTED, but several PARTIAL rows are exactly that for the named gap.
- Per-system fields the master prompt lists (purpose, UX friction, reproduction, model) are only written where a finding exists:
  see BUG-REGISTER-4V-II. A system with no finding has none to write.
- Agent runs are not human playtests.

## 47 systems

| ID | System | Status | Evidence (this session unless marked CI) | Gap / note |
|---|---|---|---|---|
| 01 | Main menu | **PARTIAL** | Web 4V steps 1-4 (menu, settings; CI 48180437356 on identical game code), `test_ux_4v` 29/0 | keyboard-only navigation and focus order not tested |
| 02 | New game creation | **PASS** | Web 4T fresh-save 16/16 (CI), `test_phase4v_qa` QA-J saves; agent run PLAYTHROUGH-4T | — |
| 03 | Difficulty selection | **PARTIAL** | `Phase2AState.DIFFICULTIES` = explorer / standard / hardcore, validated on load (main suite); menu row exists | drain multipliers (0.5x / 1x / 1.5x) not measured in play; AGENTS.md still says "Critical" (4V2-04) |
| 04 | Opening sequence | **PARTIAL** | Web boot + 4V Web (CI) | first-time comprehension needs a human |
| 05 | Tutorial | **PARTIAL** | 4V auto tips: every tip has a trigger (`test_ux_4v` 29/0) | whether a new player understands the tips: PENDING HUMAN REVIEW |
| 06 | Player movement | **PASS** | new `test_audit_4v2_qa` 26/0 (Input actions), `test_phase4t_qa` 24/0, `test_phase4o_qa` 130/0 marsh gap | — |
| 07 | Dash | **PASS** | `test_audit_4v2_qa` M-A 8 directions 3.34 m each, no launch / fall; M-C seam from 4 start z, both ways; M-B wall | dash on ramps / bridge / cliff edge not probed |
| 08 | Camera | **PARTIAL** | `test_camera_rmb_boss_qa` 42/0, tree fade in 4D QA 44/0 | obstruction by tall props and by machines in a 240-building factory not measured |
| 09 | Floor collision | **PASS** | `test_frontier_floor_minimap_qa` 19/0, M-C min y 0.00 over the z = -3 seam, 10-seed feature rules | unloaded-chunk edge while Dashing only covered by the ground-support guard in code |
| 10 | Environmental collisions | **PARTIAL** | wall: M-B (3 angles, never inside the footprint); trunks: 4N QA; marsh rim: 4O QA | crystal pillars, machines, ship hull not probed one by one |
| 11 | Target lock | **PASS** | `test_phase4o_qa` (RMB locks, empty ground clears, no walk order), `test_camera_rmb_boss_qa`, 4N QA 60/60 RMB clicks on moving animals | — |
| 12 | Weapon attacks | **PASS** | `test_phase4s_qa` 13/0 (7 families fire live), `test_camera_rmb_boss_qa` | per-weapon cooldown and damage tables rely on unit tests only |
| 13 | Mining | **PASS** | `test_overhaul_qa` 31/0 (E strike +1 ore, charge -1), 4J QA 25/0, 4K QA 235/0 walls | — |
| 14 | Tree cutting | **PARTIAL** | cutting tool tier + harvest rules in 4J QA | no dedicated real-input cut test on a tree in this audit |
| 15 | Harvesting | **PASS** | 4J QA, 4N QA (pod hold 0.9 s, cancel safe), Web 4N 19/19 (CI) | — |
| 16 | Inventory | **PASS** | `test_ux_4v` bag 5 / 8, 4J QA full-bag, bag row fix 4V2-01 | — |
| 17 | Storage | **PASS** | `test_phase4h_qa` 29/0 (locker, Cargo Expansion), Guardian reward overflow goes to the unlimited locker (`GuardianState.claim_reward`) | — |
| 18 | Crafting | **PASS** | 4J QA, recipe graph audit: 0 unobtainable inputs, 0 cycles (`tools/qa/audit_resources_4v2.py`) | — |
| 19 | Equipment | **PASS** | `test_phase4r_qa` 22/0, `test_phase4s_qa` 13/0 | — |
| 20 | Suit modules | **PARTIAL** | 6 Guardian modules in 4R rules | in-scene effect of each module not probed |
| 21 | Health | **PARTIAL** | player HP in camera / boss QA, `GuardianState.bonus_max_hp` | regen / death loop balance: PENDING HUMAN REVIEW |
| 22 | Oxygen | **PASS** | `test_phase4f_qa` 37/0, 4K hazards (gas / heat / O2) | — |
| 23 | Hunger | **PARTIAL** | 4D QA bars, 4E QA eat | drain rate vs. exploration time not measured (SURVIVAL section) |
| 24 | Thirst | **PARTIAL** | same as Hunger | same |
| 25 | Energy | **PARTIAL** | flashlight and cells in the main suite (1B) | — |
| 26 | Farming | **PASS** | `test_phase4e_qa` 36/0, 4N QA 62/0, Web 4N (CI) | — |
| 27 | Wild creatures | **PASS** | `test_frontier_wildlife_cave_qa` 21/0, 4N fauna, `test_wetland_ecology` | — |
| 28 | Creature capture | **PASS** | 4L rules in the main suite, Web 4L (CI) | — |
| 29 | Companion AI | **PARTIAL** | `test_phase4l_advanced_qa` 312/0 (modes assist / defensive / guard / passive / stay / return) | "does not attack a calm animal the player only aims at" not asserted |
| 30 | Breeding and evolution | **PASS** | `test_phase4l_advanced_qa` 312/0 | — |
| 31 | Mounts | **PASS** | `test_phase4l_advanced_qa`, `test_companion_advanced_scene` | mount through a seam not probed |
| 32 | Base construction | **PASS** | `test_phase4h_qa` 29/0, `test_phase4p_qa` 23/0 | — |
| 33 | Base repair | **PARTIAL** | repair appears in 4O / 4K / 4I QA | no dedicated repair-and-refund audit |
| 34 | Industrial machines | **PASS** | `test_phase4m_qa` 314/0 | — |
| 35 | Logistics and power | **PASS** | `test_phase4m_qa` 314/0, `test_phase4p_qa` | 240-building scale: see PERFORMANCE (U2) |
| 36 | Rover | **PASS** | `test_rover_scene`, `test_phase4i_qa` 23/0, Web rover (CI) | — |
| 37 | Drones | **PASS** | `test_drone_scene`, Web drone (CI) | — |
| 38 | Underground layers | **PASS** | `test_phase4k_qa` 235/0 (BFS on several seeds, L-1..L-5) | — |
| 39 | Swimming and diving | **PASS** | `test_phase4f_qa` 37/0, `test_aquatic_4u`, Web 4T pond swim (CI) | — |
| 40 | Procedural frontier | **PASS** | `test_world_4t_rules` (10 seeds), new `test_audit_4v2` (1732 features / 4662 points, none inside a wall, none off its chunk), `test_phase4t_qa` 24/0 | real-physics traversal only on seed 40291 |
| 41 | NPC and trading | **PASS** | `test_phase4o_qa` 130/0 | — |
| 42 | Dungeon and discoveries | **PASS** | `test_phase4o_qa`, `test_phase4t_qa` QA-C (claim with E, supported ground) | — |
| 43 | Base raids | **PASS** | `test_phase4o_qa`, `test_reload_soak_4o` 20/0 (raid reload) | — |
| 44 | Guardian combat | **PASS** | `test_camera_rmb_boss_qa` 42/0 — Vespara, Kryolith, Neravoss fought with real LMB shots both ways, weak point, underwater rule, defeat | the player's HP is refilled during the final burn-down, so an unassisted fight is not proven; feel and difficulty: NEEDS HUMAN REVIEW |
| 45 | Guardian loot and rematch | **PASS** | `test_phase4r_guardians` (rematch, 0 duplicate Cores, bag-full overflow to the locker), `test_phase4r_qa` 22/0 | — |
| 46 | Guardian Energy Capsule | **PASS** | `test_phase4r_qa` 22/0, `test_phase4g_qa` 24/0 | — |
| 47 | Save, load, migration, reload | **PASS** | `test_phase4v_qa` J, 100-load soaks in 4P / 4Q / 4R / 4S / 4V, `test_reload_soak_4o` 20/0, 300-load memory audit (this session) | legacy V1 / V2 fixtures are in the main suite; malformed block rejection is per block |

Totals: PARTIAL 14, PASS 33 (47).

## Survival without unnecessary stress (section 13, from tuning, not from play)

Values are read from `data/definitions/tuning_1b.json` (`route`, `underwater`) and `Phase2AState.survival_drain_mult()`.
They were not changed: there is no playtest data that says they are wrong.

| Vital | Standard rate | Full bar lasts | What happens at 0 | Explorer x0.5 / Hardcore x1.5 |
|---|---|---|---|---|
| Hunger | 0.2 / s (start 80) | 500 s (8.3 min) | walk speed x0.8 (`route.empty_speed_scale`); no damage, no death | 1000 s / 333 s |
| Thirst | 0.35 / s (start 70) | 286 s (4.8 min) | same x0.8 | 571 s / 190 s |
| Oxygen (diving only) | 1.0 / s, sprint x1.8; refills 25 / s at the surface | 100 s (150 s with the rebreather) | damage tick every 2 s; Neravoss arena has a vent | Guardian modules scale it |

- Drain only starts once the player gathers the first route resource (`started`), so a new player is not on a clock at the ship.
- Starvation never kills; it slows the explorer by 20 %. That matches "survival without household chores", but the same fact means
  food and water have little pull in Standard. Whether the bars motivate anything is a PENDING HUMAN REVIEW question.
- One ration gives food +35 (175 s of hunger) and water +45 (129 s of thirst): about 0.5 water per minute at Standard if a player wanted
  to stay topped up, against a bag of 5 stacks (water stack size is in `content_1b.json`). Most players will simply ignore the slowdown.
- Explorer / Standard / Hardcore only scale this drain (and Hardcore adds permanent loss of a downed pet). No other system reads the difficulty.
- Open: AGENTS.md still names the first difficulty "Critical" (4V2-04); the code and the menu say "explorer".

## Guardian numbers (combat feel, from data)

| Guardian | HP | Hit damage | Telegraph | Cooldown / recover | Player HP |
|---|---:|---:|---:|---|---:|
| Vespara | 600 | 1 | 0.90 s | 2.2 s / 1.4 s | 5 |
| Kryolith | 900 | 2 | 1.05 s | 2.5 s / 1.6 s | 5 |
| Neravoss | 1200 | 2 | 0.95 s | 2.1 s / 1.5 s | 5 |

Starter weapon damage by tier: 30 / 52 / 85 (weak point x1.75). A boss dies in 20-47 hits at tier 1, so the difficulty comes from
reading the telegraph and staying out of range, not from HP. Five HP and 1-2 damage per hit means 3-5 mistakes per fight. Whether that
feels fair is NEEDS HUMAN REVIEW; the real-shot QA refills the player's HP during the final burn-down, so no run proves an unassisted win.

## Performance (section 22) — CPU / HEADLESS ONLY, not a GPU benchmark

`godot --headless --path . -s res://tools/qa/benchmark_4v.gd -- 3` in this container (dummy renderer, `draw_calls=0`, vsync n/a),
SHA `9271493`, game code identical to `ee9aada`. The mean frame is pinned near 6.9 ms by the engine's frame cap in headless mode, so
read p99, 1 % low and physics time, not the mean. RTX 3050: PENDING HARDWARE. Public live check: not part of this phase.

| Scenario | 4V-I p99 / 1 % low | now p99 / 1 % low | now physics ms | nodes |
|---|---|---|---:|---:|
| 01 Ship Hub + Capsule | 10.30 / 87.6 | 9.92 / 100.0 | 3.05 | 2926 |
| 02 dense Root Forest | 12.76 / 73.3 | 12.72 / 74.7 | 8.30 | 3563 |
| 05 Frontier streaming | 12.51 / 75.0 | 12.33 / 74.5 | 11.96 | 3386 |
| 09 Vespara (engaged) | 11.07 / 79.8 | 9.49 / 102.8 | 4.99 | 3072 |
| 10 Kryolith (engaged) | 13.12 / 72.4 | 11.68 / 65.5 | 9.17 | 3456 |
| 11 Neravoss (engaged, diving) | 11.28 / 86.9 | 11.82 / 75.4 | 7.53 | 3425 |
| 13 factory, 242 buildings | 19.47 / 44.1 | 20.10 / 45.0 | 13.09 | 5743 |
| 14 factory + raid + rain + capsule | 21.16 / 42.1 | 19.24 / 46.6 | 15.72 | 5478 |
| 15 settlement with NPCs | 20.37 / 44.8 | 18.70 / 48.5 | 15.55 | 5824 |
| 17 Underwater Reef | 22.67 / 33.7 | 20.87 / 43.1 | **25.97** | 6089 |

- Every Guardian scenario was measured engaged (the benchmark prints INVALID otherwise); `transit_result=PASS`, 4 / 4 beacon round trips, nodes +0,
  orphans +0, objects +0, static RAM +0.0 MB after warm-up.
- No regression against 4V-I (the game code did not change; differences are run-to-run noise).
- The heaviest physics cost is the Underwater Reef (26 ms per physics step on this CPU, 6089 nodes) followed by the factory / settlement
  scenes (13-16 ms). If a frame budget problem shows up on real hardware, look there first. Single-thread Web will be slower than this headless run.
- 300-load memory audit: static RAM +0.00 / +0.04 / +0.04 MB per 100 loads, nodes / orphans / resources +0, replaced states alive 0
  (the audit's own WeakRef list adds the +100 objects per 100 loads that PERFORMANCE-4V explains).

## Acceptance (master prompt section 24), honest status

| Criterion | Status |
|---|---|
| Previous work recovery documented | DONE (PROGRESS-4V-II U0): nothing recoverable beyond the pushed art kit |
| Git base verified | DONE (`ee9aada` = `origin/playtest`) |
| All 47 systems have an explicit status | DONE: 33 PASS, 14 PARTIAL |
| Confirmed P0 / P1 fixed or blocked | no P0 / P1 found by these checks |
| Important P2 fixed | 4V2-02 open (test coverage note); no gameplay P2 found |
| Real-input movement tested | DONE (`test_audit_4v2_qa` 26 / 0, Web fresh-save run) |
| Guardian combat tested | PASS by real shots, all three; unassisted-fight balance NEEDS HUMAN REVIEW |
| Resource progression audited | DONE for the data graph; play-through of crafting PARTIAL |
| Save compatibility verified | DONE through the existing suites (main 3372 / 0, 100-load soaks, 300-load audit) |
| UI interaction verified | PARTIAL: 4V UI resolution QA and Web 4V 22 / 22; keyboard navigation not tested |
| No item duplication / unintended loss | none found; Guardian rewards overflow to the unlimited locker |
| No known progression softlock | none found by these checks; not proven by a full human run |
| No unresolved regression | main 3372 / 0, QA suites green |
| Performance status documented | DONE, CPU / HEADLESS ONLY; RTX 3050 PENDING HARDWARE |
| Fresh-save playtest evidence | 7.4 min real, agent, one route; NOT 30 minutes; not a human playtest |
| Tripo readiness document | DONE (`TRIPO-3D-READINESS.md`) |
| Handoff complete | DONE |
| Feature branch pushed | DONE |
