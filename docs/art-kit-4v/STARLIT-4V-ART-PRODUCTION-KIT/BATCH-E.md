# Batch E: Forest and wetlands props

- Slots: **17** (art files 17 + glow masks 17 = 34 PNG files to deliver)
- Individual frames / images to paint: 17
- Read by the game today: **0 of 17** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- **None of these 17 slots is read by the game yet** (the manifest text says 'opt-in by slot id' but that opt-in code does not exist). They validate and install; nothing displays them until an integration task is done.
- These props have no fallback file; the current painted-forest props stay until integration.
- Variants of one family (giant_tree_1..4, fern_1..3, mushroom_1..3, mossy_rock_1..3, lily_1..2, reeds_1..2) should differ in silhouette but share palette and scale.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `forest_giant_tree_1.png` | `forest_giant_tree_1_glow.png` | 256x384 | `env.forest.giant_tree_1` | NOT WIRED |
| `forest_giant_tree_2.png` | `forest_giant_tree_2_glow.png` | 256x384 | `env.forest.giant_tree_2` | NOT WIRED |
| `forest_giant_tree_3.png` | `forest_giant_tree_3_glow.png` | 256x384 | `env.forest.giant_tree_3` | NOT WIRED |
| `forest_giant_tree_4.png` | `forest_giant_tree_4_glow.png` | 256x384 | `env.forest.giant_tree_4` | NOT WIRED |
| `forest_fern_1.png` | `forest_fern_1_glow.png` | 96x96 | `env.forest.fern_1` | NOT WIRED |
| `forest_fern_2.png` | `forest_fern_2_glow.png` | 96x96 | `env.forest.fern_2` | NOT WIRED |
| `forest_fern_3.png` | `forest_fern_3_glow.png` | 96x96 | `env.forest.fern_3` | NOT WIRED |
| `forest_mushroom_1.png` | `forest_mushroom_1_glow.png` | 96x96 | `env.forest.mushroom_1` | NOT WIRED |
| `forest_mushroom_2.png` | `forest_mushroom_2_glow.png` | 96x96 | `env.forest.mushroom_2` | NOT WIRED |
| `forest_mushroom_3.png` | `forest_mushroom_3_glow.png` | 96x96 | `env.forest.mushroom_3` | NOT WIRED |
| `forest_mossy_rock_1.png` | `forest_mossy_rock_1_glow.png` | 128x96 | `env.forest.mossy_rock_1` | NOT WIRED |
| `forest_mossy_rock_2.png` | `forest_mossy_rock_2_glow.png` | 128x96 | `env.forest.mossy_rock_2` | NOT WIRED |
| `forest_mossy_rock_3.png` | `forest_mossy_rock_3_glow.png` | 128x96 | `env.forest.mossy_rock_3` | NOT WIRED |
| `wetland_lily_1.png` | `wetland_lily_1_glow.png` | 96x64 | `env.wetland.lily_1` | NOT WIRED |
| `wetland_lily_2.png` | `wetland_lily_2_glow.png` | 96x64 | `env.wetland.lily_2` | NOT WIRED |
| `wetland_reeds_1.png` | `wetland_reeds_1_glow.png` | 96x128 | `env.wetland.reeds_1` | NOT WIRED |
| `wetland_reeds_2.png` | `wetland_reeds_2_glow.png` | 96x128 | `env.wetland.reeds_2` | NOT WIRED |

## Slot specifications

### `forest_giant_tree_1.png`  ·  env.forest.giant_tree_1

| Field | Value |
|---|---|
| Asset ID | env.forest.giant_tree_1 |
| Asset name | env.forest.giant_tree_1 |
| Batch | E |
| Priority | B |
| Expected filename | forest_giant_tree_1.png |
| Glow filename | forest_giant_tree_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 384 |
| Frame width | 256 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 372] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_giant_tree_1_glow.png, same size 256x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.giant_tree_1 — giant alien tree: crescent canopy, thick trunk with exposed roots, glowing stalks, 256x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask forest_giant_tree_1_glow.png same size 256x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_giant_tree_1.png` and `forest_giant_tree_1_glow.png` in that folder, then add `--install`.

### `forest_giant_tree_2.png`  ·  env.forest.giant_tree_2

| Field | Value |
|---|---|
| Asset ID | env.forest.giant_tree_2 |
| Asset name | env.forest.giant_tree_2 |
| Batch | E |
| Priority | B |
| Expected filename | forest_giant_tree_2.png |
| Glow filename | forest_giant_tree_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 384 |
| Frame width | 256 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 372] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_giant_tree_2_glow.png, same size 256x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.giant_tree_2 — giant alien tree: crescent canopy, thick trunk with exposed roots, glowing stalks, 256x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask forest_giant_tree_2_glow.png same size 256x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_giant_tree_2.png` and `forest_giant_tree_2_glow.png` in that folder, then add `--install`.

### `forest_giant_tree_3.png`  ·  env.forest.giant_tree_3

