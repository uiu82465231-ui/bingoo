# Batch B: Weapons and held tools

- Slots: **15** (art files 15 + glow masks 15 = 30 PNG files to deliver)
- Individual frames / images to paint: 15
- Read by the game today: **15 of 15** slots
- Current status of every slot: PENDING ART (0 delivered)

## Batch notes

- Priority batch (weapons are wired; tools are wired but visible **only after** `explorer_sheet.png` is delivered).
- Side view, working or muzzle end to the RIGHT, grip at pixel x 18 y 20 of the 80x32 cell. The 4U fallbacks are 40x16: keep the same shape and colours at double resolution.
- Weapons: the glow mask is used (muzzle / energy parts). Tools: the glow mask is required by the importer but ignored by the game.
- Tier colour language: basic grey steel, reinforced alloy + amber, plasma / advanced violet + cyan.

## Files to deliver

| Filename | Glow mask | Size | Slot id | Game reads it |
|---|---|---|---|---|
| `pulse_rifle.png` | `pulse_rifle_glow.png` | 80x32 | `weapon.pulse_rifle` | WIRED |
| `plasma_shotgun.png` | `plasma_shotgun_glow.png` | 80x32 | `weapon.plasma_shotgun` | WIRED |
| `crystal_resonance_weapon.png` | `crystal_resonance_weapon_glow.png` | 80x32 | `weapon.crystal_resonance_weapon` | WIRED |
| `venom_pulse_weapon.png` | `venom_pulse_weapon_glow.png` | 80x32 | `weapon.venom_pulse_weapon` | WIRED |
| `arc_blaster.png` | `arc_blaster_glow.png` | 80x32 | `weapon.arc_blaster` | WIRED |
| `plasma_blade.png` | `plasma_blade_glow.png` | 80x32 | `weapon.plasma_blade` | WIRED |
| `tidal_pulse_weapon.png` | `tidal_pulse_weapon_glow.png` | 80x32 | `weapon.tidal_pulse_weapon` | WIRED |
| `mining_tool.png` | `mining_tool_glow.png` | 80x32 | `tool.mining_tool` | WIRED (needs player.explorer sheet) |
| `reinforced_mining_tool.png` | `reinforced_mining_tool_glow.png` | 80x32 | `tool.reinforced_mining_tool` | WIRED (needs player.explorer sheet) |
| `plasma_extractor.png` | `plasma_extractor_glow.png` | 80x32 | `tool.plasma_extractor` | WIRED (needs player.explorer sheet) |
| `cutting_tool.png` | `cutting_tool_glow.png` | 80x32 | `tool.cutting_tool` | WIRED (needs player.explorer sheet) |
| `energy_cutter.png` | `energy_cutter_glow.png` | 80x32 | `tool.energy_cutter` | WIRED (needs player.explorer sheet) |
| `basic_harvester.png` | `basic_harvester_glow.png` | 80x32 | `tool.basic_harvester` | WIRED (needs player.explorer sheet) |
| `advanced_bio_harvester.png` | `advanced_bio_harvester_glow.png` | 80x32 | `tool.advanced_bio_harvester` | WIRED (needs player.explorer sheet) |
| `underwater_mining_tool.png` | `underwater_mining_tool_glow.png` | 80x32 | `tool.underwater_mining_tool` | WIRED (needs player.explorer sheet) |

## Slot specifications

### `pulse_rifle.png`  ·  weapon.pulse_rifle

| Field | Value |
|---|---|
| Asset ID | weapon.pulse_rifle |
| Asset name | Weapon: Pulse Rifle |
| Batch | B |
| Priority | A |
| Expected filename | pulse_rifle.png |
| Glow filename | pulse_rifle_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/pulse_rifle.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: pulse_rifle_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Pulse Rifle — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask pulse_rifle_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `pulse_rifle.png` and `pulse_rifle_glow.png` in that folder, then add `--install`.

### `plasma_shotgun.png`  ·  weapon.plasma_shotgun

| Field | Value |
|---|---|
| Asset ID | weapon.plasma_shotgun |
| Asset name | Weapon: Plasma Shotgun |
| Batch | B |
| Priority | A |
| Expected filename | plasma_shotgun.png |
| Glow filename | plasma_shotgun_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/plasma_shotgun.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: plasma_shotgun_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Plasma Shotgun — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask plasma_shotgun_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `plasma_shotgun.png` and `plasma_shotgun_glow.png` in that folder, then add `--install`.

### `crystal_resonance_weapon.png`  ·  weapon.crystal_resonance_weapon

