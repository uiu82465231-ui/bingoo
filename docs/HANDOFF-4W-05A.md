# Handoff · Phase 4W-05A · Core Architecture, True Pause & Interaction Integrity

- Model: Gemini 4 Neon (High)
- Engine: Godot 4.7.2-stable (Windows local headless, `--fixed-fps 60`)
- Base: `claude/starlit-4w04-survival-recovery` @ `c41f9822c13230aa6655c396f7e77c42b98ccc5a` (`c41f982`)
- Previous CI-tested SHA: `afc990d799a89925797fc7d09c1ab16a69d7c66d` (confirmed direct ancestor of `c41f982`; only diff is `docs/HANDOFF-4W-04.md`)
- Branch: `neon/starlit-4w05a-core-integrity`

## A0 · Baseline Verification & Defect Reproduction (on unmodified `c41f982`)

Baseline spot-checks on `c41f982`:
- `test_interact_priority_4u`: **49 passed, 0 failed** (runtime, headless)
- `test_survival_recovery_4w04_qa`: **103 passed, 0 failed** (runtime, headless)

Minimal reproduction results on unmodified `c41f982` (`repro_a0.gd`, real `forest_landing.tscn` at 60 Hz):

| ID | Finding | Status | Evidence |
|---|---|---|---|
| P1 | Enemy (`PrototypeEnemy`) keeps advancing during Esc pause | **Confirmed (runtime)** | `_state_time` +0.5000 s over 30 paused frames |
| P2 | Player cooldowns (`fire_cooldown`, `dash`) keep ticking during Esc pause | **Confirmed (runtime)** | `fire_cooldown.time_left()` 2.0000 -> 1.5000 over 30 paused frames |
| P3 | Companion nodes (`PetController`, `EmberPet`) keep ticking during Esc pause | **Confirmed (runtime)** | `PetController._t` 1.0833 -> 1.3333 (+0.2500 s) over 15 paused frames |
| P4 | `ActionJuice` telegraph / burst tweens & timers expire during Esc pause | **Confirmed (runtime)** | `spawn_guardian_telegraph` (0.4 s) freed (`is_instance_valid=false`) during 40 paused frames |
| P5 | Other node-driven world systems (`AethronBoss`, `CrystalGuardian`, `Enemy4O`, `WetlandEcology`, `UnderwaterZone`, `RootForestWind`, `WildlifeBody`) keep running during Esc / Star Map / focus loss | **Confirmed (static + runtime)** | All run `_physics_process`/`_process` directly; `defense_ctl`/`dungeon_ctl` only sync `Enemy4O.paused` from `ui_modal_open` inside skipped ticks |
| P6 | Nested pause ownership clobbers `movement_locked` | **Confirmed (runtime)** | Open Star Map -> open Esc -> close Esc: `map_open=true` yet `movement_locked=false` |
| P7 | Focus loss does not lock player or pause nodes | **Confirmed (runtime)** | `FOCUS_OUT`: `explicit_pause=true`, yet player moved `1.1250 m` and enemy `_state_time` +0.2500 s |
| P8 | Nested ordinary modals clobber `ui_modal_open` | **Confirmed (runtime)** | Open Inventory `[I]` -> open Beacon panel -> close Beacon panel: `inv_open=true` yet `ui_modal_open=false` |
| P9 | Click-through / held-key gaps on modals | **Confirmed (static)** | `StarMap` and `BeaconTravelPanel` lack full-rect mouse-stop backdrops; `menu_ui.close()`/`phase2b.close_map()` do not set `_shoot_needs_release`; `PlayerController._unhandled_input` checks `ui_modal_open` but not `movement_locked` |
| I1 | E / C interact through solid walls | **Confirmed (runtime)** | Solid layer-1 `StaticBody3D` between explorer and `CargoLocker/Use`: `can_use_from=true`, `interact_target=cargo_locker` |
| D1 | Ordinary panels (`[I]`, `[O]`, `[H]`, dialogue, civ, Beacon) are NOT global pause screens | **Intended design (4W-04)** | Confirmed by `test_survival_recovery_4w04_qa` (blocks input + freezes Guardians, survival meters continue) |

