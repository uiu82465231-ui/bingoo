# Sprint 13 · 2.5D Space Art & Theme Overhaul

Presentation-only pass over green S12B. It turns the Earth-forest camping look into **STARLiT 2.5D Space Survival**:
- a crisp pixel astronaut and props on clean 3D space terrain;
- moody cosmic lighting.

No item, biome, quest, save or interaction id changes. SaveV3 is untouched. Colliders, footprints and E points stay where
they were. Farming rules and Guardian state machines are untouched (they belong to S14 / S15).

## Modules (`scripts/s13/`)

| File | Role |
|---|---|
| `space_art_controller_s13.gd` | `SpaceArtControllerS13` (`ForestLanding.space_art`): atmosphere, orbital horizon band, habitat restyle, Habitat Relay, crashed starship. |
| `space_flora_s13.gd` | `SpaceFloraS13`: alien flora shapes that `WorldMeshBuilderS5` delegates to. Same ids, cache, sizes and test contracts. |
| `space_mesh_s13.gd` | `SpaceMeshS13`: cached meshes (relay, starship, planter frame, crops, porthole, solar, airlock, stripe, cables) and shared flat materials. |
| `space_theme_labels.gd` | `SpaceThemeLabels`: display-only label layer, e.g. Wood → Regolith Alloy, Berry → O2 Algae, Campfire → Habitat Relay, Forest → Crater Plains. |
| `space_telemetry_s13.gd` | `SpaceTelemetryS13`: the suit telemetry card and the visor-edge hazards, drawn by `scripts/art/study.gd`. |

Wiring in `forest_landing.gd` is three calls:
- `setup_atmosphere` runs before `Phase2BController.setup`, so the 4N light phases and the spore-moon swap start from the S13 values.
- `setup` runs after the S11 home controller and before the occlusion controller's first scan.
- `tick` runs every frame, but only writes when the horizon's visibility changes.

## A. Atmosphere

**Sky.** `shaders/cosmos_sky_s13.gdshader` and the shared `shaders/cosmos_s13.gdshaderinc` draw:
- multi-brightness pixel stars;
- an indigo / teal nebula band;
- a ringed gas planet.

The sky is screen-space because the camera is orthographic: every pixel looks the same way, so a direction-based sky would be one flat colour. It is static (no time input) and rendered **once** into a 2D-only `SubViewport` (`shaders/cosmos_bake_s13.gdshader`, `UPDATE_ONCE`, re-baked only on a window resize, at most 720 px tall). The sky pass and the horizon band only sample that texture: the Compatibility renderer draws the sky full-screen before the ground, so a frame never pays for the noise / planet maths.
- The ambient light stays a colour and reflections are off, so the sky never costs a radiance update.
- The planet's light phases still write `background_color`, which a sky ignores (harmless).

**Starlight.** The existing `Moon` directional light becomes cool starlight `(0.74, 0.80, 1.0)` at 0.6 energy, with specular 0.22 (no blown highlights). The ambient fill is cool `(0.42, 0.47, 0.74)` at 0.52.

**Orbital horizon.** The 45° orthographic camera never sees a horizon. Instead, `shaders/orbital_horizon_s13.gdshader` draws a thin band of the same cosmos at the far (top) edge of the view:
- the gas planet rises over the rim, left of centre and clear of the HUD stacks;
- the band fades through a cyan atmosphere rim into a soft cool haze over the far ground. This is screen-space distance fog. Environment fog stays owned by S9's spore mist.

The band sits on its own `CanvasLayer` (layer -1, under the HUD), is mouse-transparent, covers only the top 37 % of the view (the cosmos is computed only where open sky shows), and only shows on an open planet surface. The cosmos sky background is switched on with it (flat base colour elsewhere, so software WebGL pays nothing off-surface). Both are hidden:
- aboard the ship;
- underground;
- in caves and dungeons;
- on the title screen.

## B. Zero-Earth biomes (same collision footprints)

**Xenogrove (forest trees).** Organ-pipe clusters:
- `tree_root`: teal glass pipes on violet root bulbs.
- `tree_giant`: tall magenta / teal pipe spires.
- `tree_wetland`: spore stalks with glowing bulb caps.