| Field | Value |
|---|---|
| Asset ID | weapon.crystal_resonance_weapon |
| Asset name | Weapon: Crystal Resonance Weapon |
| Batch | B |
| Priority | A |
| Expected filename | crystal_resonance_weapon.png |
| Glow filename | crystal_resonance_weapon_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/crystal_resonance_weapon.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: crystal_resonance_weapon_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Crystal Resonance Weapon — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask crystal_resonance_weapon_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `crystal_resonance_weapon.png` and `crystal_resonance_weapon_glow.png` in that folder, then add `--install`.

### `venom_pulse_weapon.png`  ·  weapon.venom_pulse_weapon

| Field | Value |
|---|---|
| Asset ID | weapon.venom_pulse_weapon |
| Asset name | Weapon: Venom Pulse Weapon |
| Batch | B |
| Priority | A |
| Expected filename | venom_pulse_weapon.png |
| Glow filename | venom_pulse_weapon_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/venom_pulse_weapon.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: venom_pulse_weapon_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Venom Pulse Weapon — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask venom_pulse_weapon_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `venom_pulse_weapon.png` and `venom_pulse_weapon_glow.png` in that folder, then add `--install`.

### `arc_blaster.png`  ·  weapon.arc_blaster

| Field | Value |
|---|---|
| Asset ID | weapon.arc_blaster |
| Asset name | Weapon: Arc Blaster |
| Batch | B |
| Priority | A |
| Expected filename | arc_blaster.png |
| Glow filename | arc_blaster_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/arc_blaster.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: arc_blaster_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Arc Blaster — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask arc_blaster_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `arc_blaster.png` and `arc_blaster_glow.png` in that folder, then add `--install`.

### `plasma_blade.png`  ·  weapon.plasma_blade

| Field | Value |
|---|---|
| Asset ID | weapon.plasma_blade |
| Asset name | Weapon: Plasma Blade |
| Batch | B |
| Priority | A |
| Expected filename | plasma_blade.png |
| Glow filename | plasma_blade_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/plasma_blade.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: plasma_blade_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Plasma Blade — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask plasma_blade_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `plasma_blade.png` and `plasma_blade_glow.png` in that folder, then add `--install`.

### `tidal_pulse_weapon.png`  ·  weapon.tidal_pulse_weapon

| Field | Value |
|---|---|
| Asset ID | weapon.tidal_pulse_weapon |
| Asset name | Weapon: Tidal Pulse Weapon |
| Batch | B |
| Priority | A |
| Expected filename | tidal_pulse_weapon.png |
| Glow filename | tidal_pulse_weapon_glow.png |
| Target directory | assets/sprites/weapons_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/weapons_4u/tidal_pulse_weapon.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: tidal_pulse_weapon_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | yes |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Weapon: Tidal Pulse Weapon — side view, muzzle to the RIGHT, grip at x=18 y=20; matches the 40x16 4U version's shape and colours at double resolution, 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask tidal_pulse_weapon_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `tidal_pulse_weapon.png` and `tidal_pulse_weapon_glow.png` in that folder, then add `--install`.

### `mining_tool.png`  ·  tool.mining_tool

| Field | Value |
|---|---|
| Asset ID | tool.mining_tool |
| Asset name | Tool: Mining Tool |
| Batch | B |
| Priority | A |
| Expected filename | mining_tool.png |
| Glow filename | mining_tool_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/mining_tool.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: mining_tool_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Mining Tool — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask mining_tool_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `mining_tool.png` and `mining_tool_glow.png` in that folder, then add `--install`.

### `reinforced_mining_tool.png`  ·  tool.reinforced_mining_tool

| Field | Value |
|---|---|
| Asset ID | tool.reinforced_mining_tool |
| Asset name | Tool: Reinforced Mining Tool |
| Batch | B |
| Priority | A |
| Expected filename | reinforced_mining_tool.png |
| Glow filename | reinforced_mining_tool_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/reinforced_mining_tool.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: reinforced_mining_tool_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Reinforced Mining Tool — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask reinforced_mining_tool_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `reinforced_mining_tool.png` and `reinforced_mining_tool_glow.png` in that folder, then add `--install`.

### `plasma_extractor.png`  ·  tool.plasma_extractor

| Field | Value |
|---|---|
| Asset ID | tool.plasma_extractor |
| Asset name | Tool: Plasma Extractor |
| Batch | B |
| Priority | A |
| Expected filename | plasma_extractor.png |
| Glow filename | plasma_extractor_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/plasma_extractor.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: plasma_extractor_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Plasma Extractor — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask plasma_extractor_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `plasma_extractor.png` and `plasma_extractor_glow.png` in that folder, then add `--install`.

### `cutting_tool.png`  ·  tool.cutting_tool