| Field | Value |
|---|---|
| Asset ID | env.forest.giant_tree_3 |
| Asset name | env.forest.giant_tree_3 |
| Batch | E |
| Priority | B |
| Expected filename | forest_giant_tree_3.png |
| Glow filename | forest_giant_tree_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 384 |
| Frame width | 256 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 372] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_giant_tree_3_glow.png, same size 256x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.giant_tree_3 — giant alien tree: crescent canopy, thick trunk with exposed roots, glowing stalks, 256x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask forest_giant_tree_3_glow.png same size 256x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_giant_tree_3.png` and `forest_giant_tree_3_glow.png` in that folder, then add `--install`.

### `forest_giant_tree_4.png`  ·  env.forest.giant_tree_4

| Field | Value |
|---|---|
| Asset ID | env.forest.giant_tree_4 |
| Asset name | env.forest.giant_tree_4 |
| Batch | E |
| Priority | B |
| Expected filename | forest_giant_tree_4.png |
| Glow filename | forest_giant_tree_4_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 384 |
| Frame width | 256 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 372] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_giant_tree_4_glow.png, same size 256x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.giant_tree_4 — giant alien tree: crescent canopy, thick trunk with exposed roots, glowing stalks, 256x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 326-384 (pivot y 372 +-12% of 384), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask forest_giant_tree_4_glow.png same size 256x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_giant_tree_4.png` and `forest_giant_tree_4_glow.png` in that folder, then add `--install`.

### `forest_fern_1.png`  ·  env.forest.fern_1

| Field | Value |
|---|---|
| Asset ID | env.forest.fern_1 |
| Asset name | env.forest.fern_1 |
| Batch | E |
| Priority | B |
| Expected filename | forest_fern_1.png |
| Glow filename | forest_fern_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_fern_1_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.fern_1 — alien fern cluster, mint glow tips, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_fern_1_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_fern_1.png` and `forest_fern_1_glow.png` in that folder, then add `--install`.

### `forest_fern_2.png`  ·  env.forest.fern_2

| Field | Value |
|---|---|
| Asset ID | env.forest.fern_2 |
| Asset name | env.forest.fern_2 |
| Batch | E |
| Priority | B |
| Expected filename | forest_fern_2.png |
| Glow filename | forest_fern_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_fern_2_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.fern_2 — alien fern cluster, mint glow tips, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_fern_2_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_fern_2.png` and `forest_fern_2_glow.png` in that folder, then add `--install`.

### `forest_fern_3.png`  ·  env.forest.fern_3

| Field | Value |
|---|---|
| Asset ID | env.forest.fern_3 |
| Asset name | env.forest.fern_3 |
| Batch | E |
| Priority | B |
| Expected filename | forest_fern_3.png |
| Glow filename | forest_fern_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_fern_3_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.fern_3 — alien fern cluster, mint glow tips, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_fern_3_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_fern_3.png` and `forest_fern_3_glow.png` in that folder, then add `--install`.

### `forest_mushroom_1.png`  ·  env.forest.mushroom_1

| Field | Value |
|---|---|
| Asset ID | env.forest.mushroom_1 |
| Asset name | env.forest.mushroom_1 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mushroom_1.png |
| Glow filename | forest_mushroom_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mushroom_1_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mushroom_1 — alien mushroom group, cyan caps, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_mushroom_1_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mushroom_1.png` and `forest_mushroom_1_glow.png` in that folder, then add `--install`.

### `forest_mushroom_2.png`  ·  env.forest.mushroom_2

| Field | Value |
|---|---|
| Asset ID | env.forest.mushroom_2 |
| Asset name | env.forest.mushroom_2 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mushroom_2.png |
| Glow filename | forest_mushroom_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mushroom_2_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mushroom_2 — alien mushroom group, cyan caps, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_mushroom_2_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mushroom_2.png` and `forest_mushroom_2_glow.png` in that folder, then add `--install`.

### `forest_mushroom_3.png`  ·  env.forest.mushroom_3

| Field | Value |
|---|---|
| Asset ID | env.forest.mushroom_3 |
| Asset name | env.forest.mushroom_3 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mushroom_3.png |
| Glow filename | forest_mushroom_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 96 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 90] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mushroom_3_glow.png, same size 96x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mushroom_3 — alien mushroom group, cyan caps, 96x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 78-96 (pivot y 90 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask forest_mushroom_3_glow.png same size 96x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mushroom_3.png` and `forest_mushroom_3_glow.png` in that folder, then add `--install`.

### `forest_mossy_rock_1.png`  ·  env.forest.mossy_rock_1

