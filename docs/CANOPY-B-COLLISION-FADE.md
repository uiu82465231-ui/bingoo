# Canopy B collision + fade fix

Branch `fix/starlit-canopy-b-collision-fade`, cut from `art/starlit-original-reproduction` @ `7bbc76b179bb4a2390fee2e4a4539fecc8838a49`.
Logic / physics only: no sprite, shader, texture or `scripts/art/study.gd` change.

## P1-1 solid props without a Layer-1 body
`SolidFootprint.SOLID` (r = footprint radius, h = body height, never the canopy):

| prop | r | h |
|---|---|---|
| `camp_dome_tent` | 0.80 | 1.4 |
| `camp_campfire` | 0.32 | 1.0 |
| `giant_root` | 0.32 | 1.0 |
| `rock_basalt_tall` | 0.42 | 1.2 |
| `rock_basalt_low` | 0.30 | 1.0 |

`ForestProp._apply_footprint` adds a `SolidFootprint` StaticBody3D (layer 1, mask 0) at `_ready`, like the existing `SolidTrunk` of trees.
It skips a prop that has `walk_through`, sits under a collider, or has a builder-made Layer-1 sibling covering it (ore points, stations).
A footprint closer than `r + 0.55 m` to a visible Interactable is dropped (`footprint_pruned` meta) so no `[E]` approach is crowded.

Clearance guard (`walk_through = true`, set in `tools/build_forest_landing.gd`): 11 `CornerRock*`, `RockMarker`, the 4 `ForestEdge` rim rocks,
`ShoreRock2/3` and `ShoreBoulder3` on the south shore (ForkBand rover lane z 3.5..6.0, 1.6 m wide).
`ship_workbench` stays walk-through: it sits on the straight line from the saved on-ship checkpoint (-2.0, 15.6) to the ramp, and a body there fails
`test_phase2b_scene` ("walking out at home") and the ship -> ramp corridor guard. `spore_crystal` already has its own Layer-1 `Body` per ore point.

## P1-2 fade
`ForestProp._auto_occlude` switches on the existing `occlude_fade` for `SolidFootprint.OCCLUDERS` that are >= 1.2 m on screen: crescent trees, tent, giant roots,
drop crates, nest vines, spore veil / vent, battery station, cargo locker, clone bay (giant trees and spires already had it). The zone is sized to the sprite
(`occlude_half_width`, `occlude_depth`) instead of the giant-tree default. A cut-out sprite is blended while faded (`_sync_cut_mode`) so it fades instead of vanishing.
The fade only changes `sprite.modulate` / `alpha_cut`; bodies and rays are untouched.

Suite: `tests/integration/test_canopy_collision_fade.gd`.
