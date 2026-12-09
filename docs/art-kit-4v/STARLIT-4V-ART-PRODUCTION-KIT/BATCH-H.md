# Batch H: Ship rooms and industrial machines

- Slots: **10** (art files 10 + glow masks 10 = 20 PNG files to deliver)
- Individual frames / images to paint: 10
- Read by the game today: **0 of 10** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- **None of these 10 slots is read by the game yet.**
- Ship rooms (4, 256x256, listed order assumed): workshop, cargo, clone bay, cockpit. Cutaway tile: weathered hull, panels, pipes, warm amber light.
- Industrial machines (6, 128x128, listed order assumed): processor, furnace, reactor, battery, conveyor, inserter. Include a status light (the game animates status separately).

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `room_1.png` | `room_1_glow.png` | 256x256 | `ship.room_1` | NOT WIRED |
| `room_2.png` | `room_2_glow.png` | 256x256 | `ship.room_2` | NOT WIRED |
| `room_3.png` | `room_3_glow.png` | 256x256 | `ship.room_3` | NOT WIRED |
| `room_4.png` | `room_4_glow.png` | 256x256 | `ship.room_4` | NOT WIRED |
| `machine_1.png` | `machine_1_glow.png` | 128x128 | `industry.machine_1` | NOT WIRED |
| `machine_2.png` | `machine_2_glow.png` | 128x128 | `industry.machine_2` | NOT WIRED |
| `machine_3.png` | `machine_3_glow.png` | 128x128 | `industry.machine_3` | NOT WIRED |
| `machine_4.png` | `machine_4_glow.png` | 128x128 | `industry.machine_4` | NOT WIRED |
| `machine_5.png` | `machine_5_glow.png` | 128x128 | `industry.machine_5` | NOT WIRED |
| `machine_6.png` | `machine_6_glow.png` | 128x128 | `industry.machine_6` | NOT WIRED |

## Slot specifications

### `room_1.png`  ·  ship.room_1

| Field | Value |
|---|---|
| Asset ID | ship.room_1 |
| Asset name | ship.room_1 |
| Batch | H |
| Priority | C |
| Expected filename | room_1.png |
| Glow filename | room_1_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 256 |
| Frame width | 256 |
| Frame height | 256 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 240] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: room_1_glow.png, same size 256x256, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | amber #FF9B3D #FFD07B #D96828 light on navy #141B2D #1D2742 hull; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | workshop |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ship.room_1: ship cutaway room tile (workshop): weathered hull, panels, pipes, warm amber light, 256x256 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x256 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask room_1_glow.png same size 256x256; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `room_1.png` and `room_1_glow.png` in that folder, then add `--install`.

### `room_2.png`  ·  ship.room_2

| Field | Value |
|---|---|
| Asset ID | ship.room_2 |
| Asset name | ship.room_2 |
| Batch | H |
| Priority | C |
| Expected filename | room_2.png |
| Glow filename | room_2_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 256 |
| Frame width | 256 |
| Frame height | 256 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 240] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: room_2_glow.png, same size 256x256, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | amber #FF9B3D #FFD07B #D96828 light on navy #141B2D #1D2742 hull; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | cargo |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ship.room_2: ship cutaway room tile (cargo): weathered hull, panels, pipes, warm amber light, 256x256 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x256 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask room_2_glow.png same size 256x256; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `room_2.png` and `room_2_glow.png` in that folder, then add `--install`.

### `room_3.png`  ·  ship.room_3

| Field | Value |
|---|---|
| Asset ID | ship.room_3 |
| Asset name | ship.room_3 |
| Batch | H |
| Priority | C |
| Expected filename | room_3.png |
| Glow filename | room_3_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 256 |
| Frame width | 256 |
| Frame height | 256 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 240] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: room_3_glow.png, same size 256x256, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | amber #FF9B3D #FFD07B #D96828 light on navy #141B2D #1D2742 hull; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | clone bay |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ship.room_3: ship cutaway room tile (clone bay): weathered hull, panels, pipes, warm amber light, 256x256 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x256 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask room_3_glow.png same size 256x256; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `room_3.png` and `room_3_glow.png` in that folder, then add `--install`.

### `room_4.png`  ·  ship.room_4

