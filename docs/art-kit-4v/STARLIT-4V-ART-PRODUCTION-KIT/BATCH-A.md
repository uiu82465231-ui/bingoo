# Batch A: Player and Lumen sheets

- Slots: **3** (art files 3 + glow masks 3 = 6 PNG files to deliver)
- Individual frames / images to paint: 118
- Read by the game today: **2 of 3** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- Priority batch. `player.explorer` and `companion.lumen` are read by the game today; `player.explorer_back` is **not wired**.
- Every cell of a sheet must be exactly the frame size. Draw the same character with the same proportions in every frame. The importer checks the lowest opaque pixel of every frame against the pivot y (explorer y 92, so about 81-96; Lumen y 70, so about 58-81 including its tail wisp) and the horizontal centre against the pivot x (48).
- Explorer: no weapon in hand (the game attaches the equipped weapon). `melee`, `cut`, `harvest`, `mount` rows are new states with no 4D equivalent. `cut` and `harvest` are played when the matching tool family is active. **No code plays `melee` or `mount` today** (nothing selects those states), yet the importer still requires every listed frame of them to be painted (10 frames that will not be seen until code uses them).
- Visual size: the sheet is drawn at 0.0149 m per pixel (explorer) and 0.0084 m per pixel (Lumen). A 96-px frame is therefore about 1.43 m (explorer) and 0.81 m (Lumen) tall; keep the character inside the frame with a transparent margin.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `explorer_sheet.png` | `explorer_sheet_glow.png` | 576x1344 | `player.explorer` | WIRED |
| `explorer_back_sheet.png` | `explorer_back_sheet_glow.png` | 576x192 | `player.explorer_back` | NOT WIRED |
| `lumen_sheet.png` | `lumen_sheet_glow.png` | 384x1152 | `companion.lumen` | WIRED |

## Slot specifications

### `explorer_sheet.png`  ·  player.explorer

