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

## Not done / limitations

- No new 4W-05C scene QA workflow step in CI (suite runs in the main regression).
- Crystal pillars (natural world props) were not walked into individually; placed buildings, trees (solid trunk) were.
- Conveyor/inserter/drone route cleanup relies on the existing `on_dismantle` release; missing-source / missing-destination route behaviour was not
  re-tested beyond the existing 4M/4P suites.
- Layer streaming (unload/reload of a cave layer with buildings) beyond save/load was not re-tested.
- No human playtest, no GPU verification.

## Local regression result

Full main regression (`tests/run_tests.gd`, headless, `--fixed-fps 60`): **PASSED 4435, FAILED 0**, exit 0, no SCRIPT ERROR lines
(baseline 4335 + 100 new). CI not yet dispatched for this SHA: status READY LOCAL ONLY until the single CI run is done.