**Crystal Highlands.** `tree_crystal` is stepped hexagonal basalt columns crowned with magenta / cyan crystal spires. Outcrops are hex basalt columns.

**Small props.**
- Bushes are spore-pod clusters.
- Stumps are sheared pipe stubs.
- Mushroom rings are crystal sprout rings.
- Rubble is meteoric iron scrap.
- Rocks are meteoric iron.
- Boulders are basalt with a crystal crust.
- Mine-shaft timber is alloy struts.

**Crater Plains.**
- Slate-lavender regolith on the ground (`frontier_ground.gdshader`).
- Crater rims in the `BiomeMeshS12` regolith palette.

**Alien Sea** (`sea_water_s12.gdshader`):
- dark bioluminescent teal water with bright cyan glints;
- crystalline pale-cyan sandbars;
- dark basalt coastal rocks.

**Settlements.** Prefab habitat modules: alloy panel walls with rivets and dome caps (`canopy_town.gdshader`, one shared unit dome).

**Megafauna.** Geometric sensor features replace animal faces:
- Titan: a faceted prow and a tri-sensor crest.
- Behemoth: a crystal visor slit.
- Leviathan: an arc of sensor nodes.

## C. Home base

**Habitat dome.** The S11 walk-in camp home is restyled as a white / orange pressurized habitat dome:
- alternating white panels and an orange low band;
- an orange trim ring with cyan status lights;
- an airlock frame in the door gap;
- four warm portholes;
- roof and ground solar panels;
- cables to the relay;
- a cyan beacon cap.

The S11 `Upper` node is the roof cutaway. `Upper` carries the `s13_cutaway_seam_y` meta (the low band height) for S14. Walls, door gap, the `Inside` area and the three E points are unchanged.

**Habitat Relay.** The camp campfire art becomes a Habitat Relay pylon (sprite hidden). Its Layer-1 footprint still blocks, and the pre-existing camp light turns cyan (no light added).

**Crashed starship.** It lies nose-down in the landing pond north of the camp. The pond's walled bank already keeps everyone out, so the wreck needs no collider and blocks no route, E point or Beacon clearance.
- Its three empty dorsal core bays are `CoreBay_<id>` markers with `bay_id`, `bay_name` and `filled = false` metas, ready for S15:
  - Thruster Core;
  - Life-Support Regulator;
  - Quantum Nav-Core.

**Hydroponic planters.** S3 Farm Plots become glass hydroponic planters: an alloy hex tray, a nutrient-gel bed and a glass dome with ribs. Crops by style:
- cyan O2 Algae (Glowroot, Starleaf);
- amber Energy Crystals (Sungrain, Emberpepper);
- violet Bio-Polymer Bulbs (Dewberry).

The `Soil` / `Crop` nodes and the stage child counts keep the S3 contracts.

## D. HUD

The field card is now EVA suit telemetry, read from the live `Hud1B` bars:
- integrity (red);
- O2 (cyan): the dive tank or cavern O2 when relevant, else a full suit tank;
- Suit Power (amber): the suit lamp cell, `[Q]` swaps cells;
- Rations / H₂O.

Each bar has a pixel icon. Visor-edge glows and corner brackets appear only while a hazard lasts:
- integrity ≤ 30 %;
- O2 ≤ 30 %;
- Suit Power empty.

The minimap footer draws zone names through `SpaceThemeLabels`. The `zone_name` data the tests read is unchanged.

## Guardrails kept

- No emission-dependent looks: S13 materials brighten albedo. The glow surfaces reuse the existing S5 unshaded vertex-colour material that S9 brightens.
- No new `OmniLight3D` / `SpotLight3D`.
- No `_process` on props. Meshes and materials are cached and shared. Meshes are assigned before they enter the tree, so planters and crops never trigger an occlusion rescan.
- No `Rect2.grow` added (the visor drawing guards zero sizes).

## Tests

`tests/integration/test_s13_space_art.gd` covers:
- labels;
- zero leaf-green / bark-brown faces on every flora variant;
- mesh caching and emission-free materials;
- sky, starlight and horizon per context;
- the habitat, relay and wreck contracts (bays, no collider, inside the pond bank, clear of Beacon A and E points);
- planters and crops;
- the telemetry readings.
