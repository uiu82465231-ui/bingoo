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

## S2 / S3 · not started