| Field | Value |
|---|---|
| Asset ID | tool.cutting_tool |
| Asset name | Tool: Cutting Tool |
| Batch | B |
| Priority | A |
| Expected filename | cutting_tool.png |
| Glow filename | cutting_tool_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/cutting_tool.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: cutting_tool_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Cutting Tool — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask cutting_tool_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `cutting_tool.png` and `cutting_tool_glow.png` in that folder, then add `--install`.

### `energy_cutter.png`  ·  tool.energy_cutter

| Field | Value |
|---|---|
| Asset ID | tool.energy_cutter |
| Asset name | Tool: Energy Cutter |
| Batch | B |
| Priority | A |
| Expected filename | energy_cutter.png |
| Glow filename | energy_cutter_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/energy_cutter.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: energy_cutter_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Energy Cutter — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask energy_cutter_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `energy_cutter.png` and `energy_cutter_glow.png` in that folder, then add `--install`.

### `basic_harvester.png`  ·  tool.basic_harvester

| Field | Value |
|---|---|
| Asset ID | tool.basic_harvester |
| Asset name | Tool: Basic Harvester |
| Batch | B |
| Priority | A |
| Expected filename | basic_harvester.png |
| Glow filename | basic_harvester_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/basic_harvester.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: basic_harvester_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Basic Harvester — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask basic_harvester_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `basic_harvester.png` and `basic_harvester_glow.png` in that folder, then add `--install`.

### `advanced_bio_harvester.png`  ·  tool.advanced_bio_harvester

| Field | Value |
|---|---|
| Asset ID | tool.advanced_bio_harvester |
| Asset name | Tool: Advanced Bio Harvester |
| Batch | B |
| Priority | A |
| Expected filename | advanced_bio_harvester.png |
| Glow filename | advanced_bio_harvester_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/advanced_bio_harvester.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: advanced_bio_harvester_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Advanced Bio Harvester — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask advanced_bio_harvester_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `advanced_bio_harvester.png` and `advanced_bio_harvester_glow.png` in that folder, then add `--install`.

### `underwater_mining_tool.png`  ·  tool.underwater_mining_tool

| Field | Value |
|---|---|
| Asset ID | tool.underwater_mining_tool |
| Asset name | Tool: Underwater Mining Tool |
| Batch | B |
| Priority | A |
| Expected filename | underwater_mining_tool.png |
| Glow filename | underwater_mining_tool_glow.png |
| Target directory | assets/sprites/tools_4v |
| Width | 80 |
| Height | 32 |
| Frame width | 80 |
| Frame height | 32 |
| Grid columns | 1 |
| Grid rows | 1 |
| Frame count | 1 |
| Direction count | 1 |
| Facing | faces right (mirrored in game) |
| Animation name | static (no animation) |
| Pivot | [18, 20] |
| Pivot rule | pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class |
| World scale | 0.006 m per source pixel |
| World size of one frame | frame = 0.48 m x 0.19 m in the world |
| Existing fallback | res://assets/sprites/tools_4u/underwater_mining_tool.png |
| Background requirements | transparent (RGBA alpha), no ground plane, no drop shadow, no text, no frame, no white halo |
| Glow mask requirements | required: underwater_mining_tool_glow.png, same size 80x32, emissive pixels only (lights, crystals, eyes, energy); fully transparent PNG if the sprite has nothing emissive |
| Glow used by the game | no (required by the importer, ignored at runtime) |
| Color palette | tier colour: basic grey steel, reinforced alloy + amber #FF9B3D, plasma / advanced violet #B83BF0 + cyan #37D6F5; outline #0C1021 |
| Runtime consumer | WIRED (needs player.explorer sheet) |
| Current status | PENDING ART |

**Frame order:** single image (1 frame)

**Prompt (paste as is):**

```
Tool: Underwater Mining Tool — hand tool side view, working end to the RIGHT, grip at x=18 y=20; tier readable by colour and size (basic grey, reinforced alloy + amber, plasma / advanced violet-cyan), 80x32 px. Style: detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393
```

**Acceptance:** exact size 80x32 px (single image); RGBA with real transparency; no opaque background or frame along the border; white fringe < 2% of edge pixels; no empty frame; no duplicate frames inside a state; cells past a state's frame count fully transparent; pivot is the intended grip / anchor point (x 18, y 20) inside the cell; the importer does not check it for this class; glow mask underwater_mining_tool_glow.png same size 80x32; importer exit 0

**Import:** `python3 tools/art/import_assets_4v.py <incoming_dir>` with `underwater_mining_tool.png` and `underwater_mining_tool_glow.png` in that folder, then add `--install`.