### Architecture Plan
- **A1 (True Pause & Input Integrity):** Add a single central pause & modal ownership coordinator owned by `ForestLanding` (extending `explicit_pause()` / `combat_paused()`, no competing manager). Explicit pause tokens (`esc_menu`, `star_map`, `focus_lost`) drive `SceneTree.paused = true` with `ForestLanding` remaining `PROCESS_MODE_PAUSABLE` (preserving all 13 culling controllers' `INHERIT`/`DISABLED` toggling) while UI overlays (`menu_ui`, `hud` incl. Star Map, `music`, and a lightweight `PauseDriver` node) use `PROCESS_MODE_ALWAYS`. Modal lock tokens (`esc_menu`, `star_map`, `focus_lost`, `phase4j_ui`, `dialogue_ui`, `civ_ui`, `beacon_panel`, `dying`, `mining`, etc.) prevent nested clobbering and enforce click/held-key isolation.
- **A2 (Interaction Reachability & Prompt Consistency):** Add bounded layer-1 line-of-sight reachability validation to `Interactable.can_use_from(...)` (excluding player and target's own collider, validating reachability before priority in both `[E]` and `[C]`), plus deterministic tie-breaking and invalid/unloaded node guards.
- **A3 (Regression & CI):** Focused unit + scene QA (`tests/unit/test_core_integrity_4w05a.gd`, `tests/qa/test_core_integrity_4w05a_qa.gd`), affected suites, full main regression, and one CI dispatch.

## A1 · True Pause, Ownership, Guardian & Input Integrity (Done)

- **Central pause & modal ownership (`ForestLanding`)**: added `_pause_owners` (`&"esc_menu"`, `&"star_map"`, `&"focus_lost"`) driving `SceneTree.paused` and `_modal_owners` (`&"phase4j_ui"`, `&"dialogue_ui"`, `&"civ_ui"`, `&"beacon_panel"`) driving `player.ui_modal_open`. No competing pause manager.
- **Process mode split**: `ForestLanding` stays `PROCESS_MODE_PAUSABLE` (all 13 culling controllers keep toggling `INHERIT`/`DISABLED` with zero conflicts), so every gameplay node (`Player`, `PrototypeEnemy`, `GuardianBoss`, `AethronBoss`, `CrystalGuardian`, `Enemy4O`, `WildlifeBody`, `WetlandEcology`, `UnderwaterZone`, `RootForestWind`, `PetController`, `EmberPet`, physics, `ActionJuice` timers/tweens) suspends automatically under `SceneTree.paused`. Only `_PauseDriver` (`WeakRef`-held inner Node), `HUD` (incl. Star Map), `MainMenuOverlay` (layer 60), and `MusicDirector4V` run with `PROCESS_MODE_ALWAYS`. Scene teardown (`_exit_tree`) always resets `SceneTree.paused = false`.
- **Additional exploits/gaps fixed in A1**:
  - `PlayerController.clear_orders()` no longer calls `dash.reset()` (eliminates free dash cooldown reset on Esc/menu open); calls `dash.clear_buffer()` instead.
  - `BeaconController4U` post-damage combat lockout converted from wall-clock `Time.get_ticks_msec()` to game-time `_hurt_left_ms` (cannot bypass combat hold by pausing; backward-compatible `_hurt_at_ms` setter retained for test fixtures).
  - `PlayerController._input` / `_unhandled_input` UI click-through guard (`_mouse_shoot_blocked_by_ui`) prevents clicking HUD buttons from firing weapons; `StarMap` and `BeaconTravelPanel` gained full-rect `MOUSE_FILTER_STOP` backdrops.
  - `ForestLanding._move_input()`, `RoverController`, and `_on_mine_requested` now check `is_gameplay_input_blocked()` / `ui_modal_open` / `explicit_pause()`.
  - `DefenseController` and `DungeonController` sync `Enemy4O.paused` from `host.combat_paused()`.
- **A1 focused verification**:
  - `test_core_integrity_4w05a` (unit): **24 passed, 0 failed**
  - `test_core_integrity_4w05a_qa` (scene QA, A1): **52 passed, 0 failed** (zero node/orphan growth over 20 pause cycles: `3004 -> 3004`, orphans `0 -> 0`)
  - Spot checks: `test_survival_recovery_4w04_qa` **103/0**, `test_guardian_combat_4w1b_qa` **308/0**, `test_phase2b_scene` **54/0**, `test_beacon_travel_4u` **53/0**, `test_settlement_scene` **76/0**.

## A2 · Interaction Reachability & E/C Prompt Consistency (Done)

- **Bounded layer-1 LOS reachability (`Interactable.has_line_of_sight_from`)**: runs inside `Interactable.can_use_from()` ONLY after cheap range, height, facing, `enabled`, `is_queued_for_deletion()`, and `can_process()` checks pass (bounded to nearby candidates; zero world-wide raycasting).
- **Self-collider & decorative safety**: excludes the player collider, child colliders (`OreNode`, `HarvestNode`, `DestructibleWall`), parent `CollisionObject3D` (`Rover`, `NPC`, `ForestCamp` props), and single-prop sibling colliders (`BatteryStation`, `CargoLocker`, `Beacon`, `Utility`, `Outpost`, `Industry`, `Defense`, `Construction`, `ShipyardTerminal`) while never excluding multi-collider containers (`Level`, `Ship`, `Shortcut`, `ForestCamp`, `Cave`, `Dungeon`, `Settlement`). Ray height (`+0.65 m` above floor) clears floor slabs and hits solid walls (`0.9–4.0 m`).
- **Reachability before priority + deterministic tie-breaking + prompt/action consistency (`ForestLanding`)**:
  - `_update_interaction()` filters out unreachable targets BEFORE setting `structure_in_range` or applying 4U discovery-marker priority, so an obstructed high-priority station never blocks a reachable discovery marker or resource node.
  - Added `_interact_tie_key()` deterministic tie-breaking on both `_update_interaction()` and `_nearest_craft_point()`.
  - Added `_valid_interact_target()` validation at the top of `_prompt_text()`, `interact()`, and `craft_at_station()` so destroyed, disabled, unloaded, or obstructed cached nodes immediately clear prompts and cannot be executed.
- **A2 focused verification**:
  - `test_core_integrity_4w05a_qa` (A1 + A2): **82 passed, 0 failed** (zero script errors, zero warnings)
  - `test_interact_priority_4u`: **49/0**; `test_progression_4w03b_qa`: **51/0**; `test_rover_scene`: **106/0**; `test_forest_camp`: **27/0**.

## A3 · Full Regression, Affected Scene QA & Handoff

### Regressions Caught & Fixed During A3 Sweep
1. **Mining/harvesting movement-cancel (`ForestLanding._move_input`)**: splitting `is_ui_input_blocked()` from `is_gameplay_input_blocked()` restored WASD movement-cancel while `player.movement_locked` is held by mining/harvesting/excavating, while keeping Rover/Drone/mining cleanly blocked by UI modals and true pause.
2. **Same-frame Esc toggle & external `SceneTree.paused` (`ForestLanding._PauseDriver`)**: added `_last_phys_frame` / `_last_proc_frame` guards so pressing real `KEY_ESCAPE` opens Esc pause without `_PauseDriver` immediately re-reading `is_action_just_pressed(&"star_map_close")` on the same physics frame; added `_tree_paused_by_host` so external `get_tree().paused = true` (e.g. `test_companion_integrity_4w02e_qa`) is respected without being cleared.

### Subsystem Pause Matrix (Under True Pause: Esc / Star Map / Focus Loss)

| Subsystem | True Pause (`SceneTree.paused`) | Ordinary Modal (`[I]`/`[O]`/`[H]`/Dialogue/Civ/Beacon) | Evidence |
|---|---|---|---|
| Player movement / attacks / dash / fire cooldown | **Frozen** | Blocked (cooldowns run per 4W-04) | Runtime (production Input + scene QA) |
| Enemies (`PrototypeEnemy`, `Enemy4O`, `CrystalGuardian`, `AethronBoss`) | **Frozen** | Dungeon/Defense `Enemy4O` paused (`combat_paused`), field enemies run per 4W-04 | Runtime + static |
| Wildlife & ecology (`WildlifeBody`, `WetlandEcology`, `UnderwaterZone`, `RootForestWind`) | **Frozen** | Runs (4W-04 policy) | Runtime + static |
| Companions (`PetController`, `EmberPet`, stamina/morale) | **Frozen** | Runs (4W-04 policy) | Runtime |
| Guardians (`GuardianBoss`: telegraph, execute, hazards, recovery, weak-point, phase, `ActionJuice` tweens) | **Frozen** | Frozen (`combat_paused`) | Runtime |
| Survival (hunger, thirst, lamp drain, ship rest, game clock) | **Frozen** | Runs (4W-04 policy) | Runtime |
| Industry, raids, Beacon post-damage combat hold | **Frozen** | Runs (4W-04 policy) | Runtime |
| UI (`MainMenuOverlay`, `HUD`, `StarMap`, Save/Load) & `MusicDirector4V` | **Active (`PROCESS_MODE_ALWAYS`)** — approved: menu navigation, save/load, audio focus handling; cannot advance gameplay | Active | Runtime |

### Local Verification Results (Godot 4.7.2-stable headless, `--fixed-fps 60`)

| Suite | Result | Script Errors | Evidence Type |
|---|---|---|---|
| **Full Main Regression** (`tests/run_tests.gd`) | **4301 passed, 0 failed** (baseline 4277 + 24 new) | 0 | Runtime headless |
| `tests/unit/test_core_integrity_4w05a.gd` (in main runner) | **24 passed, 0 failed** | 0 | Runtime headless (unit + scene) |
| `tests/qa/test_core_integrity_4w05a_qa.gd` | **84 passed, 0 failed** (incl. real `KEY_ESCAPE`, viewport click-through, A1 + A2) | 0 | Runtime headless (production input + fixtures) |
| `tests/qa/test_survival_recovery_4w04_qa.gd` | **103 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_progression_4w03b_qa.gd` | **51 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_guardian_combat_4w1b_qa.gd` | **308 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_equipment_completion_4w02d_qa.gd` | **55 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_companion_integrity_4w02e_qa.gd` | **11 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_camera_rmb_boss_qa.gd` | **42 passed, 0 failed** | 0 | Runtime headless |
| `tests/qa/test_audit_4v2_qa.gd` / `test_audit_4v3_qa.gd` | **26 / 0** · **40 / 0** | 0 | Runtime headless |
| `tests/qa/test_phase4u_qa.gd` / `test_phase4k_qa.gd` / `test_weapon_4w1_qa.gd` | **27 / 0** · **235 / 0** · **40 / 0** | 0 | Runtime headless |

### Remaining Limitations & Handoff to Phase 4W-05B
- No human playtest, no real GPU visual inspection, no commercial art/audio changes.
- Out-of-scope items preserved untouched for Phase 4W-05B+: weapon balance, Guardian HP/patterns/arenas, companion morale/stamina tuning, hunger/thirst/Medpatch/rest balance, industrial operator rounding, building refunds, Beacon dismantling, keyboard-only menu navigation, and standalone QA false-pass hardening.
- Note: `HUD` (`Hud1B._process`) stays `PROCESS_MODE_ALWAYS` so toast timers fade cleanly while paused; it holds no gameplay state.

## CI hotfix: Web 4M fixture relied on [E] through the fence

**Original failing run:** `48569213342` on `ad2105e` (build-and-headless and 4W-05A scene QA passed, 9/10 Web QA groups passed, deploy skipped).
`industry-living-planet` / `web_playthrough_4m.mjs` failed 3 of 16: (1) `Real [E] loads Cyan Ore ... prompt= bag=12 store={}`,
(2) `the crusher line crafts on Web - crafted=0`, (3) `the cargo drone works its route on Web - Waiting`. The previous green run `48538561567` had passed this group.

**Confirmed root cause: a test fixture defect, not a production regression.** The Web 4M save spawned the explorer at (7, 0, 18), north of the
landing's `SouthEdge` fence (a 17 x 0.5 m solid layer-1 blocker at z 18.5-19); the input storage stands at (7, 0, 20) behind it, 2.0 m away.
Since commit `bd9aa44` the fixture deliberately relied on [E] reaching the storage over the fence. 4W-05A made [E] / [C] respect solid walls, so
the line-of-sight check (`Interactable.has_line_of_sight_from`) now correctly rejects it. Failures 2 and 3 are downstream: with no ore loaded the
crusher never crafted and the drone had nothing to carry.

**Evidence (native, same save, Godot headless):**
- Baseline `c41f982`, old fixture: prompt `Industrial Storage` at the spawn (through the fence).
- `ad2105e`, old fixture: prompt empty; `can_use_from=false`, range ok (2.0 < 2.4), height ok, enabled, can_process true; the layer-1 ray from the explorer
  (y+0.65) to the storage hits `Level/Blockers/SouthEdge` at z=18.5 first. The storage's own collider is excluded as designed (an unexcluded ray hits it).
- Old fixture on the new QA: 8 failures, including bag=12 store=0, crafted=0, drone `Waiting` (the same three CI symptoms reproduced natively).
- A checkpoint on the factory side of the fence is rejected on load (sent to the ship) unless the Frontier chunk is discovered, so the old fixture could not
  simply move the spawn.

**Fix (test data only; no production code changed):** `tests/fixtures/saves/save_v3_4m_web.json` marks Frontier chunks (-2,1), (-1,1), (-2,0) as discovered
(world seed 40291) and spawns the explorer at (5.4, 0, 20), 1.6 m west of the storage on the real Frontier floor. Generator `tools/qa/make_save_fixture_4m.gd`
updated to match; `docs/TESTING-4M.md` and a comment in `web_playthrough_4m.mjs` updated. The Web script's assertions are unchanged.
LOS was not loosened: the wall still blocks, the target's own collider still does not block its own interaction.

**Before / after:** old fixture -> no prompt, E moves nothing, crafted 0, drone Waiting. New fixture -> prompt `Industrial Storage`; real [E] moves the bag's
12 Cyan Ore (bag 12 -> 0, storage 11 after the inserter took one); crafted >= 2 within 20 s of game time; drone Loading / Unloading.

**Regression coverage:** `tests/qa/test_core_integrity_4w05a_qa.gd` gained section `_sec_industry_fixture_4m` (84 -> 108 checks, `MIN_CHECKS` 90): behind-fence
(range ok, LOS blocked, no prompt, real [E] moves no ore, a reachable neighbour wins), repaired fixture (spawn legit, LOS clear, own collider is what a bare ray hits
and is excluded, prompt, exact transfer, crusher, drone, no duplication), Esc pause / resume (no crafting while paused), save -> load.

**Local results on the fixed tree:** main regression 4301 / 0 (no SCRIPT ERROR); 4W-05A scene QA 108 / 0; Phase 4M 314 / 0; 4P 23 / 0; 4U 27 / 0; 4O 130 / 0;
4W-04 103 / 0; 4W-03B 51 / 0; 4W-02E 11 / 0; 4W-01B 308 / 0.

**Not verified locally:** the Web build itself (no export templates here); the Web 4M playthrough is validated only by CI.

**CI after the fixture fix:** run `48686697404`, tested SHA `47abe9bee855a285b73c794aa6b0a668c6a16362` (production code identical to `3dcfe91`).
build-and-headless SUCCESS (4W-05A scene QA, 108 checks, included); deploy SKIPPED; Web QA 8 of 10 groups SUCCESS, including
`industry-living-planet`: `WEB PHASE 4M QA FAILED 0 of 16` (E loads the ore, crafted=2, drone Waiting/Flying/Loading/Unloading).
**Two other Web groups failed, both of which passed on `ad2105e` with identical production code. Not yet explained:**
- `commercial-4u` (`web_playthrough_4u.mjs`): FAIL 17 (`pos=19.15,0,8.52`, a surface position, expected cave `-40` y), FAIL 18 (`[E] claims the Mistfall Grotto Spring`, prompt empty), FAIL 21 (follows).
- `alpha-4v` (`web_playthrough_4v.mjs`): FAIL 8 `RMB lock + [E] mines cyan ore into the bag` (all later steps passed).
Native check of the two E targets involved (cyan ore `cyan_landing_b` around the walk target, and the Luminous Cavern entrance around the walk target): 0 of 45 and 0 of 48
in-range sample positions have their line of sight blocked, so line of sight is not shown to be the cause. No flaky label is claimed: there is no evidence either way yet.
These Web steps cannot be run locally (no Web export templates), and the CI artifacts could not be downloaded from this environment.
**Diagnostic rerun (owner-authorised, failed jobs only):** run `48686697404`, attempt 2, same tested SHA `47abe9b` (production code identical to `3dcfe91`; `e8cf3f8` differs only in this file).
Only `commercial-4u` and `alpha-4v` reran. Results: `commercial-4u` WEB 4U 22/22 passed, `alpha-4v` WEB 4V 22/22 passed. Final state of the run: completed / success; build-and-headless
and all 10 Web QA groups success, deploy skipped.
First failures in attempt 1 (not reproduced in attempt 2): 4U step 17 ended on the surface (`pos=19.15,0,8.52`) after the cave-entry wait had reported `in_cave`; step 18 / 21 followed from it.
4V step 8 (`RMB lock + [E] mines cyan ore`) failed once. Static reading and native line-of-sight sampling (45 positions around the ore, 48 around the cave mouth, 0 blocked) show no deterministic
rejection; the logs do not say which sub-condition failed, and CI artifacts are not downloadable from the agent environment. No shared root cause was found.
Both scripts press E/RMB at wall-clock times on a ~2 fps software renderer; this is a timing-sensitive pattern, but a passing rerun does not prove the cause or that it is fixed.
**Status: READY WITH CI RELIABILITY LIMITATIONS.** No production, test or fixture change was made for these two groups. If they fail again, capture the Web test's own state dump at the first failing step.
## Status
**CI PENDING (READY LOCAL ONLY)** — all local headless tests green (Full Main Regression 4301/0, 4W-05A unit 24/0, 4W-05A scene QA 84/0, 11 other affected scene QA suites 100% green, 0 SCRIPT ERRORs).
- Production code SHA ready for CI: `3dcfe918146cbc4a8df91dd08c6ecf7a94e5ca98` (any commit after `3dcfe91` only updates this status block).
- CI dispatch blocked locally because GitHub CLI (`gh auth status`) is not signed in on this Windows host (`You are not logged into any GitHub hosts`).
- To dispatch CI once authenticated:
  `gh workflow run deploy-playtest.yml --repo uiu82465231-ui/bingoo --ref neon/starlit-4w05a-core-integrity`
