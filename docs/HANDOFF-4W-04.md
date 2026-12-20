# Handoff · Phase 4W-04 · Survival, recovery and player state integrity

- Model: Claude Sonnet 5.5
- Base: `claude/starlit-4w03b-early-game-progression` @ `a87fccd` (production code identical to `1dad4d3`; the diff is `docs/HANDOFF-4W-03B.md` only)
- Branch: `claude/starlit-4w04-survival-recovery`
- Tool note: Godot 4.7.2-stable (linux) installed from the official release, headless only. No GPU, no human playtest.

## S0 · defect reproduction on the unmodified base (`a87fccd`)

Reproduced with the real scene (`forest_landing.tscn`) and production consumers; "before" numbers are runtime output.

| | Issue | Result | Trigger / source | Before | Expected |
|---|---|---|---|---|---|
| A | HP restored on cave / layer / dungeon / Beacon transitions | **Confirmed** | `PlayerController.reset_to` sets `hp = max_hp`; called by `cave_controller` enter/exit, `underground_controller.travel_to_layer`, `dungeon_controller` enter/leave, `beacon_controller_4u.travel` | 2 HP -> 5/5 (state 2, player 5: player and state disagree until the next sync); 1 HP likewise | transitions never heal |
| B | Medpatch has no consumer | **Confirmed** | `use_quickbar_slot` only knew weapons and crafted supplies | "Item 'medpatch' cannot be used directly from quickbar"; no Use button anywhere | usable |
| C | Restoration item spent while downed / with nothing to restore | **Confirmed** | `SandboxState4S.consume_supply` took the item first, then `player.heal` ignored a downed explorer | broth consumed (10 -> 9) while `is_down`, HP stays 0; a full-HP/full-needs broth was eaten for nothing | refused, item kept |
| D | Hunger / thirst tied to the first gather | **Confirmed** | `ForestRoute.started` is set only by `gather()` (and the wetland pod harvest) | 60 s on a fresh save: hunger 80.00 / thirst 70.00 (no drain) | drains from the start of active play |
| E | Frame-rate dependence of survival maths | **Not reproduced** | `GameState1B.tick(delta)` -> `route.tick(delta * mult)`, lamp drain `delta * rate` | 20 s at 30 / 60 / 120 Hz: hunger 76.0000, thirst 63.0000, lamp 20.0000, identical | (already fine) |
| F | No safe recovery on the ship | **Confirmed (absence)** | no rest / medbay interaction exists; death respawn at the Clone Bay is the only full heal | - | explicit rest on the ship |
| G | `mod_efficiency` does nothing for the lamp | **Confirmed** | `GameState1B.tick` used only `enhanced_explorer_lamp`; `energy_save` was read only by `oxygen_drain_mult` | 10 s drain 10.000 with and without the module | -25 % lamp drain (advertised `energy_save 0.25`) |
| H | Menu / simulation rules inconsistent | **Confirmed** | Esc menu locks movement and freezes Guardian fights (`combat_paused`) but `state.tick` keeps running | menu open ~60 frames: hunger 80 -> 79.777, lamp 40 -> 38.883 | one documented rule (S2) |
| I | Free recovery / duplicated effect by save-reload | **Not reproduced** | `_apply_world` writes the saved HP back after `reset_to` | save at 2 HP, reload: 2 HP | (already fine) |
| extra | Save while down | **Confirmed** | `save_game` wrote HP 0; `load_dict` rejects `hp < 1` | an unloadable file was written | refused |

## S1 · done

- `PlayerController`: `reset_to` is now documented as the full restore (new game, Clone Bay respawn, save restore, R / fixtures).
  New `teleport_to(pos)` = same motion / order / timer reset but **HP, Max HP and the downed flag are untouched**. All
  ordinary transitions (caves, layers, dungeon enter / leave, Beacon travel) use it.
- Authoritative HP is unchanged: player node `hp`, copied to `state.hp` each frame; `GameState1B.effective_max_hp` still the
  only Max HP rule (raising never fills, lowering clamps). No second HP system.
- `SandboxState4S.use_item` (alias `consume_supply`): one atomic transaction. Order: owned? -> explorer down? -> which effects
  can change something now (HP below Max, Food / Water below 100, Oxygen below Max, companion needs HP / Bond)? -> only then
  take exactly one item and apply the applicable effects once. Nothing applicable = refused, item kept. Effects without a
  runtime consumer (Mineral Drink `stamina_boost_s`) are not counted. HP is projected into `state.hp` at once (a second input in
  the same frame sees it) and queued in `pending_heal` for the player node, which already survives an immediate save.
