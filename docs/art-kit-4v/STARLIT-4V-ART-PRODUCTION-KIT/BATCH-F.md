# Batch F: Crystal Highlands props and cave kits

- Slots: **10** (art files 10 + glow masks 10 = 20 PNG files to deliver)
- Individual frames / images to paint: 10
- Read by the game today: **0 of 10** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- **None of these 10 slots is read by the game yet.**
- SPEC CONFLICT to resolve before painting the five `env.cave.l*_kit` files: the manifest text says '4 props in one row' but each slot is a single 128x128 cell. Interim instruction used in this kit: paint one compact cluster of the layer's props inside the single 128x128 cell. The owner may instead change the slot to a 4-column sheet (512x128) in `tools/art/make_asset_slots_4v.py` and regenerate the manifest before painting.
- Subjects by listed order (assumed): L-1 crystal, L-2 roots, L-3 lake mist flora, L-4 thermal vents, L-5 ancient machinery.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `crystal_spire_1.png` | `crystal_spire_1_glow.png` | 128x192 | `env.crystal.spire_1` | NOT WIRED |
| `crystal_spire_2.png` | `crystal_spire_2_glow.png` | 128x192 | `env.crystal.spire_2` | NOT WIRED |
| `crystal_spire_3.png` | `crystal_spire_3_glow.png` | 128x192 | `env.crystal.spire_3` | NOT WIRED |
| `crystal_cliff_1.png` | `crystal_cliff_1_glow.png` | 256x192 | `env.crystal.cliff_1` | NOT WIRED |
| `crystal_cliff_2.png` | `crystal_cliff_2_glow.png` | 256x192 | `env.crystal.cliff_2` | NOT WIRED |
| `cave_l1_kit.png` | `cave_l1_kit_glow.png` | 128x128 | `env.cave.l1_kit` | NOT WIRED |
| `cave_l2_kit.png` | `cave_l2_kit_glow.png` | 128x128 | `env.cave.l2_kit` | NOT WIRED |
| `cave_l3_kit.png` | `cave_l3_kit_glow.png` | 128x128 | `env.cave.l3_kit` | NOT WIRED |
| `cave_l4_kit.png` | `cave_l4_kit_glow.png` | 128x128 | `env.cave.l4_kit` | NOT WIRED |
| `cave_l5_kit.png` | `cave_l5_kit_glow.png` | 128x128 | `env.cave.l5_kit` | NOT WIRED |

## Slot specifications

### `crystal_spire_1.png`  ·  env.crystal.spire_1

| Field | Value |
|---|---|
| Asset ID | env.crystal.spire_1 |
| Asset name | env.crystal.spire_1 |
| Batch | F |
| Priority | B |
| Expected filename | crystal_spire_1.png |
| Glow filename | crystal_spire_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 192 |
| Frame width | 128 |
| Frame height | 192 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 184] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_spire_1_glow.png, same size 128x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.crystal.spire_1 — violet crystal spire cluster with glow, 128x192 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x192 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask crystal_spire_1_glow.png same size 128x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_spire_1.png` and `crystal_spire_1_glow.png` in that folder, then add `--install`.

### `crystal_spire_2.png`  ·  env.crystal.spire_2

| Field | Value |
|---|---|
| Asset ID | env.crystal.spire_2 |
| Asset name | env.crystal.spire_2 |
| Batch | F |
| Priority | B |
| Expected filename | crystal_spire_2.png |
| Glow filename | crystal_spire_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 192 |
| Frame width | 128 |
| Frame height | 192 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 184] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_spire_2_glow.png, same size 128x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.crystal.spire_2 — violet crystal spire cluster with glow, 128x192 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x192 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask crystal_spire_2_glow.png same size 128x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_spire_2.png` and `crystal_spire_2_glow.png` in that folder, then add `--install`.

### `crystal_spire_3.png`  ·  env.crystal.spire_3

| Field | Value |
|---|---|
| Asset ID | env.crystal.spire_3 |
| Asset name | env.crystal.spire_3 |
| Batch | F |
| Priority | B |
| Expected filename | crystal_spire_3.png |
| Glow filename | crystal_spire_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 128 |
| Height | 192 |
| Frame width | 128 |
| Frame height | 192 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [64, 184] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_spire_3_glow.png, same size 128x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.crystal.spire_3 — violet crystal spire cluster with glow, 128x192 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x192 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask crystal_spire_3_glow.png same size 128x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_spire_3.png` and `crystal_spire_3_glow.png` in that folder, then add `--install`.

### `crystal_cliff_1.png`  ·  env.crystal.cliff_1

| Field | Value |
|---|---|
| Asset ID | env.crystal.cliff_1 |
| Asset name | env.crystal.cliff_1 |
| Batch | F |
| Priority | B |
| Expected filename | crystal_cliff_1.png |
| Glow filename | crystal_cliff_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 192 |
| Frame width | 256 |
| Frame height | 192 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 184] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_cliff_1_glow.png, same size 256x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.crystal.cliff_1 — layered cliff face section with visible thickness and ledge, 256x192 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x192 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask crystal_cliff_1_glow.png same size 256x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_cliff_1.png` and `crystal_cliff_1_glow.png` in that folder, then add `--install`.

