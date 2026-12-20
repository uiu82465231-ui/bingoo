# Handoff · Phase 4W-05C · Building, Industry & World Integrity

- Model: Claude Sonnet 5.5 (Medium)
- Engine: Godot 4.7.2-stable (headless, `--fixed-fps 60`)
- Base: `neon/starlit-4w05b-combat-balance` @ `f48ab3fc511bf862f6abd91590cea082dac1bed3` (verified against `origin`; CI-tested `acf4b87` is an ancestor)
- Branch: `claude/starlit-4w05c-building-world`
- Permanent suite: `tests/integration/test_building_world_4w05c.gd` (registered in `tests/run_tests.gd`)

Evidence labels: **runtime/production-input** = real `sim_press` / `sim_move` through `ForestLanding`; **fixture runtime** = state objects driven
directly; **static** = code reading only (never counted as proof).

## C0 · Findings (reproduced on unmodified `f48ab3f` where marked)

| ID | Report | Verdict | Evidence |
|---|---|---|---|
| A | Beacon cannot be dismantled | **Confirmed** | Runtime: real `U` at an activated beacon, no change (items 0→0, beacon kept). `BeaconController4U` Interactable kind is `exploration_beacon`, so neither `utility_ctl` (kind `utility`) nor `outpost_ctl` (`outpost_*`) handled `U`. |
| B | Refund duplication in transaction sequences | **Disproved** (utilities, outposts, industry) | 20-cycle ledger tests for the 3 base utilities and a smelter: bag+locker(+industry) totals exact every cycle; repeated/second dismantle refused; save→load→dismantle refunds once. |
| C | Machine contents / unfinished production lost or duplicated | **Disproved** | Smelter dismantled while a batch ran and output waited: ledger == before + cost exactly; removed machine produces nothing in the next 20 s; occupied storage and fuelled generator return contents once. (`OutpostState.dismantle` + `IndustryState.on_dismantle` already settle everything; no change needed.) |
| D | Underground placement unvalidated | **Partly confirmed** | Build Mode modules already have full cavern rules (81 supported / 28 restricted with reasons, see below). 4S utilities (beacon, supply station, repair terminal) ignored keep-out, shaft, arena and water rules. |
| E | Crystal pillars / machine colliders untested | **Disproved for placed buildings**; pillars see below | Runtime walk + real dash into beacon, supply station, repair terminal from 5 directions: closest approach 0.65–0.67 m, never inside, no fall. |
| F | Tree harvesting not verified with production input | **Verified** | Real `E` at the starter tree: one charge per completed harvest, repeated `E` ignored, walking away cancels with no output, out of range no harvest, reload keeps the spent charge, one node after reload. |
| G | Repair Terminal transactions | **Verified, no defect** | Real consumer `UtilityController4S._repair`: 1 Repair Kit (`repair_kit`) = +40 HP on the most damaged defense within 10 m, capped at max HP; no kit / full HP / out of range consume nothing; weapon energy recharge preserved; HP survives save/load. |
| H | Supply Station local storage | **Verified, no defect** | Store/take conserve exactly, remainder stays when the bag is nearly full, empty/unknown station moves nothing, occupied dismantle returns contents + cost. |
| I | Placement can create inaccessible anchors | **Confirmed (utilities)** | Fail-before: a 4S utility could be placed in the "Rover bay or exit lane" keep-out zone; test fails on the old controller. |

## C1 / C2 changes (production)

1. `BeaconController4U.dismantle_target` + `[U]` hook in `ForestLanding` (before outpost handling). One step on the 4S list (the single beacon
   registry): `dismantle_utility` (100% build-cost refund, bag first, unlimited locker overflow), then `BeaconState4U.prune()` (activation + custom
   name), `from_uid` cleared, travel panel closed, visual freed. Refused while `busy` (travel in progress). Never teleports the player. World-map
   markers and the destination list are derived from `beacons()` so they vanish with the record. Prompt now shows `[U] Dismantle`.
2. `OutpostState.utility_site_block(pos, layer)` reuses the Build Mode keep-out, protected-area, cavern floor, water, shaft and arena rules for 4S
   utilities; `UtilityController4S.place_spot` calls it, so a refused spot consumes nothing and creates no record. No new restriction (no build-zone
   requirement) was invented.

## Design decisions

- Refund policy unchanged: 100% of the build cost + stored contents (owner direction: rearranging is free).
- Overflow: the ship locker is unlimited, so a full bag never loses items; no new storage was added.
- Machines: existing behaviour kept (contents settle into the bag/locker, drones/labor released); no rewrite.
- Repair: existing conventions documented, not rebalanced.