| Field | Value |
|---|---|
| Asset ID | env.forest.mossy_rock_1 |
| Asset name | env.forest.mossy_rock_1 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mossy_rock_1.png |
| Glow filename | forest_mossy_rock_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 96 |
| Frame width | 128 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 88] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mossy_rock_1_glow.png, same size 128x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mossy_rock_1 — moss-covered rock, 128x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask forest_mossy_rock_1_glow.png same size 128x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mossy_rock_1.png` and `forest_mossy_rock_1_glow.png` in that folder, then add `--install`.

### `forest_mossy_rock_2.png`  ·  env.forest.mossy_rock_2

| Field | Value |
|---|---|
| Asset ID | env.forest.mossy_rock_2 |
| Asset name | env.forest.mossy_rock_2 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mossy_rock_2.png |
| Glow filename | forest_mossy_rock_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 96 |
| Frame width | 128 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 88] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mossy_rock_2_glow.png, same size 128x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mossy_rock_2 — moss-covered rock, 128x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask forest_mossy_rock_2_glow.png same size 128x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mossy_rock_2.png` and `forest_mossy_rock_2_glow.png` in that folder, then add `--install`.

### `forest_mossy_rock_3.png`  ·  env.forest.mossy_rock_3

| Field | Value |
|---|---|
| Asset ID | env.forest.mossy_rock_3 |
| Asset name | env.forest.mossy_rock_3 |
| Batch | E |
| Priority | B |
| Expected filename | forest_mossy_rock_3.png |
| Glow filename | forest_mossy_rock_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 96 |
| Frame width | 128 |
| Frame height | 96 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 88] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: forest_mossy_rock_3_glow.png, same size 128x96, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | moss #234E46 #2F6B55 + mint #5CF2D6 #9CFFE8; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.forest.mossy_rock_3 — moss-covered rock, 128x96 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x96 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 76-96 (pivot y 88 +-12% of 96), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask forest_mossy_rock_3_glow.png same size 128x96; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `forest_mossy_rock_3.png` and `forest_mossy_rock_3_glow.png` in that folder, then add `--install`.

### `wetland_lily_1.png`  ·  env.wetland.lily_1

| Field | Value |
|---|---|
| Asset ID | env.wetland.lily_1 |
| Asset name | env.wetland.lily_1 |
| Batch | E |
| Priority | B |
| Expected filename | wetland_lily_1.png |
| Glow filename | wetland_lily_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 64 |
| Frame width | 96 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 40] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 32-48 (pivot y 40 +-12% of 64), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: wetland_lily_1_glow.png, same size 96x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | jade water #2F6B55 + mint #5CF2D6 #9CFFE8 on #141B2D; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.wetland.lily_1 — glowing lily pads on dark water (flat, seen from 45 degrees), 96x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 32-48 (pivot y 40 +-12% of 64), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask wetland_lily_1_glow.png same size 96x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `wetland_lily_1.png` and `wetland_lily_1_glow.png` in that folder, then add `--install`.

### `wetland_lily_2.png`  ·  env.wetland.lily_2

| Field | Value |
|---|---|
| Asset ID | env.wetland.lily_2 |
| Asset name | env.wetland.lily_2 |
| Batch | E |
| Priority | B |
| Expected filename | wetland_lily_2.png |
| Glow filename | wetland_lily_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 64 |
| Frame width | 96 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 40] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 32-48 (pivot y 40 +-12% of 64), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: wetland_lily_2_glow.png, same size 96x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | jade water #2F6B55 + mint #5CF2D6 #9CFFE8 on #141B2D; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.wetland.lily_2 — glowing lily pads on dark water (flat, seen from 45 degrees), 96x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 32-48 (pivot y 40 +-12% of 64), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask wetland_lily_2_glow.png same size 96x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `wetland_lily_2.png` and `wetland_lily_2_glow.png` in that folder, then add `--install`.

### `wetland_reeds_1.png`  ·  env.wetland.reeds_1

| Field | Value |
|---|---|
| Asset ID | env.wetland.reeds_1 |
| Asset name | env.wetland.reeds_1 |
| Batch | E |
| Priority | B |
| Expected filename | wetland_reeds_1.png |
| Glow filename | wetland_reeds_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 128 |
| Frame width | 96 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: wetland_reeds_1_glow.png, same size 96x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | jade water #2F6B55 + mint #5CF2D6 #9CFFE8 on #141B2D; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.wetland.reeds_1 — wet reed clump, mint tips, 96x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask wetland_reeds_1_glow.png same size 96x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `wetland_reeds_1.png` and `wetland_reeds_1_glow.png` in that folder, then add `--install`.

### `wetland_reeds_2.png`  ·  env.wetland.reeds_2

| Field | Value |
|---|---|
| Asset ID | env.wetland.reeds_2 |
| Asset name | env.wetland.reeds_2 |
| Batch | E |
| Priority | B |
| Expected filename | wetland_reeds_2.png |
| Glow filename | wetland_reeds_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 96 |
| Height | 128 |
| Frame width | 96 |
| Frame height | 128 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [48, 120] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: wetland_reeds_2_glow.png, same size 96x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | jade water #2F6B55 + mint #5CF2D6 #9CFFE8 on #141B2D; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.wetland.reeds_2 — wet reed clump, mint tips, 96x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 96x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask wetland_reeds_2_glow.png same size 96x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `wetland_reeds_2.png` and `wetland_reeds_2_glow.png` in that folder, then add `--install`.

