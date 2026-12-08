# STARLiT — Environment Art (Phase 4U)

## Added / changed in 4U

| Area | What | Evidence |
|---|---|---|
| Cave L-1 | **Mistfall Grotto**: waterfall (stepped shader), stepped rock strata, lower pool (swimmable), foam, CPU mist, moss patches, glowing crystals, walkable terrace + ramp, Tier-2 prism vein, discovery `cdsc_wf`, safe room | `test_waterfall_cave_4u`, shot 19 |
| Underwater | clue dressing for the three 4T discoveries: reef vent rock ring + bubbles + plants; sunken machinery, gear ring, glyph plinth (violet), crystals; Leviathan scale-mark slabs with cyan gouges | `test_aquatic_4u`, shots 22–23 |
| Surface | Exploration Beacons (plinth, rim, mast, prism, light, contact shadow, label) | `test_beacon_travel_4u`, shot 46 |
| Set sprites | route lantern, trail marker, shortcut gates, beacon: white halo removed (`defringe_4u.py --erode`) | asset audit, shot 03 |

Generators: Frontier features (4T, v1) and cave generator v1 unchanged for existing rooms / ids; the grotto is an
additive room (all 10 test seeds BFS-connected).

## PENDING ART

Ground texture set (soil, moss, grass, mud, cobblestone, crystal soil, ancient floor, industrial floor) beyond the
current world-space shaders, new giant-tree / wetland / highland / settlement prop sheets: `IMAGE-PROMPTS-4U.md`.
Settlements, cliffs and the Frontier keep their 4O / 4T looks (screenshots 24–27, 12–17).