## Underground classification (Build Mode modules, `underground_l1`, all research done)

- **Supported (81):** shelter, purifier, support pillar, mining elevator, emergency locker, power relay, feeding/rest/habitat/breeding/medical, all
  ground machines and processors, conveyors/inserters/logic parts, storage and silos, biofuel/crystal/advanced generators, power network parts,
  batteries, lifts and cross-layer logistics, all construction parts.
- **Intentionally restricted (28):** surface-only (field_storage, power_unit, water_condenser, grow_bed, material_processor, alloy_furnace,
  bio_reactor, solar_collector, cargo drone station/pad/depot/landing platform, research_station, all 10 defense modules); geothermal generator only
  in L-4. Each is rejected by `validate_placement` before any material is spent.
- **4S utilities:** supported on open cavern floor; rejected on shafts, outside the floor, on water, in the Aethron arena.
- **Unverified:** machine simulation / save round-trip for each supported module underground (only the placement rules and the generic dismantle ledger
  were exercised underground-agnostically).

## Verification (this phase)

See the final report for numbers. Focused suite: `STARLIT_TEST_SUITE=res://tests/integration/test_building_world_4w05c.gd godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd`.

## Closure checkpoints C4A-C4E (all in `tests/integration/test_building_world_4w05c.gd`)

Evidence labels: PI = production input (sim_press / sim_move / real dash through ForestLanding); FX = fixture (state objects or provisioned materials).

- **C4A collision (PI):** cavern crystal pillar (closest 1.25 m, walk-around path exists), cave prism veins (0.75 m), dungeon gate pillar 0.6 m (0.65 m),
  and four distinct building collider implementations: industrial smelter (1.14 m), defense wall (0.60 m), construction pillar (0.60 m), field
  storage (0.66 m). Walking and dashing from 4 sides: never inside, no fall, never trapped (walk-back test). **No defect.**
  "Natural crystal pillar" in this codebase = `CavernPillar` (cave wall body whose shape is offset from the body origin) and the prism vein solids.
- **C4B logistics cleanup (FX, standalone `GameState1B`):** empty destination removed, occupied source removed, machine with pending input + completed
  output removed, generator removed (machine stays "No Power", no invisible energy), save/reload after removals (identical evolution; removed ids not
  restored), rebuild + reconnect through surviving belts/inserter (fragments arrive). Drone: source removal while its drone flies is refused and
  changes nothing; destination removal mid-flight: ledger exact, drone ends `No Route` with empty cargo (safe settle, no deletion/duplication);
  reload identical; a rebuilt platform accepts the route again.
- **New confirmed defect (fixed):** dismantling an industrial machine mid-cycle silently lost the cycle's consumed inputs (inputs leave the hopper
  when a cycle starts; products only appear when it ends). `IndustryState.on_dismantle` now returns the running cycle's recipe inputs (never the
  unfinished product). Fail-before: the smelter ledger test fails without the change (2 ore + 1 basalt lost); passes after.
- **C4C cave-layer streaming (PI transitions + FX provisioning):** supply station (4S utility), emergency locker (outpost storage) and ore crusher
  (industrial) placed in L-1; real E stores items in the station; trips L-2 -> L-1 -> surface -> L-1 via `UndergroundController.travel_to_layer`;
  stable ids and positions, structures keep `layer_id`, interactions exist only on their own layer (no wrong-layer interaction, no duplicate nodes),
  HP unchanged, reload in the cave keeps everything and contents, real U dismantles the station returning contents + cost exactly.
- **C4D underground line (FX placement/fuel/ore, simulation PI):** storage -> inserter -> 3 belts -> crusher -> 2 belts -> storage with pole +
  biofuel generator is legal and powered in L-1; ore became fragments with the exact ore/fragment ledger (2 ore = 1 fragment), leaving/returning
  did not duplicate output, save/load preserved it, no crusher interaction exists from the surface.
- **Underground simulation policy (preserved, asserted):** `IndustryState.tick` runs whenever the explorer is on the home planet, regardless of the
  current layer; unloaded layers keep simulating (storage ore 7 -> 1 over 10 s on the surface). No offline production was added.
- **C4E CI:** the workflow step "Run Main Headless Suite" executes `tests/run_tests.gd`, which includes this suite; no duplicate step was added. Evidence
  in the CI log: `== test_building_world_4w05c` followed by its `ok` lines and the final `PASSED n FAILED 0`.

## Historical Phase 2B (separate task, not touched here)

Reported commits `f231966` (Phase 2B: Star Map, Spore moon zone, spore-haze rule, rebreather, SaveV3) and `929b454` (2A results) exist after `git fetch`
(2A base is an ancestor of `f231966`) but there is no remote branch `claude/starlit-phase-2b`; the bundle `STARLiT-Phase-2B.bundle` was not created.