- Restorative Broth: values unchanged (+3 HP, +25 Food, +15 Water). At full HP but hungry it is still useful (Food / Water applied);
  with everything full it is refused.
- **Medpatch**: provisional **+2 HP**, data in `sandbox_4s.json` `consumables` (no code constant). Reasoning: Broth heals 3 and
  also feeds / hydrates but must be crafted from two materials; Medpatch is bought (14) / found, instant, no needs, one point
  less. Base Max HP 5, so 2 is 40 %. No new economy, price and stack unchanged. Use paths: Quickbar slot button, and
  [I] Inventory > item detail > Use / To Quickbar. No underwater / combat restriction (none exists for Broth either).
- `_on_player_downed` sets `state.hp = 0`, drops the queue; `save_game` refuses while down.
- Item text now states the implemented behaviour (`civilization_4o.json` + its generator `tools/data/make_civilization_4o.py`).
- Tests: `tests/unit/test_survival_recovery_4w04.gd` (25), `tests/qa/test_survival_recovery_4w04_qa.gd` (S1 part: 47). Before the
  fix the same QA file failed 33 of 47 on `a87fccd`.
- Assertions changed in `test_audit_4v3_qa.gd` (both encoded the old waste): "ten broths in ten frames" no longer demands ten items
  consumed (only the cap and an empty queue); "4W0-05 (known) broth spent while downed" now asserts it is **not** spent.

## S2 · done

**Hunger / thirst activation.** `GameState1B.begin_survival()` (idempotent) is called by the scene on every simulated frame, so
`ForestRoute.started` becomes true on the first frame of active play of a new game, a loaded legacy save (`started=false`) or any
route, with no gather, marker, craft or playstyle. It is not called while loading, dying or on a pause screen, and nothing uses
wall-clock time (physics delta only). Capacity (100), starting values (80 / 70), rates (0.2 / 0.35 per s), difficulty modifiers
(Explorer x0.5, Standard x1, Hardcore x1.5 via `Phase2AState.survival_drain_mult`) and the consequence of an empty meter
(walk speed x0.8, nothing else) are unchanged. No starvation, no new penalty. The existing starting values are the only grace
period; there is no hidden extra one. Measured (state level, `GameState1B.tick`): food / water after 10 / 60 / 300 s match
rate x multiplier x time at 30, 60 and 120 Hz (largest deviation < 0.05 over 27 runs), and the three frame rates agree within 0.001.
Balance is not judged from these tests (see Provisional).

**Flashlight / `mod_efficiency`.** `GameState1B.lamp_drain_per_s()` = tuning rate x Enhanced Explorer Lamp (x0.5) x
`GuardianProgression4R.lamp_drain_mult()` = `1 - energy_save` (module value 0.25, floor 0.25). Result: 10 s of light cost 10.000 charge
without and 7.500 with the module at 30 / 60 / 120 Hz; with lamp gear 0.375. The module cannot be equipped twice, equip / unequip /
save / load / cave round trips never change the charge, capacity (40) and cell value (25) are unchanged. HUD "LOW / EMPTY" and the
4W-03B low-lamp warning now use real seconds left (`lamp_seconds_left`), so they match what the player actually has. Oxygen
drain keeps its existing -25 % from the same key (applied once). Thorn damage untouched.

**Ship recovery ("Rest at the Clone Bay", provisional).** No recovery facility was documented. New `ShipRest` (rules) and an
[E] point on the existing Clone Bay prop; no new room / art / currency; data in `tuning_1b.json` `rest`
(`seconds_per_hp` 6, `move_cancel_m` 0.75). +1 HP per 6 s of physics time through `PlayerController.heal` (never revives a downed
explorer), stops at effective Max HP. Costs nothing but time: hunger, thirst and the lamp keep draining. Refused when: down /
dying, full HP, in a vehicle, not on the ship (also caves, dungeons, other planet), hurt in the last 6 s, a hostile is hunting
(`BeaconController4U.combat_reason`), a raid is active, a Guardian fight is under way. Ends when the explorer moves 0.75 m,
takes damage or a condition appears; a pause screen freezes it. Runtime only (not saved): reload or re-boarding can neither
repeat nor duplicate a recovery. Boarding or leaving the ship never heals.

