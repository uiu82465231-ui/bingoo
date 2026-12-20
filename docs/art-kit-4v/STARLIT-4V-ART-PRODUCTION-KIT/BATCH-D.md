# Batch D: Planet Guardians (3 x 6 poses)

- Slots: **18** (art files 18 + glow masks 18 = 36 PNG files to deliver)
- Individual frames / images to paint: 18
- Read by the game today: **18 of 18** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- Priority batch (wired). A Guardian uses delivered art **only when all 6 poses exist**; deliver a whole Guardian (6 files + 6 glow masks) at a time.
- All six poses of one Guardian must share one scale and one ground contact: the game draws them at 0.0082 m/px (Vespara, Kryolith) or 0.0093 m/px (Neravoss) with the pivot (192, 360).
- Do not change the meaning of poses: `telegraph` is the warning pose shown for the attack windup (0.9-1.05 s in game), `enraged` is shown in the ENRAGED boss state, `defeated` is the down pose. Telegraph shapes, timing, hitboxes and rewards are code and are not affected by the art.
- Neravoss is underwater: a long body, readable head and tail.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `guardian_vespara_idle_01.png` | `guardian_vespara_idle_01_glow.png` | 384x384 | `guardian.vespara.idle_01` | WIRED (all 6 poses of that Guardian) |
| `guardian_vespara_idle_02.png` | `guardian_vespara_idle_02_glow.png` | 384x384 | `guardian.vespara.idle_02` | WIRED (all 6 poses of that Guardian) |
| `guardian_vespara_telegraph.png` | `guardian_vespara_telegraph_glow.png` | 384x384 | `guardian.vespara.telegraph` | WIRED (all 6 poses of that Guardian) |
| `guardian_vespara_attack.png` | `guardian_vespara_attack_glow.png` | 384x384 | `guardian.vespara.attack` | WIRED (all 6 poses of that Guardian) |
| `guardian_vespara_enraged.png` | `guardian_vespara_enraged_glow.png` | 384x384 | `guardian.vespara.enraged` | WIRED (all 6 poses of that Guardian) |
| `guardian_vespara_defeated.png` | `guardian_vespara_defeated_glow.png` | 384x384 | `guardian.vespara.defeated` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_idle_01.png` | `guardian_kryolith_idle_01_glow.png` | 384x384 | `guardian.kryolith.idle_01` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_idle_02.png` | `guardian_kryolith_idle_02_glow.png` | 384x384 | `guardian.kryolith.idle_02` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_telegraph.png` | `guardian_kryolith_telegraph_glow.png` | 384x384 | `guardian.kryolith.telegraph` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_attack.png` | `guardian_kryolith_attack_glow.png` | 384x384 | `guardian.kryolith.attack` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_enraged.png` | `guardian_kryolith_enraged_glow.png` | 384x384 | `guardian.kryolith.enraged` | WIRED (all 6 poses of that Guardian) |
| `guardian_kryolith_defeated.png` | `guardian_kryolith_defeated_glow.png` | 384x384 | `guardian.kryolith.defeated` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_idle_01.png` | `guardian_neravoss_idle_01_glow.png` | 384x384 | `guardian.neravoss.idle_01` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_idle_02.png` | `guardian_neravoss_idle_02_glow.png` | 384x384 | `guardian.neravoss.idle_02` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_telegraph.png` | `guardian_neravoss_telegraph_glow.png` | 384x384 | `guardian.neravoss.telegraph` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_attack.png` | `guardian_neravoss_attack_glow.png` | 384x384 | `guardian.neravoss.attack` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_enraged.png` | `guardian_neravoss_enraged_glow.png` | 384x384 | `guardian.neravoss.enraged` | WIRED (all 6 poses of that Guardian) |
| `guardian_neravoss_defeated.png` | `guardian_neravoss_defeated_glow.png` | 384x384 | `guardian.neravoss.defeated` | WIRED (all 6 poses of that Guardian) |

## Slot specifications

### `guardian_vespara_idle_01.png`  ·  guardian.vespara.idle_01

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.idle_01 |
| Asset name | Guardian Vespara: idle_01 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_idle_01.png |
| Glow filename | guardian_vespara_idle_01_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_01 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_idle_01.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_idle_01_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: idle_01 — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: idle 01, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_idle_01_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_idle_01.png` and `guardian_vespara_idle_01_glow.png` in that folder, then add `--install`.

### `guardian_vespara_idle_02.png`  ·  guardian.vespara.idle_02

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.idle_02 |
| Asset name | Guardian Vespara: idle_02 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_idle_02.png |
| Glow filename | guardian_vespara_idle_02_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_02 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_idle_02.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_idle_02_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: idle_02 — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: idle 02, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_idle_02_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_idle_02.png` and `guardian_vespara_idle_02_glow.png` in that folder, then add `--install`.

