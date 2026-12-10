# Handoff · Phase 4W-03B · Early game progression and crafting experience

- Model: Claude Sonnet 5.5
- Base: `claude/starlit-4w02e-companion-integrity` @ `07f2ecf6d19e53168ad7f3b0fe43815e9e67b743`
- Branch: `claude/starlit-4w03b-early-game-progression`
- Audit read from `gemini/carbon-starlit-4w03a-progression-audit` @ `905d80f` (not merged)

## B0 findings on the current base

| | Finding | Result | Where | Expected / actual | Reproduction | Scope |
|---|---|---|---|---|---|---|
| A | Missing costs and sources | Confirmed | `main_menu_overlay.gd` Sandbox Armory / Guardian Arsenal rows; `phase4j_ui.gd` `_render_crafting` | cost before clicking, where to find / menus showed no cost, failures said only "Insufficient ... materials", no source anywhere | open Esc > Sandbox Armory > Weapons | text only |
| B | Cyan 6 vs 7 | Confirmed, not a softlock (poor communication) | `tuning_1b.json` `ore_nodes` | landing holds 6; lamp cell + bag expansion need 7; quarry (6, 4) and Frontier regrowing nodes exist | fresh save, count nodes | hints, no resource change |
| C | Flashlight warnings | Confirmed | `forest_landing.gd` tick (`flashlight_empty`) and `_tick_thorns` | empty message stays / thorn message replaced it on the same frame; no low warning | empty lamp inside thorns | B3 |
| D | [C] station choice | Confirmed | `forest_landing.gd` `craft_at_station` | runs the prompted station / incubator and pet pad were tried before a prompted locker | base: of 628 spots whose prompt named the locker, 76 ran the pet pad (e.g. 3.0, 15.6: "Need 2 Spore crystal") | B1, fixed |
| E | Utility buildings with no world object | Confirmed for 4 of 5 | `sandbox_state_4s.gd` `place_utility`; only `beacon_controller_4u.gd` builds visuals | placed building appears / materials taken, nothing appears, no dismantle control | Esc > Sandbox Armory > Base > Build Here | B2 |
| F | Hidden healing recipes | Confirmed | broth only in Esc > Sandbox Armory > Batch Craft | in the Workbench / absent from [O] | open [O] > Survival | B1, fixed |
| G | Missing hints | Confirmed | `experience_state.gd` tips | no tip for healing, lamp power or dash | read tip list | B3 |
| H | Text overflow | Confirmed (known from 4W-02E) | Arsenal / Armory rows do not wrap | buttons stay on the panel | long description | B1 rows wrap; sizes checked in B3 |
| I | Recipe categories | Already fixed | `resources_4j.json` | `craft_uw_mining_tool` tools, `craft_oxygen_tank` equipment | `test_recipe_categories_4w03b` | none; unused key `craft_refined_alloy_bench` has no recipe, left alone |

Not taken from the audit: new alloy recipe, cost changes, start-charge change, extra ore or nodes, medpatch healing,
`mod_efficiency` lamp drain (balance / out of scope, see Open).

## B1 (done)

- `scripts/game/craft_info.gd`: read-only recipe text (counts, shortfalls, source hints). An unrecorded material shows
  only its habitat, as the Codex does.
- [O]: description, station, status, missing + source; food / healing supplies under Survival.
- Esc menus: cost line on weapon, base, batch, module and forge rows; rows wrap.
- [C]: the prompted station wins, otherwise the nearest reachable one; refusals name the station and shortfall.
- Tests: `tests/unit/test_progression_4w03b.gd`, `tests/qa/test_progression_4w03b_qa.gd`.

## B2 (done)

- Cyan: no softlock. Landing 6; quarry nodes 6 + 4 and regrowing Frontier cyan on seeds 40291, 4201, 7, 777, 123456
  (data level, not walked). Remedy is the hints; no ore added.
- The four stations are intended placeable buildings ("Build Here", position, layer, storage, dismantle).
  `scripts/world/utility_controller_4s.gd` gives them a placeholder body, collision and [E]; [U] refunds 100 %.
  Build Here now checks the spot first (floor, room, 1.5 m from any usable point). Beacons unchanged.
- Utilities saved by older builds appear where they were built; one on top of a usable point or the explorer is
  not solid.
- Wording changed to what really happens: no rest healing, no holograms, no stored weapons, `power_w` unused.
- Beacons still have no dismantle control.

## B3 (done)

- Lamp: one warning at 4 s with no spare cell; HUD shows LOW / EMPTY; a thorn hit with an empty lamp says so;
  hazard warnings (`Hud1B.show_warning`) are not replaced by ordinary toasts. Start charge, drain and damage unchanged.
- Tips (existing tip pill, once each, none during a fight): healing, lamp power, companions optional, Guardian goal;
  crafting line added to the first-ore tip; dash in the first opening step.
- Medpatch text no longer claims an effect. **Medpatch still has no consumer.**
- UI: no button or panel leaves the window at 800x600, 960x540, 1280x720, 1920x1080 (headless layout rectangles,
  long name and description). Not looked at on a real GPU.
- Playstyles: dependency analysis only (`test_progression_4w03b`), not played through with real input.

## Open

- `Interactable.can_use_from` has no line-of-sight test (affects [E] and [C] alike).
- Medpatch: **nothing consumes it** although it is sold; Phase 4W-04.
- `mod_efficiency` does not reduce flashlight drain; Phase 4W-04.

## Results (local, Godot 4.7.2 headless, Windows)

| Run | Result |
|---|---|
| main runner on base `07f2ecf` | 4138 / 0, no SCRIPT ERROR |
| main runner on `1dad4d3` | 4175 / 0, no SCRIPT ERROR (includes the legacy save fixtures) |
| 4W-03B suite / scene QA | 37 / 0 · 51 / 0 |
| 4W-02E / 02D / 02C / 02B / 02A scene QA | 11 / 55 / 30 / 23 / 25, 0 failed (run at `884c2a9`) |
| 4H / 4J / 4M / 4P / 4Q / 4R / 4S / 4U / 4V | 29 / 25 / 314 / 23 / 12 / 22 / 13 / 27 / 30, 0 failed |
| fresh progression / 4V-II audit / 4V-III audit / overhaul | 13 / 26 / 40 / 31, 0 failed |

4Q, 4V, fresh progression and the 4W-03B QA were rerun after the last tip change. The first full run found one
regression (a guidance tip's cooldown swallowing an event tip) and the first QA batch another (station name placed
before the refusal reason); both fixed in code, no assertion removed or loosened for them.

## CI

Run 48516184585 (workflow_dispatch) tested `1dad4d3`: `build-and-headless` and all 10 Web QA groups success,
`deploy` skipped. The scene QA `test_progression_4w03b_qa.gd` is local only (not a workflow step).

## Status

**READY** on automated evidence. No human playtest, no real GPU or visual check. `main` and `playtest` not touched;
no merge or deploy. Anything after `1dad4d3` on this branch is documentation only.

## Next (4W-04, not started)

Medpatch consumption; `mod_efficiency` lamp drain; cave-transition and downed healing; 4W-00B items (`4W0-05` broth
used while downed, `4W0-08` live Max HP, not rechecked here); Guardian altar double-E rematch; line of sight for [E] / [C];
beacon dismantle control; hunger / thirst activation (owner decision).
