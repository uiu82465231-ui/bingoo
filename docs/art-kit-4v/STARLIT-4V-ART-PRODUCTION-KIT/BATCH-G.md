# Batch G: Aquatic reef pieces

- Slots: **4** (art files 4 + glow masks 4 = 8 PNG files to deliver)
- Individual frames / images to paint: 4
- Read by the game today: **0 of 4** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- **None of these 4 slots is read by the game yet.**
- Subjects by listed order (assumed): alien coral-like formation, rock arch, sunken machinery, ruin column. Teal to deep blue palette.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `aquatic_reef_1.png` | `aquatic_reef_1_glow.png` | 128x128 | `env.aquatic.reef_1` | NOT WIRED |
| `aquatic_reef_2.png` | `aquatic_reef_2_glow.png` | 128x128 | `env.aquatic.reef_2` | NOT WIRED |
| `aquatic_reef_3.png` | `aquatic_reef_3_glow.png` | 128x128 | `env.aquatic.reef_3` | NOT WIRED |
| `aquatic_reef_4.png` | `aquatic_reef_4_glow.png` | 128x128 | `env.aquatic.reef_4` | NOT WIRED |

## Slot specifications

### `aquatic_reef_1.png`  ·  env.aquatic.reef_1

| Field | Value |
|---|---|
| Asset ID | env.aquatic.reef_1 |
| Asset name | env.aquatic.reef_1 |
| Batch | G |
| Priority | B |
| Expected filename | aquatic_reef_1.png |
| Glow filename | aquatic_reef_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 128 |
| Frame width | 128 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: aquatic_reef_1_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | teal to deep blue: #5CF2D6 #37D6F5 on #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | alien coral-like formation |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.aquatic.reef_1: alien underwater piece (alien coral-like formation), 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask aquatic_reef_1_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `aquatic_reef_1.png` and `aquatic_reef_1_glow.png` in that folder, then add `--install`.

### `aquatic_reef_2.png`  ·  env.aquatic.reef_2

| Field | Value |
|---|---|
| Asset ID | env.aquatic.reef_2 |
| Asset name | env.aquatic.reef_2 |
| Batch | G |
| Priority | B |
| Expected filename | aquatic_reef_2.png |
| Glow filename | aquatic_reef_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 128 |
| Frame width | 128 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: aquatic_reef_2_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | teal to deep blue: #5CF2D6 #37D6F5 on #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | rock arch |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.aquatic.reef_2: alien underwater piece (rock arch), 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask aquatic_reef_2_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `aquatic_reef_2.png` and `aquatic_reef_2_glow.png` in that folder, then add `--install`.

### `aquatic_reef_3.png`  ·  env.aquatic.reef_3

| Field | Value |
|---|---|
| Asset ID | env.aquatic.reef_3 |
| Asset name | env.aquatic.reef_3 |
| Batch | G |
| Priority | B |
| Expected filename | aquatic_reef_3.png |
| Glow filename | aquatic_reef_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 128 |
| Frame width | 128 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: aquatic_reef_3_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | teal to deep blue: #5CF2D6 #37D6F5 on #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | sunken machinery |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.aquatic.reef_3: alien underwater piece (sunken machinery), 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask aquatic_reef_3_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `aquatic_reef_3.png` and `aquatic_reef_3_glow.png` in that folder, then add `--install`.

### `aquatic_reef_4.png`  ·  env.aquatic.reef_4

| Field | Value |
|---|---|
| Asset ID | env.aquatic.reef_4 |
| Asset name | env.aquatic.reef_4 |
| Batch | G |
| Priority | B |
| Expected filename | aquatic_reef_4.png |
| Glow filename | aquatic_reef_4_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 128 |
| Frame width | 128 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: aquatic_reef_4_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | teal to deep blue: #5CF2D6 #37D6F5 on #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | ruin column |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.aquatic.reef_4: alien underwater piece (ruin column), 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask aquatic_reef_4_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `aquatic_reef_4.png` and `aquatic_reef_4_glow.png` in that folder, then add `--install`.

