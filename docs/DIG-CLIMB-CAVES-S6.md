# Sprint 6 — digging to the underground, freeform climbing, 3D cave mouths, landing 3D trees

## Controls
| Action | Keys |
| --- | --- |
| Dig the ground in front of you | **G** (until the survey drone is set up; afterwards G is the drone again) or **Shift + G** (always) |
| Climb down an open mine shaft / into a Frontier cave hill | **E** at the shaft / cave mouth |
| Climb back up from L-1 | **E** at the return ladder beside the L-1 entry (or the ordinary L-1 ascend shaft) |
| Grab a cliff | hold **Shift** and walk into a steep climbable face |
| Climb | **W / S** up / down, **A / D** along the face; reach the top edge to mantle onto the ledge |
| Let go | **Space**, or release Shift and stop moving for 0.6 s; stamina at 0 or any window / being downed also lets go |

## Digging (`scripts/game/dig_world_s6.gd`, `scripts/world/dig_controller_s6.gd`)
* The world surface is a grid of 1.5 m cells counted from the WorldWrap min corner (2064 / 1.5 = 1376 cells per axis), so a cell
  never straddles the seam and its key / centre are canonical.
* Dig 1 and 2 carve a deeper 3D dirt pit (soil rim, dark hole, clods) and pay one deterministic buried find: Basalt Core,
  Crystal Fragment, Cyan Ore, Bio Filament or a wild Sprint 3 seed (Glowroot / Starleaf / Sungrain), or only soil. Bag first,
  overflow to the ship locker.
* Dig 3 breaches the cavern roof: a 3D wooden mine shaft (collar planks, four posts, beams, ladder, lantern) with an E point.
* Refused: off the home planet, underground / caves / dungeons, aboard or on the ship hull / deck / ramp apron, in a vehicle or
  flying the drone, swimming or on water, while busy (mining, harvesting, a window, downed), within 1.3 m of any E point or 2 m of a
  built structure, and where there is no flat floor at foot level.
* E at a shaft: `UndergroundController.travel_to_layer("underground_l1")`; `dig6.return_key` remembers the shaft and the cave return
  position points beside it, so both the new return ladder (placed in a room beside the L-1 entry, clear of the ascend shaft) and the
  ordinary ascend shaft lead back to the exact shaft (canonical position + 1 m south).
* SaveV3 optional strict block `dig_s6`: `{version: 1, digs, return_key, pits: [{key, pos: [x, z], depth 1..3, opened}]}`; refused:
  unknown fields, fractional / out-of-range depth, `opened` not matching depth 3, a pit not at its canonical cell, outside the world,
  a `return_key` that is not an open shaft. Older saves have no block.

## Climbing (`scripts/game/climb_rules_s6.gd`, `PlayerController` traverse `free_climb`)
* A face is a wall when `|normal.y| < 0.55`; it must belong to climbable scenery (group `climbable`: the landing's Cliff / Ridge /
  rock walls, basalt rock footprints, S5 hill ridges, stone-arch pillars, outcrops, boulders, ore outcrops, cave hills and the cave
  mouth's jambs and hill) and have a top 0.9–9 m above the feet. Buildings, the ship and trees are not climbable.
* Stamina 100 (integer milli-stamina): climbing −15/s, hanging −6/s, +30/s on the ground; 20 needed to grab.
* Movement uses `move_and_slide` against the face (never through Layer-1); at the top edge the explorer mantles onto the ledge
  only if a shape query finds room for the body; otherwise it lets go. Phase 3 `start_climb(points)` is untouched.

## 3D cave mouths
* Luminous Cavern (`CaveController`): `Mouth3D` (WorldMeshBuilderS5 `cave_mouth`): stone jambs + mossy lintel cut into a terraced
  rock hill, a deep recessed dark tunnel, bioluminescent moss and two warm lanterns (+ lights). The old box arch and flat sprites are
  hidden; jamb colliders, the dark void, label and `EnterCave` are unchanged. `MouthHill` boxes make the hill solid and climbable,
  except a box that a Frontier node / prop / wildlife anchor / 4T feature of the loaded seed stands in.
* Underground layers: ascend shafts show a 3D ladder, descend shafts a 3D timbered mine shaft (`Shaft3D`).
* Frontier: the S5 scatter adds natural `cave_hill` scenery (a slot in every Giant Root Forest / Crystal Highlands chunk, appended
  last so no older key moves): the same 3D mouth, solid climbable rock, and E at the mouth goes down to L-1 with the way back at that
  mouth. A cave hill is placed by its real footprint (`DestructibleWorldS5.FOOTPRINTS`: a 3.6 m body disc 2.2 m behind the mouth,
  open ground 1.5 m before it, x the piece's scale), searched over a deterministic 9x9 grid and four facings; it lands only in a
  chunk with room for it (a handful per 13x13 chunks with the default seed) and is placed before the smaller scatter pieces.

## Landing 3D trees and rocks (`ForestProp`)
Painted trees (`tree_*`, `canopy_tree*`, `gnarled_tree*`) and basalt rocks (`rock_basalt_*`) build a `Model3D` child at runtime
(sized to the painted silhouette; giant trees -> `tree_giant`, crescent C -> `tree_wetland`, others `tree_root`; tall rocks ->
`rock_outcrop`, low -> `boulder`) and hide the sprite and glow. The sprite stays in the tree, so `_visual_height`, the fade
zone, footprints, ground snap and every existing test keep working; the model follows the prop's own fade (`_sync_model_alpha`,
one fade material per prop) and the OcclusionFadeController leaves `Model3D` to the prop. The generated `.tscn` is untouched.

Tests: `tests/integration/test_sprint6_dig_climb_caves.gd`.
