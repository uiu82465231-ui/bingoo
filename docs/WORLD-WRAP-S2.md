# Sprint 2 · Seamless Wrap-Around Planet (Toroidal Overworld)

The home-planet overworld has no edge. Walking, sprinting or driving the rover in any
direction (cardinal or diagonal) continues on the opposite side of the map.

## Wrap rectangle

The wrap rectangle is exactly the Seeded Frontier chunk grid (`FrontierState`):

| | value |
|---|---|
| chunks | cx, cz in [-64, +64] = **129 x 129 chunks** of 16 m |
| x | [-988, 1076) |
| z | [-1027, 1037) |
| size | **2064 m x 2064 m** |

East edge of chunk +64 == west edge of chunk -64 + 2064 m (zero gap, zero overlap); same on Z.
Constants and math: `scripts/game/world_wrap.gd` (`WorldWrap`, no nodes): `wrap_pos`,
`wrapped_delta` (shortest signed vector), `wrapped_distance(_xz)`, `seam_shift`, `nearest_image`,
`wrap_chunk`, `chunk_image_offset`, `chunk_dist2`, `bearing_deg`.

## How it works

* **Anchor stays canonical.** `scripts/world/world_wrap_controller.gd` (`ForestLanding.wrap_ctl`)
  runs once per physics frame right after the rover / drone moved and before the Frontier
  streamer. When the anchor (explorer, or the rover while driving) is outside the rectangle it is
  moved by the whole lattice vector `WorldWrap.seam_shift` (±2064 m on X and/or Z).
* **Camera.** In the same frame `CameraRig` moves by exactly the same vector. Its exponential
  smoothing is untouched (goal and position move together) and the explorer's physics
  interpolation is reset (`PlayerController.wrap_shift`), so there is no whip, snap or 2 km
  interpolated sweep.
* **Followers.** Everything within 64 m of the anchor moves by the same vector: following
  companion (`CompanionController.wrap_shift`), Lumen, Emberling, rover (driven or parked
  close by; `RoverController.wrap_shift`), flying drone + launch point, `enemy`-group bodies,
  the click-move order/path, the last safe position. A parked rover near the explorer is shown
  on the explorer's side of a seam (nearest image) while its saved `RoverState.position` stays
  canonical.
* **Chunks.** `FrontierController` streams a 3x3 window around the raw chunk; neighbours past a
  seam are loaded once under their canonical key and drawn at an image offset
  (`rec.offset`, chunk `root.position`). Crossing a seam only moves chunk roots
  (`_set_chunk_offset`), never rebuilds them. Chunk-owned wildlife therefore moves with its
  chunk exactly once and simulates in its chunk's canonical frame. The old `WorldEdge*`
  perimeter cliffs are gone.
* **Ground shader.** `frontier_ground.gdshader` samples `world_pos - wrap_offset` (the image
  offset), so the ground does not pop at the crossing, and blends its large biome washes over
  the last 24 m before the east/south edges into the opposite edge so colour fields meet
  continuously at the seam.
* **Occlusion fade** works on live global positions, so it is unaffected by image offsets.
* **HUD.** Minimap (`MinimapWidget._rel`), Lumen pod hint, waypoint guidance
  (`ExplorationState4T.active_guidance`), beacon distances and Frontier gate distance use the
  shortest toroidal path. The `[M]` world map draws seams as dashed lines when they are in view.
* **Building** on the surface refuses footprints that straddle a seam (saved structures stay
  canonical).

## Never wraps

Ship interior (`ShipInterior.on_ship`), caves and underground layers L-1..L-5 (incl. Mistfall
Grotto on L-1), dungeons (y -200) and the Spore moon keep their bounded rooms
(`WorldWrapController.surface_active`). Anything below y -20 is never treated as overworld.

## Saves

No new SaveV3 field. Overworld checkpoints and rover positions are written canonical
(`ForestLanding.canonical_surface_point`, `RoverController` park/sync) and folded again on
load, so V1 / V2 / Sprint 1 saves (already inside the rectangle) load unchanged.

## Tests

`tests/integration/test_sprint2_world_wrap.gd` (in `tests/run_tests.gd`): math, real walks
E<->W, N<->S and through corners (camera delta, continuity, grounding, Lumen), seam chunk
images (floor, grounded props, shader uniforms), followers, rover driven across, bounded
rooms, HUD, save/reload near a seam and old fixtures. `tests/qa/test_frontier_floor_minimap_qa.gd`
case 10 now expects the east edge to wrap instead of a cliff.
