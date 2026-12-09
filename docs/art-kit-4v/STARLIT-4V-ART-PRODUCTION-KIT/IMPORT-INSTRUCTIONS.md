# Import Instructions

Tool: `tools/art/import_assets_4v.py` (needs Python 3 and Pillow: `python3 -m pip install pillow`). Run from the repository root.

## 1. Name the files

- Art file: exactly the **Expected filename** in the CSV / batch file, for example `explorer_sheet.png`, `pulse_rifle.png`, `guardian_vespara_idle_01.png`.
- Glow mask: the same name with `_glow` before `.png`, for example `explorer_sheet_glow.png`. **Every slot needs one** (a fully transparent PNG of the same size is valid).
- A filename that matches no slot is reported as UNKNOWN and fails. The VFX files are the bare `1.png`..`4.png`.

## 2. Validate

```
python3 tools/art/import_assets_4v.py <incoming_dir>
```

One line per file: `PASS` or `FAIL` with reasons (errors are capped at 6 per file). Exit code 1 if any file fails. Nothing is copied.

## 3. Install what passed

```
python3 tools/art/import_assets_4v.py <incoming_dir> --install
```

Each passing file and its glow mask is copied to its **Target directory**. A file already there is first moved to `assets/_superseded_4v/`.

Other commands: `--status` (filled / pending per batch), `--self-test` (proves the checks on synthetic files).

## 4. Import into Godot and check

```
godot --headless --path . --editor --import
STARLIT_TEST_ONLY=test_asset_pipeline_4v godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . -s res://tests/qa/test_phase4v_qa.gd
```

Note: `test_phase4v_qa` and `test_asset_pipeline_4v` assume 0 delivered slots in a few checks (for example the "0 delivered" count), so those assertions need updating when real art lands.

## 5. See it in the game

- Wired slots change in game at once (see the "Runtime consumer" column). `tool.*` only shows after `explorer_sheet.png` is delivered. A Guardian switches only when all 6 of its poses are installed.
- **Not wired** slots (explorer back, wildlife sheets, batches E-I) install and validate but display nothing until integration code reads them.
- Take a screenshot at 1280x720 and compare with `docs/screenshots/4v/`.

## 6. Record

Add a row per delivered slot to `docs/ASSET-REGISTER-4V.md` (slot id, file, author / tool, licence, date, importer result, status). If an AI image tool was used, record the tool, the account and its licence terms. Keep source files outside the repository. Status ladder: PENDING ART, GENERATED, TECHNICALLY VALIDATED, IMPORTED, INTEGRATED, VISUALLY VERIFIED, PENDING HUMAN REVIEW.

## 7. Making files the importer accepts (generator output is not pixel-exact)

1. Generate one sprite or one frame per image, on the largest size the tool gives, with a transparent or flat background.
2. Remove any background; clean the edge so no light halo remains (`python3 tools/art/defringe_4u.py <png...>` removes white fringe).
3. Scale with **nearest-neighbour** to the exact cell size; never smooth.
4. Place each frame in its cell (frame order in the batch file) so the character's feet sit on the pivot; leave unused cells fully transparent.
5. Make the glow mask: copy the file, keep only emissive pixels, clear the rest (or save an empty transparent PNG).
6. Save as RGBA PNG.

There is no sheet-assembly tool in the repository; building one is a separate task.