## Local gate (before the CI dispatch)

- 05C suite alone, CI-style (no `--fixed-fps`) and with `--fixed-fps 60`: **203 passed, 0 failed**.
- Full main regression CI-style (`godot --headless --path . --script res://tests/run_tests.gd`): **PASSED 4538, FAILED 0**, exit 0, 0 SCRIPT ERROR
  (4435 + 103 new checks).

## CI failure follow-up: run 48782551270 (commercial-4u cancelled) and timeout integrity

- **Run 48782551270 on `49026ff`:** build-and-headless success (main regression incl. this suite), 9/10 Web QA groups success, deploy skipped,
  `web-qa (commercial-4u)` **cancelled** after its 90-minute job timeout. Green reference: 48754101265.
- **First failure:** step 13 ("walked into the Frontier and activated beacon B"); player stayed at 6.53, 0, 17.43 (start spot next to beacon A),
  so 14, 15 (beacon B never active) and 16 failed downstream. Hypotheses by class: movement not delivered / suppressed (input or pause ownership),
  obstructed, step cap, chunk, beacon, interaction. **Root cause not established**: the old log carries no state for the step.
- **Hang (supported by code, not by a captured trace):** after step 16 the script enters step 17, which walks `walkTo(..., 320 steps)` for 3 waypoints x 2
  attempts, plus 15 s / 30 s waits, with no wall-clock bound; with a player that does not move on a slow runner this adds up to the remaining ~hour.
  Nothing else (browser, server) is unbounded in the 4U script; cleanup was `await browser.close()` without a deadline.
- **Native comparison (not WebGL):** the same step-13 route (equivalent two-beacon state, camera-relative `sim_move`) produced byte-identical
  trajectories on the `f48ab3f` baseline and on 05C production code, so no 05C production change alters this walk. The native route itself does not
  reach beacon B in either build (probe steering is cruder than the Web walker), so this shows "no difference", not "passes". Actual WebGL
  reproduction was not possible here (no export templates / Web build).
- **Harness changes (`tests/web/web_playthrough_4u.mjs`, assertions unchanged, still 22 checks on a full pass):** per-walk wall-clock deadline
  (default steps x 1.3 s, 240 s for the cave approach), 50-minute script watchdog (aborts with a diagnostic and exit 2; `QA_4U_BUDGET_MS` overrides for
  testing), bounded `browser.close`, key release on every failure path; `WALKPATH-FAIL` now includes target, start/end position, displacement, steps,
  stalls, elapsed time; one bounded read-only `DIAG[...]` line at the first failure (position, location, traverse, layer, prompt, toast, fps, game time,
  input/pause ownership, menu/modal state, beacon panel + activations, cave flag, window focus). On a failed step 13 the dependent checks 14, 15 and 17-21
  print `NOT RUN ... prerequisite failed` and count as failures; the independent step 16 still runs; the run exits non-zero.
- **Controlled failure path (fake page, not the game):** a static page with a frozen `window.__starlit` drove the script: `WALKPATH-FAIL` +
  `DIAG` at the first failure, `NOT RUN` for 14/15/17-21, "2/22 passed", exit 1, total ~8 min, no hang.
- **Production change (read-only):** `ForestLanding.debug_state()` gained an `input_diag` object (movement_locked, ui_modal_open, explicit_pause,
  focus_lost, tree_paused, blockers, owners). Nothing reads it for gameplay. Full regression afterwards: **4538 passed, 0 failed**. Production code
  therefore differs from `49026ff` only by that diagnostic dictionary.

## Remaining genuine limitations

- Route cleanup (C4B) and machine behaviour underground (C4D) are fixture-driven state tests for the logistics part; only the layer transitions,
  interaction and dismantle use production input.
- Only one supported module per implementation family was exercised underground (generator, pole, inserter, belts, storage, crusher); the other
  ~70 supported modules share those code paths but were not each run.
- Machine models other than the crusher/smelter were not walked into individually.
- No human playtest, no GPU verification.

## Final diagnostic CI result: run 48812247171 (SHA `56e7eb26339279550b2db45d3a3be99a22c2daa5`) — BLOCKED

Single authorized dispatch on the tested SHA. Overall conclusion: **failure**. Deploy skipped (not `playtest`).

| Job | Result |
|---|---|
| build-and-headless | success |
| web-qa commercial-4u | **success, 22/22** (steps 13-15 passed; no hang) |
| web-qa underground-companions, boot-save-frontier, engineering-4p, core-gameplay-4r, world-4t, industry-living-planet, civilization-4o, cave-camera-resources | success |
| web-qa alpha-4v | **failure, 21/22** — only step 8 failed |