| Field | Value |
|---|---|
| Asset ID | ship.room_4 |
| Asset name | ship.room_4 |
| Batch | H |
| Priority | C |
| Expected filename | room_4.png |
| Glow filename | room_4_glow.png |
| Target directory | assets/sprites/env_4v |
| Width | 256 |
| Height | 256 |
| Frame width | 256 |
| Frame height | 256 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | static (no animation) |
| Pivot | [128, 240] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256) |
| World scale | UNSPECIFIED (manifest has no pixel_size; no code consumes this slot yet) |
| World size of one frame |  |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: room_4_glow.png, same size 256x256, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | amber #FF9B3D #FFD07B #D96828 light on navy #141B2D #1D2742 hull; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | cockpit |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
ship.room_4: ship cutaway room tile (cockpit): weathered hull, panels, pipes, warm amber light, 256x256 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 256x256 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 209-256 (pivot y 240 +-12% of 256), horizontal centre of the opaque pixels x in 77-179 (pivot x 128 +-20% of 256); glow mask room_4_glow.png same size 256x256; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `room_4.png` and `room_4_glow.png` in that folder, then add `--install`.

### `machine_1.png`  ·  industry.machine_1

| Field | Value |
|---|---|
| Asset ID | industry.machine_1 |
| Asset name | industry.machine_1 |
| Batch | H |
| Priority | C |
| Expected filename | machine_1.png |
| Glow filename | machine_1_glow.png |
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
| Glow mask requirements | required: machine_1_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | processor |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_1: factory machine sprite (processor) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_1_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_1.png` and `machine_1_glow.png` in that folder, then add `--install`.

### `machine_2.png`  ·  industry.machine_2

| Field | Value |
|---|---|
| Asset ID | industry.machine_2 |
| Asset name | industry.machine_2 |
| Batch | H |
| Priority | C |
| Expected filename | machine_2.png |
| Glow filename | machine_2_glow.png |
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
| Glow mask requirements | required: machine_2_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | furnace |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_2: factory machine sprite (furnace) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_2_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_2.png` and `machine_2_glow.png` in that folder, then add `--install`.

### `machine_3.png`  ·  industry.machine_3

| Field | Value |
|---|---|
| Asset ID | industry.machine_3 |
| Asset name | industry.machine_3 |
| Batch | H |
| Priority | C |
| Expected filename | machine_3.png |
| Glow filename | machine_3_glow.png |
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
| Glow mask requirements | required: machine_3_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | reactor |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_3: factory machine sprite (reactor) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_3_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_3.png` and `machine_3_glow.png` in that folder, then add `--install`.

### `machine_4.png`  ·  industry.machine_4

| Field | Value |
|---|---|
| Asset ID | industry.machine_4 |
| Asset name | industry.machine_4 |
| Batch | H |
| Priority | C |
| Expected filename | machine_4.png |
| Glow filename | machine_4_glow.png |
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
| Glow mask requirements | required: machine_4_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | battery |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_4: factory machine sprite (battery) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_4_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_4.png` and `machine_4_glow.png` in that folder, then add `--install`.

### `machine_5.png`  ·  industry.machine_5

| Field | Value |
|---|---|
| Asset ID | industry.machine_5 |
| Asset name | industry.machine_5 |
| Batch | H |
| Priority | C |
| Expected filename | machine_5.png |
| Glow filename | machine_5_glow.png |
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
| Glow mask requirements | required: machine_5_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | conveyor |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_5: factory machine sprite (conveyor) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_5_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_5.png` and `machine_5_glow.png` in that folder, then add `--install`.

### `machine_6.png`  ·  industry.machine_6

| Field | Value |
|---|---|
| Asset ID | industry.machine_6 |
| Asset name | industry.machine_6 |
| Batch | H |
| Priority | C |
| Expected filename | machine_6.png |
| Glow filename | machine_6_glow.png |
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
| Glow mask requirements | required: machine_6_glow.png, same size 128x128, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | stone #4B3A33 #5F5A64 machinery + warm safety amber #FF9B3D status light; outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |
| Subject (ASSUMED from the order of the manifest's list; owner to confirm) | inserter |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
industry.machine_6: factory machine sprite (inserter) with a status light, 128x128 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 128x128 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 105-128 (pivot y 120 +-12% of 128), horizontal centre of the opaque pixels x in 38-90 (pivot x 64 +-20% of 128); glow mask machine_6_glow.png same size 128x128; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `machine_6.png` and `machine_6_glow.png` in that folder, then add `--install`.

