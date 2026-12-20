# Canopy B · Watershed

Use the original F5 scene in Godot 4.7.2 with the default B kit. Compare to
`0f04fa087e23e16e42378e56833a2f75b87a024b` in a separate checkout. The
`--art=A` review flag selects the earlier art study, not the round 2 baseline.

## Render bindings

Run `python tools/art/paint_watershed.py` from the project root with Pillow,
then `godot --headless --editor --import`. Source pixels are drawn directly
on the grids. NPC role details are in `tools/art/paint_canopy.py`.
No original sprites, generated scenes or save records are replaced.

| B file group | Producer and live consumer | Placement |
|---|---|---|
| 36 form sheets | creatures_4l evolution trees, CompanionController | 80 px, 4 columns, 8 headings. Front frame for worker portraits. Delivered 4V assets take precedence. |
| 7 ember sheets | EmberPet | 80 px, 8 headings, original 4D action counts and frame clock. Foot reference at y=76. |
| 6 patrol sheets | Enemy4O | 96 px, 4 columns, 8 walking and 8 warning rows. Uses existing movement and telegraph state. |
| 13 dock tiles | OutpostController | 96 px at the existing station centres. Existing lights and status labels remain live. |
| 43 wild tiles | UndergroundController, CaveController, AethronBoss, DestructibleWall, UnderwaterZone and DroneController | Original spawn points, shaft and creature centres, resource and vehicle pivots. Includes calm and warned, open and tucked, cracked and intact art. |
| 87 new icons | Hud1B and Phase4JUI | 48 px recipe and bag slots. Includes consumables, tools, modules and Guardian drops. |
| 3 revised NPC sheets | SettlementController and DialoguePanel | 80 × 120 frames. Portrait samples the upper 80 px of the front pose. |

Cavern finish and reduced foreground mesh height are render-only. A low
edge still blocks movement. The bedrock collider remains 3.2 m high.
Rover trim is attached to Visual. River materials retain their original
swim boundaries. The danger trace is an extra translucent pass on the
same edge mesh. It does not expand the damaging area. No AI, combat
rules, inventory transactions or SaveV3 fields change.

## Checks

Run `STARLIT_TEST_ONLY=test_canopy_watershed godot --headless --fixed-fps 60 -s tests/run_tests.gd`.
Remove the filter for the full suite. For visual checks use the same
clock and profile at both revisions. Inspect the cabin, River Glade, Frontier,
Wetlands, the Vespara nest and each shaft from L1 to L5. Also check the
reticle, Workbench, return from Esc and a copy of an older save.

This pass covers live bindings, not sign-off of every portrait, animation
transition or platform. Generation of the B kit does not fill optional 4V
asset slots. Keep the original fallback textures in release packages.