**Menu / simulation policy.** Decision: only the *explicit pause screens* suspend the rules layer: Esc menu (it also hosts
the Sandbox Armory, Guardian Arsenal, save / load), Star Map, and a window without focus (`ForestLanding.explicit_pause`).
While paused the scene skips `state.tick` and every controller tick (survival meters, lamp, Industry, companions, timers,
raids, weapon energy); input, the menu and the HUD keep running. [I] / [O] / [H] / dialogue / civ / Beacon panels are **not**
global pauses (spec: not every panel). Also fixed: a load or new game while the Esc menu was open freed the explorer under the
open menu (`_apply_world` now keeps movement locked while the menu is open).

| UI state | Move | Attack | Enemy / wildlife nodes | Guardian | Food / water | Lamp | Companion + Industry | Timers / cooldowns |
|---|---|---|---|---|---|---|---|---|
| Esc menu (options, Armory, Arsenal, save / load) | blocked | blocked | **keep moving (static)** | frozen | **frozen (runtime)** | **frozen (runtime)** | frozen (same tick, static) | state timers frozen; player-node dash / fire cooldowns run (nothing can use them) |
| Star Map | blocked | blocked | keep moving | frozen | frozen (runtime) | frozen | frozen | as Esc |
| Window focus lost | n/a | n/a | keep moving | frozen | frozen (runtime) | frozen | frozen | as Esc |
| Inventory [I] / Workbench [O] / Companions [H] / Industry / storage tabs | blocked | blocked | dungeon + base raiders paused, wildlife keeps moving (static) | frozen | **runs (runtime)** | runs | run | run |
| Dialogue, civ shops, Beacon panel | blocked | blocked | as [I] | frozen | runs | runs | run | run |
| Game over (death sequence 1.2 s + revive) | locked | locked | n/a | n/a | frozen (`_tick_death` returns early) | frozen | frozen | frozen |

Menu tests: open / close, 25 rapid toggles, held movement after closing, save while open, focus lost, Star Map, load while open
(runtime, `tests/qa/test_survival_recovery_4w04_qa.gd`). Not tested: a scene transition started from inside a panel other than
load; keyboard-only navigation (4W-05).

**4W-05 dependency (do not do here).** Enemy and wildlife *nodes* are not paused by any screen (only dungeon / defense raiders
check `ui_modal_open`). A true pause needs `process_mode` ownership across the culling controllers
(`harvest`, `dungeon`, `defense`, `settlement`, `construction`, `outpost`, `phase2b`, `cave` all toggle `process_mode` today), i.e. a
global architecture change. Until then an enemy can reach the explorer while the Esc menu is open.

**Food / water routes (inspected, not changed).** Consumers: Trail Ration `[R]` (`ForestRoute.eat`: +35 food, +45 water,
refused when both full, item kept), Restorative Broth / Mineral Drink / Abyssal pack via Quickbar or [I] Use
(`SandboxState4S.use_item`, now atomic), wetland pollen and forest fruit / clean water via the route. Sources: ration recipe at the
camp / station, broth (Lumina Sap + Bio-Filament) in [O] Survival and the Armory, expedition caches (`trail_ration`,
`water_clean`). Verified by data / graph (CI `audit_resources_4v2.py`), and at runtime for the consumers above; real acquisition
by walking was not played. Mineral Drink text no longer promises sprint stamina (no consumer exists; the data key remains
and is ignored). Farming and factories are not required.

## Tests (S2)
- `tests/unit/test_survival_recovery_4w04.gd`: 102 checks (Medpatch rules, atomic transactions, player-node contract, survival matrix 3 difficulties x 30/60/120 Hz x 10/60/300 s, lamp efficiency, 18-case save matrix incl. malformed and legacy v1/v2/v3).
- `tests/qa/test_survival_recovery_4w04_qa.gd`: 103 scene checks for S1 and S2 (activation, load, rest, module, pause), with a completion guard (`MIN_CHECKS := 100`).
- Registered in `tests/run_tests.gd`; the QA and the 4W-03B scene QA are now steps in `.github/workflows/deploy-playtest.yml`.

## S3 · integration, regression, save integrity

**Tested commit for the results below: `637368f`** (feature branch `claude/starlit-4w04-survival-recovery`, base `a87fccd`).
The handoff-doc commit that follows touches only this file.