### `guardian_vespara_telegraph.png`  ·  guardian.vespara.telegraph

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.telegraph |
| Asset name | Guardian Vespara: telegraph |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_telegraph.png |
| Glow filename | guardian_vespara_telegraph_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | telegraph |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_telegraph.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_telegraph_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: telegraph — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: telegraph, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_telegraph_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_telegraph.png` and `guardian_vespara_telegraph_glow.png` in that folder, then add `--install`.

### `guardian_vespara_attack.png`  ·  guardian.vespara.attack

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.attack |
| Asset name | Guardian Vespara: attack |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_attack.png |
| Glow filename | guardian_vespara_attack_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | attack |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_attack.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_attack_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: attack — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: attack, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_attack_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_attack.png` and `guardian_vespara_attack_glow.png` in that folder, then add `--install`.

### `guardian_vespara_enraged.png`  ·  guardian.vespara.enraged

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.enraged |
| Asset name | Guardian Vespara: enraged |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_enraged.png |
| Glow filename | guardian_vespara_enraged_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | enraged |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_enraged.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_enraged_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: enraged — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: enraged, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_enraged_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_enraged.png` and `guardian_vespara_enraged_glow.png` in that folder, then add `--install`.

### `guardian_vespara_defeated.png`  ·  guardian.vespara.defeated

| Field | Value |
|---|---|
| Asset ID | guardian.vespara.defeated |
| Asset name | Guardian Vespara: defeated |
| Batch | D |
| Priority | A |
| Expected filename | guardian_vespara_defeated.png |
| Glow filename | guardian_vespara_defeated_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | defeated |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_vespara_defeated.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_vespara_defeated_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | danger #B83BF0 #E84393 #4A1859 (magenta / crimson / violet) on dark chitin; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Vespara: defeated — massive alien insect queen, segmented dark chitin, magenta crystalline markings, large abdomen, armoured claws, organic membranes, crimson / violet energy; pose: defeated, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_vespara_defeated_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_vespara_defeated.png` and `guardian_vespara_defeated_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_idle_01.png`  ·  guardian.kryolith.idle_01

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.idle_01 |
| Asset name | Guardian Kryolith: idle_01 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_idle_01.png |
| Glow filename | guardian_kryolith_idle_01_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_01 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_idle_01.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_idle_01_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: idle_01 — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: idle 01, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_idle_01_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_idle_01.png` and `guardian_kryolith_idle_01_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_idle_02.png`  ·  guardian.kryolith.idle_02

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.idle_02 |
| Asset name | Guardian Kryolith: idle_02 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_idle_02.png |
| Glow filename | guardian_kryolith_idle_02_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_02 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_idle_02.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_idle_02_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: idle_02 — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: idle 02, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_idle_02_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_idle_02.png` and `guardian_kryolith_idle_02_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_telegraph.png`  ·  guardian.kryolith.telegraph

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.telegraph |
| Asset name | Guardian Kryolith: telegraph |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_telegraph.png |
| Glow filename | guardian_kryolith_telegraph_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | telegraph |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_telegraph.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_telegraph_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: telegraph — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: telegraph, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_telegraph_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_telegraph.png` and `guardian_kryolith_telegraph_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_attack.png`  ·  guardian.kryolith.attack

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.attack |
| Asset name | Guardian Kryolith: attack |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_attack.png |
| Glow filename | guardian_kryolith_attack_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | attack |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_attack.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_attack_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: attack — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: attack, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_attack_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_attack.png` and `guardian_kryolith_attack_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_enraged.png`  ·  guardian.kryolith.enraged

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.enraged |
| Asset name | Guardian Kryolith: enraged |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_enraged.png |
| Glow filename | guardian_kryolith_enraged_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | enraged |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_enraged.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_enraged_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: enraged — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: enraged, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_enraged_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_enraged.png` and `guardian_kryolith_enraged_glow.png` in that folder, then add `--install`.

### `guardian_kryolith_defeated.png`  ·  guardian.kryolith.defeated

| Field | Value |
|---|---|
| Asset ID | guardian.kryolith.defeated |
| Asset name | Guardian Kryolith: defeated |
| Batch | D |
| Priority | A |
| Expected filename | guardian_kryolith_defeated.png |
| Glow filename | guardian_kryolith_defeated_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | defeated |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0082 m per source pixel |
| World size of one frame | frame = 3.15 m x 3.15 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_kryolith_defeated.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_kryolith_defeated_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | violet + cyan crystal: danger #B83BF0, bioluminescence #37D6F5, stone #4B3A33 #5F5A64; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Kryolith: defeated — massive crystal and stone titan, faceted violet crystals, heavy mineral plates, glowing fractures, ancient energy core; pose: defeated, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_kryolith_defeated_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_kryolith_defeated.png` and `guardian_kryolith_defeated_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_idle_01.png`  ·  guardian.neravoss.idle_01

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.idle_01 |
| Asset name | Guardian Neravoss: idle_01 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_idle_01.png |
| Glow filename | guardian_neravoss_idle_01_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_01 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_idle_01.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_idle_01_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: idle_01 — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: idle 01, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_idle_01_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_idle_01.png` and `guardian_neravoss_idle_01_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_idle_02.png`  ·  guardian.neravoss.idle_02

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.idle_02 |
| Asset name | Guardian Neravoss: idle_02 |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_idle_02.png |
| Glow filename | guardian_neravoss_idle_02_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | idle_02 |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_idle_02.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_idle_02_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: idle_02 — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: idle 02, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_idle_02_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_idle_02.png` and `guardian_neravoss_idle_02_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_telegraph.png`  ·  guardian.neravoss.telegraph

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.telegraph |
| Asset name | Guardian Neravoss: telegraph |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_telegraph.png |
| Glow filename | guardian_neravoss_telegraph_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | telegraph |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_telegraph.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_telegraph_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: telegraph — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: telegraph, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_telegraph_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_telegraph.png` and `guardian_neravoss_telegraph_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_attack.png`  ·  guardian.neravoss.attack

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.attack |
| Asset name | Guardian Neravoss: attack |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_attack.png |
| Glow filename | guardian_neravoss_attack_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | attack |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_attack.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_attack_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: attack — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: attack, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_attack_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_attack.png` and `guardian_neravoss_attack_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_enraged.png`  ·  guardian.neravoss.enraged

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.enraged |
| Asset name | Guardian Neravoss: enraged |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_enraged.png |
| Glow filename | guardian_neravoss_enraged_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | enraged |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_enraged.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_enraged_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: enraged — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: enraged, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_enraged_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_enraged.png` and `guardian_neravoss_enraged_glow.png` in that folder, then add `--install`.

### `guardian_neravoss_defeated.png`  ·  guardian.neravoss.defeated

| Field | Value |
|---|---|
| Asset ID | guardian.neravoss.defeated |
| Asset name | Guardian Neravoss: defeated |
| Batch | D |
| Priority | A |
| Expected filename | guardian_neravoss_defeated.png |
| Glow filename | guardian_neravoss_defeated_glow.png |
| Target directory | assets/sprites/guardians_4v |
| Width | 384 |
| Height | 384 |
| Frame width | 384 |
| Frame height | 384 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | three-quarter 45-degree view |
| Animation name | defeated |
| Pivot | [192, 360] |
| Pivot rule | importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384) |
| World scale | 0.0093 m per source pixel |
| World size of one frame | frame = 3.57 m x 3.57 m in the world |
| Existing fallback | res://assets/sprites/starlit_night/guardian_neravoss_defeated.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: guardian_neravoss_defeated_glow.png, same size 384x384, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | teal to deep blue: bioluminescence #5CF2D6 #37D6F5, environment #141B2D #1D2742; outline #0C1021 |
| Runtime consumer | WIRED (all 6 poses of that Guardian) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Guardian Neravoss: defeated — large abyssal leviathan, long readable body, glowing teal fins, dark blue scales, cyan sensory organs, clear head and tail; pose: defeated, 384x384 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 384x384 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; importer checks every frame: lowest opaque pixel y in 314-384 (pivot y 360 +-12% of 384), horizontal centre of the opaque pixels x in 115-269 (pivot x 192 +-20% of 384); glow mask guardian_neravoss_defeated_glow.png same size 384x384; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `guardian_neravoss_defeated.png` and `guardian_neravoss_defeated_glow.png` in that folder, then add `--install`.

