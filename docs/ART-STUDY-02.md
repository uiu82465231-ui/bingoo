# STARLiT • Field review 02

Compare the original F5 scene at the unchanged orthographic camera. The unflagged game now uses the selected B art with the normal SaveV3 path. The historical comparison remains at bc71934. In a clean profile, after Godot 4.7.2 import, run one of the following from the repository root.

```sh
godot --path . -- --art=A
godot --path . -- --art=B
```

A uses a cooler, quieter ground, a round scout helmet and one locator. B uses a warm canopy with luminous hanging seeds, a twin-fin helmet, denser ground marks and a vented deck. Both use the same measured 8 headings, foot anchor, combat timings and existing controllers. Each study uses its own user file. Press F7 for the original status readouts, map notes and station signs. The lighter HUD is a design study for the ship and the field. Check the original details for survival, inventory and recovery information.

## Repeatable captures

Use separate XDG data directories from production. The view runner uses the actual scene and HUD, scripted placements and an explicit one-point test hit to show the first Guardian warning. The movement runner sends keyboard input in the clearing and uses test aim and a cut to the ore. Replace A with B or omit the flag for the existing art.

```sh
godot --fixed-fps 30 -s tools/qa/study_views.gd -- /tmp/views-A --art=A
godot --fixed-fps 30 -s tools/qa/field_camera.gd -- /tmp/movie-A --art=A
godot --headless --fixed-fps 30 -s tools/qa/field_camera.gd -- --art=A
godot --headless --fixed-fps 60 -s tests/qa/test_keyboard_camera_4w05d_qa.gd -- --art=A
godot --headless --fixed-fps 60 -s tests/run_tests.gd
```

## Import contract

Edit tools/art/paint_studies.py, run it with Pillow from the project root, then import again. SpriteManifest validates the pilot and Lumen sheet layouts and falls back to the expedition kit. Pilot frames are 80×80 in N NE E SE S SW W NW order, with six idle, twelve walk and one aim frame per heading. Lumen is a 4×3 flight study at 64×64 per cell. Ship equipment, canopy and fern textures have their original procedural sources in the same generator. scripts/art/study.gd applies art to the initial scene and listens for incoming quarry chunks. The working shader variants use the original Web-compatible renderer. Do not change world collision to match decoration.

Direction B was approved. See ART-CANOPY-B.md for the current scope, import steps and open work. Cinder gameplay stays on its own branch.
