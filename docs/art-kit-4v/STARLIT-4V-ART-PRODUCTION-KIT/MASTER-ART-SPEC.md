# Master Art Spec

Sources: `data/definitions/asset_slots_4v.json` (style string, sizes), `docs/ART-BIBLE-4U.md`, `docs/IMAGE-PRODUCTION-4V.md`.

## 1. Style

Detailed Semi-Pixel HD-2D: hand-painted pixel sprites that stand as billboards in a 3D world with real lights and depth.
Mood: mysterious alien planet, bioluminescent forest, dark twilight, cozy industrial spaceship, ancient civilization,
crystal caverns, deep water.

Shared style text, appended to every prompt in this kit:

> detailed semi-pixel HD-2D sprite, hand-painted pixel art with crisp pixel edges, oblique 45-degree three-quarter top-down view, dark alien twilight lighting from the upper left, dark navy #0C1021 1-px outline, transparent background (alpha), no ground plane, no drop shadow, no text, no frame, no white halo, palette: environment #141B2D #1D2742, forest #234E46 #2F6B55, stone #4B3A33 #5F5A64, safety #FF9B3D #FFD07B, bioluminescence #5CF2D6 #37D6F5 #9CFFE8, danger #B83BF0 #E84393

## 2. Locked palette

| Role | Colours | Used for |
|---|---|---|
| Environment | `#141B2D` `#1D2742` | night ground, cave rock, panels, plinths |
| Moss / forest | `#234E46` `#2F6B55` | moss, stalks, reef plants |
| Earth / stone | `#4B3A33` `#5F5A64` | rock strata, machinery, masts |
| Outline | `#0C1021` | 1-px dark navy outline on every sprite |
| Warm safety | `#FF9B3D` `#FFD07B` `#D96828` | ship, base, lamps, warnings |
| Bioluminescence | `#5CF2D6` `#37D6F5` `#9CFFE8` | discovery, resources, active beacon, water |
| Danger | `#B83BF0` `#E84393` `#4A1859` | Guardians, hostile telegraphs, ancient glyphs |

Light language: amber = safety / base; mint-cyan = discovery / resources; magenta-crimson = danger / Guardian; violet = ancient technology.

## 3. Camera and drawing rules

- Oblique camera at about 45 degrees: the front and the top of things are visible (tree height, wall thickness, cliff levels).
- Light comes from the upper left; dark alien twilight; no baked ground plane, no drop shadow (the game adds contact shadows).
- Characters and creatures face RIGHT (the game mirrors them) unless the slot says otherwise (`player.explorer_back` shows the back; Guardians use a three-quarter view).
- Crisp pixel edges, 1-px navy outline, no anti-aliased halo: **no white fringe**.
- Transparent background: real alpha, nothing drawn outside the cell, a transparent margin around the content (content touching the cell border only gives a warning).
- Filtering in game is nearest-neighbour: never deliver blurred or smoothed art.

## 4. Scale

Frame sizes are fixed by the slots. World scale is `pixel_size` (metres per source pixel); it is stored in the manifest, not in the image.

| Class | Frame | m / pixel | One frame in the world |
|---|---|---|---|
| Explorer | 96x96 | 0.0149 | 1.43 m |
| Lumen | 96x96 | 0.0084 | 0.81 m |
| Weapons, tools | 80x32 | 0.006 | 0.48 x 0.19 m |
| Wildlife | 128x128 | 0.0105 | 1.34 m |
| Guardians | 384x384 | 0.0082 (Vespara, Kryolith), 0.0093 (Neravoss) | 3.1 m / 3.6 m |
| Evolution forms | 152x152 | set by the game (no pixel_size in the manifest) | n/a |
| Environment, ship, machines, UI, VFX | see the batch files | UNSPECIFIED until integrated | n/a |

The Art Bible (4U) lists older 256-px canvases for the explorer and Lumen. The 4V sizes above are what the importer enforces and win.

## 5. Sheets and pivots

- Sheet: columns = frames (left to right), rows = states in the listed order; every cell is exactly the frame size.
- Cells past a state's frame count stay fully transparent.
- The character is centred on the pivot in every cell; the pivot is a pixel position inside the cell (x from the left, y from the top).
- Grounded classes (everything except `weapon`, `tool`, `ui`, `vfx`) are checked: lowest opaque pixel within +-12% of the frame height of the pivot y, horizontal centre of the opaque pixels within +-20% of the frame width of the pivot x, in every frame.

## 6. Glow masks

`<name>_glow.png`: same size and layout as the art file; only the emissive pixels (lights, crystals, eyes, energy) are painted, transparent elsewhere. A fully transparent mask is valid. Pixels outside the art's opaque area only give a warning. The game reads glow masks for `weapon.*` and `guardian.*`; other masks are required by the importer but ignored by the game.

## 7. Zones (first planet)

Ship Landing (amber + navy, cutaway hull, lanterns); Giant Root Forest (moss + mint, crescent canopies, glowing stalks); Bioluminescent Wetlands (jade water + mint, lily pads, reeds); Crystal Highlands (violet + cyan, strata, spires); Caves L-1..L-5 (cyan, organic, teal mist, volcanic, violet tech); Underwater (teal to deep blue).

## 8. Never

No text in sprites, no frames or borders, no drop shadows, no ground plane, no UI chrome, no copyrighted characters or logos, no third-party artwork. Concept art stays outside the game folders.
