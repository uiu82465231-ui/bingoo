# STARLiT Companion System (Phase 4L + 4L-II)

This page is the map of the whole creature/companion feature. Detail pages:
[CREATURE-EVOLUTION](CREATURE-EVOLUTION.md) · [CREATURE-BREEDING](CREATURE-BREEDING.md) ·
[CREATURE-HABITAT](CREATURE-HABITAT.md) · [CREATURE-LABOR](CREATURE-LABOR.md) ·
[MOUNT-SYSTEM](MOUNT-SYSTEM.md) · tests [TESTING-4L-II](TESTING-4L-II.md) · handoff [HANDOFF-4L-II](HANDOFF-4L-II.md).

## Layers

| Layer | File | Notes |
|---|---|---|
| Data | `data/definitions/creatures_4l.json` | Generated: `python3 tools/data/make_creatures_4l.py .` (never edit the JSON by hand). Species, branch trees, traits, jobs, habitat module tuning, mount gear, tuning. |
| Items | `data/definitions/content_1b.json` | 4L-II items/recipes added by `python3 tools/data/add_items_4l2.py` (idempotent). |
| Registry | `scripts/game/creature_registry.gd` | Species lookup + `validate(db)`. |
| Rules (roster) | `scripts/game/companion_state.gd` → `state.comp` | Discovery, capture, taming, levels, bond, branching evolution, eggs, incubator, breeding, gear, needs, downed/death. SaveV3 `companions_4l`. |
| Rules (base life) | `scripts/game/companion_advanced.gd` → `state.compx` | Habitats, feeding stock, jobs (labor), saddles/mount checks, medkit, medical station. SaveV3 `companions_4l2` (optional). |
| Outpost modules | `scripts/game/outpost_state.gd` `HABITAT_ORDER`, `data/definitions/outpost_4h.json` | Six habitat modules use the normal Build Mode placement, costs and dismantle. |
| Scene | `scripts/world/companion_controller.gd` | Actor (follow/combat/skills by form), riding, Guard/Return, workers shown at habitats, `ui_action()`. Outpost habitat interactions are in `scripts/world/outpost_controller.gd`. |
| UI | `scripts/ui/companion_panel.gd` + `scripts/ui/companion_panel_tabs.gd` | `[H] Companions`: Overview, Evolution Tree, Breeding, Habitat, Work, Equipment, History, Codex. |
| Art | `assets/sprites/companions_4l2/<form_id>.png`, `assets/sprites/outpost/habitat_*.png` | `python3 tools/art/paint_4l2_companions.py`. |

## Statuses and modes

Creature status (one of): ACTIVE COMPANION, BASE WORKER, RESTING, IN STORAGE, BREEDING, DOWNED, DECEASED.
Only one follower at a time across Lumen, Emberling and 4L creatures.

Companion AI modes (Overview → Mode button cycles): **ASSIST** (attacks your RMB-locked target),
**DEFENSIVE** (fights 6 s after you are hurt), **GUARD** (stays with you, attacks any hostile within 7 m of you),
**PASSIVE**, **STAY**, **RETURN** (walks home for a few seconds, then rests at the ship or its habitat).
WORK and REST are statuses set from the Work tab / Rest button, not follower modes.

## Controls (unchanged scheme, no new keys)

WASD move · RMB lock/scan (1.4 s) · LMB shoot · **E** interact / feed / revive / **ride + get off** ·
**Y** capture · **H** Companion UI · B Build Mode (Tab cycles modules; habitats come after the outpost modules) ·
F, Space, V, I, O, J, M, K, L as before. Every letter key was already bound, so riding shares E: it only
mounts when nothing else is the E target and a saddled mount is within 2.5 m.

## Save data

SaveV3 keeps both blocks: `companions_4l` (roster; new optional instance fields `evolution_branch`,
`generation`, `saddle`, `job`, `variant`, `history`) and `companions_4l2` (`habitats`, `jobs`,
`research_points`). Both restore strictly (whole block or nothing). Old saves without the new fields/block
load with defaults. Fixtures: `tests/fixtures/saves/save_v3_from_4l.json` (written by the 4L build 3a6356d)
and `save_v3_4l2_web.json` (this build; `tools/qa/make_save_fixture_4l.gd`).
