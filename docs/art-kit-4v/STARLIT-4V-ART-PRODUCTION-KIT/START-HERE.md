# STARLiT Phase 4V: Art Production Kit

Hand-off package for producing the real artwork of STARLiT (single-player open-world sci-fi survival sandbox, Godot 4,
semi-pixel HD-2D, night alien moon). Built from the repository state: spec source commit `eb9091f`, slot manifest
`data/definitions/asset_slots_4v.json` (sha256 b3ee73329c6d0fb2...), `docs/IMAGE-PRODUCTION-4V.md`, `docs/ART-BIBLE-4U.md`,
`tools/art/import_assets_4v.py`. No asset id was invented or renamed.

## What is in the kit

| File | Purpose |
|---|---|
| `MASTER-ART-SPEC.md` | style, palette, camera, scale, outline, quality rules (read first) |
| `ASSET-SLOTS-131.csv` | one row per slot with every field (open in a spreadsheet; UTF-8) |
| `BATCH-A.md` ... `BATCH-I.md` | per batch notes + one section per slot: size, frame order, pivot, prompt, acceptance |
| `AUDIO-PRODUCTION.md` | music, ambience and voice briefs (audio cannot be made by an image generator) |
| `IMPORT-INSTRUCTIONS.md` | naming, validation and installing delivered files |
| `ASSET-VALIDATION-CHECKLIST.md` | automatic checks of the importer + manual visual checklist |

## Totals

- **131 slots**: A 3, B 15, C 42, D 18, E 17, F 10, G 4, H 10, I 12
- **262 PNG files** to deliver: 131 art files + 131 `_glow.png` masks (the importer requires a mask for every slot; a fully transparent PNG of the same size is accepted for sprites with nothing emissive).
- 372 individual frames / images to paint in total.
- Current status of all 131: **PENDING ART** (0 delivered).

## Read this before generating anything (facts found while building the kit)

1. **Only 71 of 131 slots are displayed by the game today.** 60 slots (`player.explorer_back`, the 6 `wildlife.*` sheets, and
   all of batches E, F, G, H, I) have no code that reads them: they will validate and install, but nothing on screen changes until a
   separate integration task is done. Wired: `player.explorer`, `companion.lumen`, 7 `weapon.*`, 8 `tool.*` (shown only after the
   explorer sheet is delivered), 36 `evolution.*`, 18 `guardian.*` (a Guardian switches only when all 6 of its poses exist).
   **Recommended order: D (Guardians), A (explorer + Lumen), B (weapons, tools), C evolution forms; then the rest.**
2. **Glow masks.** The importer demands `<name>_glow.png` for all 131 slots, but the game reads glow only for `weapon.*` and `guardian.*`
   (25 slots). For the other 106 slots the mask must exist and match the size, yet is ignored at runtime.
   Delivering a fully transparent mask is valid. The owner can relax the requirement (`glow` flag in the manifest generator) if 262 files is too many.
3. **Painted but never played:** the explorer's `melee` (6 frames) and `mount` (4 frames) rows are required by the importer, but no code selects those states today.
4. **Two spec conflicts** need an owner decision before painting (interim instructions are in the batch files): `env.cave.l*_kit` text says
   "4 props in one row" but the slot is one 128x128 cell; `vfx.1`..`vfx.4` text says "6 frames in a row" but each slot is one 64x64 cell
   (and the files are named `1.png`..`4.png`).
5. **Subjects of grouped slots are assumed by listed order** (ship rooms, machines, UI icons, VFX, cave kits, reef pieces): the manifest
   names the subjects of a group in one text, not per slot number. Every such row says "assumed from listed order".
6. **An image generator does not produce pixel-exact files.** The importer rejects any file whose size differs by one pixel, any
   opaque background, a white fringe, empty or duplicate frames, and a pivot drift. Plan for a post-processing pass (see
   `IMPORT-INSTRUCTIONS.md`): generate each frame or sprite separately, remove the background, scale with nearest-neighbour to the exact
   size, assemble the sheet on the cell grid, and make the glow mask. The repository has no sheet-assembly tool yet.
7. The Art Bible (4U) section 4 describes the older 256-px painted canvases. **The 4V slot sizes in this kit are the ones the importer
   enforces**, so they win where the two differ.

## Workflow

1. Read `MASTER-ART-SPEC.md`.
2. Pick a batch file and generate the images with the prompts (each prompt already ends with the shared style text).
3. Name every file exactly as listed (plus `_glow.png`), collect them in one folder.
4. Validate with `python3 tools/art/import_assets_4v.py <folder>`; fix what it reports; install with `--install`.
5. Run the checks in `IMPORT-INSTRUCTIONS.md`, take a screenshot in game, and record the delivery in `docs/ASSET-REGISTER-4V.md`.