First-failure evidence (alpha-4v step 8, "RMB lock + [E] mines cyan ore into the bag"): player at (6.26, 0, 11.01), three RMB lock attempts all
returned `prompt:""`, `locked_target:"cyan_landing_b"`, `mined:false`, cyan 0 -> 0, bag_used 0, not in cave. Steps 9-22 (incl. the Frontier walk,
beacon B activation, travel, cave entry, save/reload) all passed.

Assessment (honest): this step is a known pre-existing sensitive area (RMB lock aiming at a pixel under SwiftShader) and passed in the two previous
runs (48754101265 baseline, 48782551270 on `49026ff`). 05C does not touch mining, aiming or the Cyan ore node; the only production difference from
`49026ff` is the read-only `input_diag` field. No native reproduction; cause is **not proven** to be flake or regression. Not classified as flaky,
not claimed fixed. No second dispatch was made. The commercial-4u failure from run 48782551270 did not recur (cause of that single failure also
not proven; the harness is now bounded and fail-fast).

Status: **BLOCKED** (CI gate not fully green: alpha-4v step 8). Local gate green: 4538/0 main suite, 05C suite 203/0.

## Alpha-4V step 8 root cause (Final Reliability Closure)

**Proven rejecting rule: `Interactable.can_use_from` range (`range_m = 1.8`, ground-plane distance from the node origin).**

- `cyan_landing_b` is at (6.4, 0, 9.2), `needs_facing = true`, `range_m = 1.8`, `max_height_diff = 1.0`.
- CI-reported player position (6.26, 0, 11.01) is **1.8154 m** from the node: 1.5 cm outside E range. `_update_interaction` therefore sets
  no `interact_target`, `_prompt_text()` returns `""`, E does nothing.
- RMB lock was valid and intentional: `ClickOrders.lock_target` is only a lock; `_update_interaction` honours a locked Interactable only if
  `can_use_from` passes. A lock grants **no** remote harvest (preserved; regression-tested).
- Why the test stood there: `walkTo(page, 6.4, 10.5, 0.6)` returns as soon as the player is within 0.6 m of (6.4, 10.5), i.e. up to ~1.9 m from the
  ore; walking overshoot/stop jitter on slow SwiftShader frames put it at 11.01. The step's `locked` flag is the *prompt* (`/Mine|Cyan/`),
  not `locked_target`, so a lock with no prompt reads as failure. Mining never started; E was pressed once, found no target, and was ignored
  (not cancelled, not consumed by the mining consumer).
- Classification: **CASE A** (test positioning tolerance), not a production eligibility/input defect. No production gameplay change.

Native reproduction: the same position at 1.815 m gives locked + empty prompt + `first_failed_rule = range`; 1.75 m facing gives the prompt;
facing away gives `facing`; a layer-1 wall gives `line_of_sight`; ready E = exactly one ore (repeated E ignored); moving before the strike
cancels; charge count stable across save. These are `_mining_reach` checks in `test_building_world_4w05c.gd` (11 new, suite 214/0).
Not tested natively: slow-frame browser input timing and WebGL (native emulation is not equivalent).

Changes:
- QA: `web_playthrough_4v.mjs` step 8 approaches to ~1.0 m from the node (tolerance 0.3, bounded re-approach until within 1.5 m) before
  RMB; the `locked && mined` assertion, real RMB and real E are unchanged; no teleport, no inventory injection.
- Diagnostics (read-only): `debug_state().interact_diag` = selected target, locked target, target pos, flat distance, range, dy, facing dot,
  enabled, **first failed rule** (disabled/height/range/facing/line_of_sight/ok), gameplay-blocked, traverse. Included in step-8 failure output.
- Production gameplay: unchanged.

Local gate: 05C suite 214/0; full main regression **4549 passed, 0 failed**, 0 SCRIPT ERROR. Targeted Web execution of alpha-4v alone is not
possible (workflow has no group selector; Web export templates not available locally).

### Final integration CI: run 48910811815 on `5772a52e2e6ea663079351c97b5f8161abf4b47b` — SUCCESS

build-and-headless success; all 10 Web QA groups success (incl. alpha-4v and commercial-4u); deploy skipped (not `playtest`).
Caveat (honest): alpha-4v step 8 is a 1-in-N historical failure; one green run does not by itself prove the fix. The proof is the measured
root cause (1.815 m vs 1.8 m E range), the native boundary regression, and the tightened approach; a future recurrence will now print
`interact_diag.first_failed_rule`. This docs commit changes only this file after the tested SHA.
