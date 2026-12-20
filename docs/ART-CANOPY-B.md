# STARLiT · Canopy B

The owner selected B from the original game comparison at bc71934. F5 uses B on Forest Landing with the existing camera and save path. The explicit review arguments still isolate their profiles. Use a separate OS data directory or a test path for all QA. Never point a test at a player profile. The Windows review package uses a separate user folder. F7 toggles signs, inventory and detailed status. Tracked quests and the Guardian count remain in the compact HUD.

## Rebuild the graphics

Run at the project root with Pillow and Godot 4.7.2. All source drawings are generated with native pixel primitives. Rebuild both parts in order.

```sh
python3 tools/art/paint_studies.py
python3 tools/art/paint_canopy.py
godot --headless --editor --import
STARLIT_TEST_ONLY=test_canopy_art godot --headless --fixed-fps 60 -s tests/run_tests.gd
godot --headless --fixed-fps 60 -s tests/run_tests.gd
godot --headless --fixed-fps 30 -s tools/qa/field_camera.gd
godot --fixed-fps 30 -s tools/qa/study_views.gd -- /tmp/views
godot --fixed-fps 30 -s tools/qa/field_camera.gd -- /tmp/movie
```

## Bindings

SpriteManifest resolves the B kit under assets/sprites/studies/B. Retain original fallbacks and existing slot precedence. This kit has its own dimensions and must not be installed into the reserved 4V slots. The 4V status is independent.

| Art | Frame, anchor or layout | Consumer |
| --- | --- | --- |
| Explorer | 80 square, foot (40,72), N clockwise, 8 rows | PlayerVisual, world distance for gait, action time for the strike |
| Lumen flight | 64 square, seven jobs of eight rows, 4 beats | PetController, camera-relative heading |
| NPC | 80 × 120, feet (40,120), 4 × 8 per actor | SettlementController |
| Fauna | 80 square, centre, 4 × 16 calm/alert | FrontierController and unevolved followers of those species |
| Guardian | 224 square, (112,176), six poses per Guardian | GuardianBoss, night rig fallback |
| Equipment | 40 × 16, grip (9,10) | PlayerVisual |
| Machines | 128 square, existing machine transform | IndustryController |
| Plants, minerals, lamps, stations | measured from host texture height or station footprint | study.gd, HarvestNode |
| Ship and Rover | child meshes only, parent cutaway and steering transforms | canopy_hull.gd |
| Panels and icons | local style overrides and HUD icon table | canopy_skin.gd, Hud1B, Phase4JUI and menu panels |

## Remaining production work

Review finer foot and hand contact on slopes and during mounts. Check all actions and attack sequences in motion. Only the three Frontier wildlife rigs have the new follower treatment. Evolved forms, the other biomes' creatures, Emberling, raiders, underground miniboss, vehicle variants, Drone, Pod sequence, advanced base parts, cave and ocean scenery and most icons still need dedicated replacements. The Guardian bodies currently face the camera. Floor geometry gives the attack direction. The existing layouts use shared panel treatments and still need a screen-by-screen pass. Keep gameplay changes and Cinder on their own branch.
