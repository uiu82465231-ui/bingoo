# Batch I: UI icons and VFX

- Slots: **12** (art files 12 + glow masks 12 = 24 PNG files to deliver)
- Individual frames / images to paint: 12
- Read by the game today: **0 of 12** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- **None of these 12 slots is read by the game yet.**
- UI icons (8, 48x48, listed order assumed): health, food, water, energy, oxygen, companion, objective, beacon. 1-px navy #0C1021 outline; readable at 32-48 px on the HUD.
- SPEC CONFLICT: the manifest text for `vfx.1`..`vfx.4` says 'one-shot sheet ... (6 frames in a row)' but each slot is a single 64x64 cell, and the filenames are the bare `1.png`..`4.png`. Interim instruction used in this kit: one static 64x64 particle burst per file (ore sparks, wood chips, plant bits, bubbles, in that listed order). The owner may redefine the slots as 6-frame strips (384x64) and rename the files before painting.
- The ui and vfx classes are not pivot-checked by the importer.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `icon_1.png` | `icon_1_glow.png` | 48x48 | `ui.icon_1` | NOT WIRED |
| `icon_2.png` | `icon_2_glow.png` | 48x48 | `ui.icon_2` | NOT WIRED |
| `icon_3.png` | `icon_3_glow.png` | 48x48 | `ui.icon_3` | NOT WIRED |
| `icon_4.png` | `icon_4_glow.png` | 48x48 | `ui.icon_4` | NOT WIRED |
| `icon_5.png` | `icon_5_glow.png` | 48x48 | `ui.icon_5` | NOT WIRED |
| `icon_6.png` | `icon_6_glow.png` | 48x48 | `ui.icon_6` | NOT WIRED |
| `icon_7.png` | `icon_7_glow.png` | 48x48 | `ui.icon_7` | NOT WIRED |
| `icon_8.png` | `icon_8_glow.png` | 48x48 | `ui.icon_8` | NOT WIRED |
| `1.png` | `1_glow.png` | 64x64 | `vfx.1` | NOT WIRED |
| `2.png` | `2_glow.png` | 64x64 | `vfx.2` | NOT WIRED |
| `3.png` | `3_glow.png` | 64x64 | `vfx.3` | NOT WIRED |
| `4.png` | `4_glow.png` | 64x64 | `vfx.4` | NOT WIRED |

## Slot specifications

### `icon_1.png`  ·  ui.icon_1

| Field | Value |
|---|---|
| Asset ID | ui.icon_1 |
| Asset name | ui.icon_1 |
| Batch | I |
| Priority | C |
| Expected filename | icon_1.png |
| Glow filename | icon_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_1_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | health |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_1: HUD icon (health), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_1_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_1.png` and `icon_1_glow.png` in that folder, then add `--install`.

### `icon_2.png`  ·  ui.icon_2

| Field | Value |
|---|---|
| Asset ID | ui.icon_2 |
| Asset name | ui.icon_2 |
| Batch | I |
| Priority | C |
| Expected filename | icon_2.png |
| Glow filename | icon_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_2_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | food |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_2: HUD icon (food), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_2_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_2.png` and `icon_2_glow.png` in that folder, then add `--install`.

### `icon_3.png`  ·  ui.icon_3

| Field | Value |
|---|---|
| Asset ID | ui.icon_3 |
| Asset name | ui.icon_3 |
| Batch | I |
| Priority | C |
| Expected filename | icon_3.png |
| Glow filename | icon_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_3_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | water |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_3: HUD icon (water), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_3_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_3.png` and `icon_3_glow.png` in that folder, then add `--install`.

### `icon_4.png`  ·  ui.icon_4

| Field | Value |
|---|---|
| Asset ID | ui.icon_4 |
| Asset name | ui.icon_4 |
| Batch | I |
| Priority | C |
| Expected filename | icon_4.png |
| Glow filename | icon_4_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_4_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | energy |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_4: HUD icon (energy), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_4_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_4.png` and `icon_4_glow.png` in that folder, then add `--install`.

### `icon_5.png`  ·  ui.icon_5