| Field | Value |
|---|---|
| Asset ID | player.explorer |
| Asset name | Explorer (side view, all states) |
| Batch | A |
| Priority | A |
| Expected filename | explorer_sheet.png |
| Glow filename | explorer_sheet_glow.png |
| Target directory | assets/sprites/animations_4v |
| Width | 576 |
| Height | 1344 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 6 |
| Grid rows | 14 |
| Frame count | 65 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | idle(4), walk(6), dash(4), shoot(4), melee(6), mine(6), cut(6), harvest(6), swim(6), climb(6), mount(4), hit(2), down(2), revive(3) |
| Pivot | [48, 92] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 80-96 (pivot y 92 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | 0.0149 m per source pixel |
| World size of one frame | frame = 1.43 m x 1.43 m in the world |
| Existing fallback | res://assets/sprites/animations_4d/explorer/{state}_{n:02d}.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: explorer_sheet_glow.png, same size 576x1344, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | global palette (MASTER-ART-SPEC section 2); outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** row 1 (y 0-95) idle: frames 1-4 in columns 1-4, left to right; columns 5-6 EMPTY (fully transparent) | row 2 (y 96-191) walk: frames 1-6 in columns 1-6, left to right | row 3 (y 192-287) dash: frames 1-4 in columns 1-4, left to right; columns 5-6 EMPTY (fully transparent) | row 4 (y 288-383) shoot: frames 1-4 in columns 1-4, left to right; columns 5-6 EMPTY (fully transparent) | row 5 (y 384-479) melee: frames 1-6 in columns 1-6, left to right | row 6 (y 480-575) mine: frames 1-6 in columns 1-6, left to right | row 7 (y 576-671) cut: frames 1-6 in columns 1-6, left to right | row 8 (y 672-767) harvest: frames 1-6 in columns 1-6, left to right | row 9 (y 768-863) swim: frames 1-6 in columns 1-6, left to right | row 10 (y 864-959) climb: frames 1-6 in columns 1-6, left to right | row 11 (y 960-1055) mount: frames 1-4 in columns 1-4, left to right; columns 5-6 EMPTY (fully transparent) | row 12 (y 1056-1151) hit: frames 1-2 in columns 1-2, left to right; columns 3-6 EMPTY (fully transparent) | row 13 (y 1152-1247) down: frames 1-2 in columns 1-2, left to right; columns 3-6 EMPTY (fully transparent) | row 14 (y 1248-1343) revive: frames 1-3 in columns 1-3, left to right; columns 4-6 EMPTY (fully transparent)

**Prompt (paste as is):**

```
Explorer (side view, all states) — compact astronaut explorer: white / light-grey suit, dark reflective helmet visor, utility backpack, mechanical gloves and boots, subtle cyan tech accents; faces RIGHT (the game mirrors it); same proportions in every frame; no weapon in hand (the game attaches the equipped weapon) — sprite sheet, 6 columns x 14 rows, 96x96 px per frame, rows: idle (4 frames), walk (6 frames), dash (4 frames), shoot (4 frames), melee (6 frames), mine (6 frames), cut (6 frames), harvest (6 frames), swim (6 frames), climb (6 frames), mount (4 frames), hit (2 frames), down (2 frames), revive (3 frames). Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 576x1344 px (sheet 6 cols x 14 rows of 96x96); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 80-96 (pivot y 92 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask explorer_sheet_glow.png same size 576x1344; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `explorer_sheet.png` and `explorer_sheet_glow.png` in that folder, then add `--install`.

### `explorer_back_sheet.png`  ·  player.explorer_back

| Field | Value |
|---|---|
| Asset ID | player.explorer_back |
| Asset name | Explorer (back view, walk + idle) |
| Batch | A |
| Priority | A |
| Expected filename | explorer_back_sheet.png |
| Glow filename | explorer_back_sheet_glow.png |
| Target directory | assets/sprites/animations_4v |
| Width | 576 |
| Height | 192 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 6 |
| Grid rows | 2 |
| Frame count | 10 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | idle(4), walk(6) |
| Pivot | [48, 92] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 80-96 (pivot y 92 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | 0.0149 m per source pixel |
| World size of one frame | frame = 1.43 m x 1.43 m in the world |
| Existing fallback | none (current in-game decor stays until delivery) |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: explorer_back_sheet_glow.png, same size 576x192, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | global palette (MASTER-ART-SPEC section 2); outline #0C1021 |
| Runtime consumer | NOT WIRED |
| Current status | PENDING ART |

**Frame order:** row 1 (y 0-95) idle: frames 1-4 in columns 1-4, left to right; columns 5-6 EMPTY (fully transparent) | row 2 (y 96-191) walk: frames 1-6 in columns 1-6, left to right

**Prompt (paste as is):**

```
Explorer (back view, walk + idle) — same explorer seen from behind (walking away from the camera, up the screen): backpack visible — sprite sheet, 6 columns x 2 rows, 96x96 px per frame, rows: idle (4 frames), walk (6 frames). Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 576x192 px (sheet 6 cols x 2 rows of 96x96); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 80-96 (pivot y 92 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask explorer_back_sheet_glow.png same size 576x192; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `explorer_back_sheet.png` and `explorer_back_sheet_glow.png` in that folder, then add `--install`.

### `lumen_sheet.png`  ·  companion.lumen

| Field | Value |
|---|---|
| Asset ID | companion.lumen |
| Asset name | Lumen |
| Batch | A |
| Priority | A |
| Expected filename | lumen_sheet.png |
| Glow filename | lumen_sheet_glow.png |
| Target directory | assets/sprites/animations_4v |
| Width | 384 |
| Height | 1152 |
| Frame width | 96 |
| Frame height | 96 |
| Grid columns | 4 |
| Grid rows | 12 |
| Frame count | 43 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | idle(4), follow(4), curious(4), discovery(4), happy(4), alert(4), work(4), skill(4), rest(4), hit(2), critical(2), recovery(3) |
| Pivot | [48, 70] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 58-82 (pivot y 70 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96) |
| World scale | 0.0084 m per source pixel |
| World size of one frame | frame = 0.81 m x 0.81 m in the world |
| Existing fallback | res://assets/sprites/animations_4d/lumen/{state}_{n:02d}.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: lumen_sheet_glow.png, same size 384x1152, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | global palette (MASTER-ART-SPEC section 2); outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** row 1 (y 0-95) idle: frames 1-4 in columns 1-4, left to right | row 2 (y 96-191) follow: frames 1-4 in columns 1-4, left to right | row 3 (y 192-287) curious: frames 1-4 in columns 1-4, left to right | row 4 (y 288-383) discovery: frames 1-4 in columns 1-4, left to right | row 5 (y 384-479) happy: frames 1-4 in columns 1-4, left to right | row 6 (y 480-575) alert: frames 1-4 in columns 1-4, left to right | row 7 (y 576-671) work: frames 1-4 in columns 1-4, left to right | row 8 (y 672-767) skill: frames 1-4 in columns 1-4, left to right | row 9 (y 768-863) rest: frames 1-4 in columns 1-4, left to right | row 10 (y 864-959) hit: frames 1-2 in columns 1-2, left to right; columns 3-4 EMPTY (fully transparent) | row 11 (y 960-1055) critical: frames 1-2 in columns 1-2, left to right; columns 3-4 EMPTY (fully transparent) | row 12 (y 1056-1151) recovery: frames 1-3 in columns 1-3, left to right; columns 4-4 EMPTY (fully transparent)

**Prompt (paste as is):**

```
Lumen — small floating bioluminescent alien companion, mint / cyan glow, large expressive dark eyes, two leaf-like ears, soft tail wisp, friendly round silhouette — sprite sheet, 4 columns x 12 rows, 96x96 px per frame, rows: idle (4 frames), follow (4 frames), curious (4 frames), discovery (4 frames), happy (4 frames), alert (4 frames), work (4 frames), skill (4 frames), rest (4 frames), hit (2 frames), critical (2 frames), recovery (3 frames). Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x1152 px (sheet 4 cols x 12 rows of 96x96); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 58-82 (pivot y 70 +-12% of 96), horizontal centre of the opaque pixels x in 29-67 (pivot x 48 +-20% of 96); glow mask lumen_sheet_glow.png same size 384x1152; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `lumen_sheet.png` and `lumen_sheet_glow.png` in that folder, then add `--install`.