### `crystal_cliff_2.png`  ·  env.crystal.cliff_2

| Field | Value |
|---|---|
| Asset ID | env.crystal.cliff_2 |
| Asset name | env.crystal.cliff_2 |
| Batch | F |
| Priority | B |
| Expected filename | crystal_cliff_2.png |
| Glow filename | crystal_cliff_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 192 |
| Frame width | 256 |
| Frame height | 192 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 184] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_cliff_2_glow.png, same size 256x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | violet #B83BF0 + cyan #37D6F5 on stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.crystal.cliff_2 — layered cliff face section with visible thickness and ledge, 256x192 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x192 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 161-192 (pivot y 184 +-12% of 192), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask crystal_cliff_2_glow.png same size 256x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_cliff_2.png` and `crystal_cliff_2_glow.png` in that folder, then add `--install`.

### `cave_l1_kit.png`  ·  env.cave.l1_kit

| Field | Value |
|---|---|
| Asset ID | env.cave.l1_kit |
| Asset name | env.cave.l1_kit |
| Batch | F |
| Priority | B |
| Expected filename | cave_l1_kit.png |
| Glow filename | cave_l1_kit_glow.png |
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
| Glow mask requirements | required: cave_l1_kit_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | L-1 crystal |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.cave.l1_kit: cave decor for layer L-1 crystal: one compact cluster of that layer's props inside a single cell, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask cave_l1_kit_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cave_l1_kit.png` and `cave_l1_kit_glow.png` in that folder, then add `--install`.

### `cave_l2_kit.png`  ·  env.cave.l2_kit

| Field | Value |
|---|---|
| Asset ID | env.cave.l2_kit |
| Asset name | env.cave.l2_kit |
| Batch | F |
| Priority | B |
| Expected filename | cave_l2_kit.png |
| Glow filename | cave_l2_kit_glow.png |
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
| Glow mask requirements | required: cave_l2_kit_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | L-2 roots |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.cave.l2_kit: cave decor for layer L-2 roots: one compact cluster of that layer's props inside a single cell, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask cave_l2_kit_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cave_l2_kit.png` and `cave_l2_kit_glow.png` in that folder, then add `--install`.

### `cave_l3_kit.png`  ·  env.cave.l3_kit

| Field | Value |
|---|---|
| Asset ID | env.cave.l3_kit |
| Asset name | env.cave.l3_kit |
| Batch | F |
| Priority | B |
| Expected filename | cave_l3_kit.png |
| Glow filename | cave_l3_kit_glow.png |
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
| Glow mask requirements | required: cave_l3_kit_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | L-3 lake mist flora |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.cave.l3_kit: cave decor for layer L-3 lake mist flora: one compact cluster of that layer's props inside a single cell, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask cave_l3_kit_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cave_l3_kit.png` and `cave_l3_kit_glow.png` in that folder, then add `--install`.

### `cave_l4_kit.png`  ·  env.cave.l4_kit

| Field | Value |
|---|---|
| Asset ID | env.cave.l4_kit |
| Asset name | env.cave.l4_kit |
| Batch | F |
| Priority | B |
| Expected filename | cave_l4_kit.png |
| Glow filename | cave_l4_kit_glow.png |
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
| Glow mask requirements | required: cave_l4_kit_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | L-4 thermal vents |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.cave.l4_kit: cave decor for layer L-4 thermal vents: one compact cluster of that layer's props inside a single cell, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask cave_l4_kit_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cave_l4_kit.png` and `cave_l4_kit_glow.png` in that folder, then add `--install`.

### `cave_l5_kit.png`  ·  env.cave.l5_kit

| Field | Value |
|---|---|
| Asset ID | env.cave.l5_kit |
| Asset name | env.cave.l5_kit |
| Batch | F |
| Priority | B |
| Expected filename | cave_l5_kit.png |
| Glow filename | cave_l5_kit_glow.png |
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
| Glow mask requirements | required: cave_l5_kit_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | layer colours (Art Bible 6): L-1 cyan, L-2 organic, L-3 teal mist, L-4 volcanic, L-5 violet tech; base #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | L-5 ancient machinery |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
env.cave.l5_kit: cave decor for layer L-5 ancient machinery: one compact cluster of that layer's props inside a single cell, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask cave_l5_kit_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cave_l5_kit.png` and `cave_l5_kit_glow.png` in that folder, then add `--install`.