| Field | Value |
|---|---|
| Asset ID | ui.icon_5 |
| Asset name | ui.icon_5 |
| Batch | I |
| Priority | C |
| Expected filename | icon_5.png |
| Glow filename | icon_5_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_5_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | oxygen |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_5: HUD icon (oxygen), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_5_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_5.png` and `icon_5_glow.png` in that folder, then add `--install`.

### `icon_6.png`  ·  ui.icon_6

| Field | Value |
|---|---|
| Asset ID | ui.icon_6 |
| Asset name | ui.icon_6 |
| Batch | I |
| Priority | C |
| Expected filename | icon_6.png |
| Glow filename | icon_6_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_6_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | companion |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_6: HUD icon (companion), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_6_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_6.png` and `icon_6_glow.png` in that folder, then add `--install`.

### `icon_7.png`  ·  ui.icon_7

| Field | Value |
|---|---|
| Asset ID | ui.icon_7 |
| Asset name | ui.icon_7 |
| Batch | I |
| Priority | C |
| Expected filename | icon_7.png |
| Glow filename | icon_7_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_7_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | objective |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_7: HUD icon (objective), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_7_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_7.png` and `icon_7_glow.png` in that folder, then add `--install`.

### `icon_8.png`  ·  ui.icon_8

| Field | Value |
|---|---|
| Asset ID | ui.icon_8 |
| Asset name | ui.icon_8 |
| Batch | I |
| Priority | C |
| Expected filename | icon_8.png |
| Glow filename | icon_8_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 48 |
| Height | 48 |
| Frame width | 48 |
| Frame height | 48 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [24, 24] |
| Pivot rule | pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: icon_8_glow.png, same size 48x48, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | beacon |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ui.icon_8: HUD icon (beacon), 1-px navy outline, readable at 32-48 px, 48x48 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 48x48 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 24, y 24) inside the cell; the importer does not check it for this class; glow mask icon_8_glow.png same size 48x48; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `icon_8.png` and `icon_8_glow.png` in that folder, then add `--install`.

### `1.png`  ·  vfx.1

| Field | Value |
|---|---|
| Asset ID | vfx.1 |
| Asset name | vfx.1 |
| Batch | I |
| Priority | C |
| Expected filename | 1.png |
| Glow filename | 1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 64 |
| Height | 64 |
| Frame width | 64 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [32, 32] |
| Pivot rule | pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: 1_glow.png, same size 64x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | ore sparks |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
vfx.1: static VFX particle burst (ore sparks), one single frame, not a sheet, 64x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 64x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class; glow mask 1_glow.png same size 64x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `1.png` and `1_glow.png` in that folder, then add `--install`.

### `2.png`  ·  vfx.2

| Field | Value |
|---|---|
| Asset ID | vfx.2 |
| Asset name | vfx.2 |
| Batch | I |
| Priority | C |
| Expected filename | 2.png |
| Glow filename | 2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 64 |
| Height | 64 |
| Frame width | 64 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [32, 32] |
| Pivot rule | pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: 2_glow.png, same size 64x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | wood chips |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
vfx.2: static VFX particle burst (wood chips), one single frame, not a sheet, 64x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 64x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class; glow mask 2_glow.png same size 64x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `2.png` and `2_glow.png` in that folder, then add `--install`.

### `3.png`  ·  vfx.3

| Field | Value |
|---|---|
| Asset ID | vfx.3 |
| Asset name | vfx.3 |
| Batch | I |
| Priority | C |
| Expected filename | 3.png |
| Glow filename | 3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 64 |
| Height | 64 |
| Frame width | 64 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [32, 32] |
| Pivot rule | pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: 3_glow.png, same size 64x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | plant bits |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
vfx.3: static VFX particle burst (plant bits), one single frame, not a sheet, 64x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 64x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class; glow mask 3_glow.png same size 64x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `3.png` and `3_glow.png` in that folder, then add `--install`.

### `4.png`  ·  vfx.4

| Field | Value |
|---|---|
| Asset ID | vfx.4 |
| Asset name | vfx.4 |
| Batch | I |
| Priority | C |
| Expected filename | 4.png |
| Glow filename | 4_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 64 |
| Height | 64 |
| Frame width | 64 |
| Frame height | 64 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [32, 32] |
| Pivot rule | pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: 4_glow.png, same size 64x64, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | outline #0C1021; amber = safety / warning, mint-cyan #5CF2D6 = resources / discovery (Art Bible 3) |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | bubbles |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
vfx.4: static VFX particle burst (bubbles), one single frame, not a sheet, 64x64 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 64x64 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 32, y 32) inside the cell; the importer does not check it for this class; glow mask 4_glow.png same size 64x64; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `4.png` and `4_glow.png` in that folder, then add `--install`.

