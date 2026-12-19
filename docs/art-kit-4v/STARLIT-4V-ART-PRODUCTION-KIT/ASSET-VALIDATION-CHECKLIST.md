# Asset Validation Checklist

## A. Automatic (tools/art/import_assets_4v.py), every file

| # | Check | Fails when |
|---|---|---|
| 1 | Readable PNG with alpha | not an image, or no alpha channel |
| 2 | Exact size | image is not frame width x cols by frame height x rows (see the CSV: Width x Height) |
| 3 | No background | more than half of the border pixels are opaque |
| 4 | No white fringe | more than 2% of alpha-edge pixels are near-white and semi-transparent |
| 5 | No empty frame | a frame listed for a state is fully transparent |
| 6 | No stray frame | a cell past a state's frame count is not empty |
| 7 | No duplicate frames | two frames of one multi-frame state are identical |
| 8 | Pivot (grounded classes only) | in any frame the lowest opaque pixel is more than 12% of the frame height from the pivot y, or the opaque centre is more than 20% of the frame width from the pivot x |
| 9 | Glow mask | `<name>_glow.png` missing, or different size (warning only if it has pixels outside the art) |
| 10 | Filename | matches no slot (UNKNOWN) |
| warn | Margin | content touches the cell border (warning, not a failure) |

Grounded = every class except `weapon`, `tool`, `ui`, `vfx`.

## B. Manual, in game (agent or person)

1. Same character height on screen as before at 1280x720 (or the change is intended and recorded).
2. Feet on the ground at the pivot; no jitter between frames.
3. Readable silhouette against the indigo night ground; glow only where the prompt says.
4. 1-px navy outline consistent with neighbouring sprites; no white halo on dark ground.
5. Animation loops without a pop; hit, down and revive poses read at a glance.
6. Guardians: the telegraph pose reads in the existing 0.9-1.05 s window; all 6 poses share one scale.
7. Evolution forms: tiers of one species keep one silhouette family.
8. Screenshot before / after from the same spot and camera, added to the register row.
9. Art director sign-off: PENDING HUMAN REVIEW until given.

## C. Kit completeness (checked when this kit was generated)

- 131 slots, 131 unique ids, all matching `data/definitions/asset_slots_4v.json`.
- 131 unique art filenames and 131 glow filenames, no duplicates.
- Every slot has a prompt, a size, a pivot and an acceptance line.
