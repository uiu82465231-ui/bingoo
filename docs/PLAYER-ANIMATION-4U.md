# STARLiT — Player Animation (Phase 4U)

## In the game

The explorer uses the 4D painted frame set (`assets/sprites/animations_4d/explorer/`, 176×208 canvas,
`pixel_size` 0.0084, nearest filtering) driven by `PlayerVisual._sync_combat_pose` from gameplay state (never the
other way round: timing comes from physics delta and state, AGENTS rule).

| State | Frames | Source of truth |
|---|---|---|
| idle | 4 | not moving |
| walk | 6 | `_moving`, `_run_frame_t` |
| dash | 4 | `DashController` active |
| shoot | 4 | `_shoot_pose_left` after a real shot |
| mine | 6 | `set_override(&"mine")` while mining / harvesting |
| swim / dive | 6 | `traverse` swim / dive |
| climb | 6 | `traverse` climb |
| hit | 2 | `_hit_left` |
| down / revive | 2 / 3 | death / revive overrides |

**4U addition — held weapon:** `HeldWeapon` + `HeldWeaponGlow` sprites (40×16, `weapons_4u`) attached to the
combat pivot, positioned per pose (`WEAPON_HAND`), flipped with the aim, shown only in idle / walk / shoot / dash
(hidden while mining, swimming, climbing, hit, down). It follows `SandboxState4S.primary_weapon` every physics
frame, so swaps and loadouts show at once. Tests: `test_presentation_4u`, `test_phase4u_qa` QA-B.

Hit frame vs damage: unchanged (damage comes from `ShotResolver` at the shot; the pose is visual only). Mining:
the resource changes in `HarvestController` on its timer; the mine loop is visual.

## PENDING ART

Interact, craft, cut-tree, harvest, aim, melee, mount / dismount poses and an 8-direction sheet are specified in
`IMAGE-PROMPTS-4U.md` (Player Pack). Today melee (Plasma Blade) uses the shoot pose + slash burst; cutting and
harvesting use the mine pose.