| Check | Result | Evidence type |
|---|---|---|
| Full main regression (`--fixed-fps 60`) | **PASSED 4277 / FAILED 0**, no SCRIPT ERROR, exit 0 (baseline on `a87fccd`: 4175 / 0) | runtime, headless |
| New unit suite | 102 / 0 | runtime, headless (some fixtures, labelled) |
| New scene QA `test_survival_recovery_4w04_qa` | 103 / 0, exit 0 | runtime, headless scene |
| All other standalone `tests/qa/test_*.gd` (39 scripts, run one by one) | every script exit 0, no SCRIPT ERROR, no FAIL line | runtime, headless |
| Fail-before evidence | The S1 scene QA run against unmodified `a87fccd` (with `teleport_to` mapped to `reset_to`) failed 33 of 47 | runtime |

Standalone QA notes: `test_wetland_ecology` prints `PASS`/`FAIL` lines and `quit(failed)` and has no RESULT line (pre-existing style);
I verified every line is PASS and exit 0. Standalone QA exit codes are not all trustworthy for false-passes (4W-05 item below).

**Assertions deliberately changed in existing tests** (they encoded the old defects):
- `tests/qa/test_audit_4v3_qa.gd` "ten broths in ten frames": now asserts the cap, an empty queue and `used_10 >= 2 and <= 10`.
- `tests/qa/test_audit_4v3_qa.gd` "4W0-05 (known): broth is spent while downed": now asserts it is NOT spent.
- `tests/unit/test_forest_route.gd` assertion was left alone; instead `forest_route_controller.gd` route HUD `show` now follows
  `gathered / progress / in_glade`, not `route().started`, because survival now starts on frame one.

**Regressions found by the sweep and fixed in this phase:** (1) the Guardian rematch confirmation no longer cancelled when the menu opened
(explicit pause skipped `guardian_ctl.tick`; fixed with `pause_tick()`), (2) loading / new game while the Esc menu was open freed the player
(`_apply_world` now keeps `movement_locked` if the menu is open), (3) route HUD visibility (above).

**Save integrity (SaveV3 matrix, unit suite):** fresh, partial HP, low meters, empty lamp, module equipped, Max HP raised / lowered,
HP 0 rejected, 5 malformed files rejected without touching running state, legacy fixtures v1/v2/v3 load. Saving while down is refused
(baseline wrote an unloadable HP 0 file). Saves in a cave, underwater (Wetlands pool) and on the ship after resting reload with the same HP.
No save format change, no version bump.

**CI.** `.github/workflows/deploy-playtest.yml` gained two headless steps (4W-03B scene QA, 4W-04 scene QA). The run id and the tested
SHA are in the final status line at the end of this file.

## Provisional balance (needs a human playtest, not done)
Medpatch +2 HP; rest +1 HP / 6 s at the Clone Bay with no cost; survival active from frame one with the existing 80 / 70 start values;
empty meter = walk x0.8 only (no damage); Efficiency Module = lamp drain x0.75 (data-driven via `energy_save`).

## Unverified
Real GPU rendering, Web export behaviour, human feel of rest pacing / menu freeze, real acquisition of food and water by walking,
`tools/qa/memory_loop_4o.gd` and the python audits (the audits run in CI only), commercial readiness.

## 4W-05 deferred (recorded, not touched)
Weapon balance / missing weapon effects; Guardian arena overlap with the Phase 2A boss; E / C through walls (no line of sight in
`Interactable.can_use_from`); beacon dismantling; building dismantle economy; underground building validation; camera obstruction;
collision consistency; full keyboard menu navigation; companion morale relevance; global standalone QA integrity (false-pass gaps);
true pause architecture (enemy / wildlife node pausing).

## Resume
Branch `claude/starlit-4w04-survival-recovery`, worktree `/home/user/wt-4w04`. Tests:
`godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` (about 4 min). Nothing uncommitted after the handoff commit.

## Status
**READY** (for owner review; no human playtest, no real-GPU check).
CI: workflow_dispatch run `48538561567` on tested SHA `afc990d799a89925797fc7d09c1ab16a69d7c66d` (code identical to `637368f`):
build-and-headless SUCCESS (including the 4W-03B and 4W-04 scene QA steps), all 10 Web QA groups SUCCESS, deploy SKIPPED.
Any commit after `afc990d` only edits this status line.
