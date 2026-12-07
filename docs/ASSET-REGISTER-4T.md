# STARLiT — Asset Register (Phase 4T)

No image generation was available to the agent in this phase. 4T reuses painted assets and builds new
features from primitives with the 4T palette; this register lists what is used and what is still needed.

## Used (existing)

| Asset | Path | Used for |
|---|---|---|
| Painted props + glow layers | `assets/sprites/starlit_night/{plant_fibers,plant_cups,plant_fins,tree_crescent_a,tree_crescent_b,crystal_spire_giant,spore_crystal,pond_lily_glow,wetland_reed_glow}.png` | feature flora, spires, lilies, reeds, plateau tree |
| Frontier ground / pond shaders | `FrontierGroundShader`, `FrontierPondShader` | floors, the shallow stream |
| Primitives (BoxMesh, PrismMesh, QuadMesh) | `scripts/world/feature_builder_4t.gd` (`LOOK` palette) | root walls, bridge deck, ramps, terraces, plateau cliffs, ravine walls, ruin walls, rubble, door, waterfall sheet, discovery shards |
| Contact shadows / navy rims | `FeatureBuilder4T._sprite`, `_solid` | grounding sprites, edge read at 45 deg |

Palette: deep indigo shadows, emerald / teal terrain (`moss`, `cliff`), mint discoveries (`DISCOVERY_COLOR`),
amber safety (ship marker), violet ancient tech (ruin light, map features).

## Needed (Phase 4U backlog, prompts for an image model)

| # | Asset | Prompt |
|---|---|---|
| 1 | Root bridge sprite sheet (deck, ramps, side roots) | "Semi-pixel HD-2D sprite, oblique 45 deg view, giant alien root forming a walkable arch bridge over a root mass, bark in deep brown with teal moss and faint mint bioluminescent veins, dark navy 1 px outline, transparent background, 256x128" |
| 2 | Plateau cliff tiles (top edge, face, corner) | "Semi-pixel HD-2D tileset, oblique 45 deg, alien basalt plateau cliff with emerald moss lip and indigo shadowed face, crisp pixel edges, navy outline, seamless 64x64 tiles" |
| 3 | Crystal terrace + ramp | "Semi-pixel HD-2D, oblique 45 deg, violet-blue crystal rock terrace with a natural sloped ramp, glowing cyan crystal seams, navy outline, transparent background" |
| 4 | Ravine walls + rubble | "Semi-pixel HD-2D, oblique 45 deg, narrow rocky ravine walls of dark basalt with mineable rubble pile blocking one end, cyan ore flecks, navy outline" |
| 5 | Ruin pocket kit (walls, sealed door, glyph panel) | "Semi-pixel HD-2D, oblique 45 deg, ancient alien stone ruin walls with violet glowing glyphs and a sealed circular door, overgrown with moss, navy outline, transparent" |
| 6 | Waterfall + pool | "Semi-pixel HD-2D animated waterfall 4 frames, pale cyan water falling from a mossy ledge into a glowing pool, 45 deg oblique, transparent background" |
| 7 | Discovery props (cache crate, inscription stone, specimen jar, trace marks) | "Semi-pixel HD-2D props, oblique 45 deg, abandoned expedition supply crate with amber light, alien inscription stone, glowing research specimen pod, claw marks on roots; mint glow accents, navy outlines, 64x64 each" |
| 8 | Aquatic flora (coral-like fronds, glow kelp, rock clusters) | "Semi-pixel HD-2D underwater flora set, bioluminescent coral fronds and kelp in teal and mint, mossy rocks, caustic light, 45 deg oblique, transparent" |
| 9 | Cavern waterfall template art | "Semi-pixel HD-2D underground waterfall in a crystal cavern, cyan mist, 45 deg oblique" |

## Known visual limits

Features are readable but primitive (boxes with rims); no painted cliff / bridge art yet; waterfall is a static
translucent quad; no new particles or caustics. Concept art was not produced in this phase; every image in
`docs/screenshots/4t/` is an in-game render.
