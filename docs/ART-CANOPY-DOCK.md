# Canopy B · dock and outpost

Reference commit 79dafa59069feca93d6ba434866a787d5c9f687e. Godot 4.7.2, compatibility renderer, default field kit. The Forest Landing generator still owns the physical ship. This pass changes runtime presentation only. No generated scene, save fields, recipes, cooldowns, aim, camera or controls change.

## Bindings

Paths for sprites below are relative to assets/sprites/studies/B/. Regenerate with `python3 tools/art/paint_dock.py`, then import with Godot. Artwork is original pixel drawing on 96 × 96 tiles. The dynamic paths resolve via SpriteManifest.study_texture. The 4U string scan cannot resolve these concatenations. The dock tests check the runtime binding instead. The optional A review and the earlier B files are retained.

| Asset in this pass | Previous state | Consumer and anchor | Change |
|---|---|---|---|
| scripts/art/canopy_hull.gd | Roof fins stayed solid on ramp | Level/Ship/Roof/CanopyCrest and Walls/CanopyPlating | Twelve-sided skylight, recessed rails, pod cowls and sill lights follow ShipInterior fade, camera silhouette follows raised cowls and crest without adding bodies |
| shaders/canopy_ramp.gdshader | UV bands in two directions | Level/Ship/Ramp/Mesh, world z 11.5–13 | Six transverse treads with edge lights and inbound chevrons |
| shaders/study_deck.gdshader | Circular hatch, shared grid | Level/Ship/Deck/Mesh, floor y 0.45 | Retain hatch, add pad halo, two sockets and aisle |
| dock_pad.png | B flat disc | PetPad/Prop, 1.42 m wide | Pair of beacons and wing mark |
| dock_cargo.png, dock_outpost_storage_ready.png | B static chest | CargoLocker/Prop, 1.66 m | Empty / stored badge follows locker contents |
| dock_outpost_power_idle.png, dock_power.png, dock_power_full.png | B static battery | BatteryStation/Visual/Prop, 1.66 m | Off / running / full, stored lights remain state-driven |
| scripts/art/study.gd | Opening-only Pet Pad callout, other signs on F7 | Markers PetPad/Use, CargoLocker/Use, BatteryStation/Use, projected into field HUD | Highlight the actual selected target, protect Explorer silhouette and suppress during modals |
| dock_outpost_storage_*, dock_outpost_power_*, dock_outpost_condenser_*, dock_outpost_grow_* | Shared 4H poses | OutpostController at centre +0.85 m, 0.0185 m/px | Storage 2, generator 2, water 3, grow bed 5 stages |
| dock_material_processor*, dock_alloy_furnace*, dock_bio_reactor* | One pose per machine | Same outpost renderer, original footprints | 4 states each. Pause, play, tick, alert match idle, working, ready, no power. Reuse live text and lights, omit incompatible old glow overlays |

Ship tiles retain ForestProp pitch, contact shadows and 44% vertical offset. The cockpit glass is darkened so it does not look like a second charge indicator. The existing global Workbench opens with O. C crafts at a nearby station. No extra world-space table or interaction has been added. The old industry controller and its 20 B machine aliases stay separate.

## Reproduction

Use an isolated XDG_DATA_HOME or separate user profile. The journey script uses user://test_saves/ship_gallery.json and never auto-loads or auto-saves. It adds two cyan ore from a fixture, positions the explorer in the clearing, then walks using the player controller and dispatches the same interaction and craft actions. Captures start after placement. Use the same script for both revisions.

```sh
godot --headless --editor --import
STARLIT_TEST_ONLY=test_canopy_dock godot --headless --fixed-fps 60 -s tests/run_tests.gd
godot --headless --fixed-fps 60 -s tests/qa/test_ship_occlusion_4x_qa.gd
godot --disable-render-loop --audio-driver Dummy --fixed-fps 30 -s tools/qa/ship_journey.gd -- /tmp/ship base
godot --disable-render-loop --audio-driver Dummy --fixed-fps 30 -s tools/qa/ship_journey.gd -- /tmp/movie movie
ffmpeg -framerate 15 -i /tmp/movie/frame%04d.png -pix_fmt yuv420p -c:v libx264 /tmp/ship.mp4
```
