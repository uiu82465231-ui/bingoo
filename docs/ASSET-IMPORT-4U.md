# STARLiT — Asset Import (Phase 4U)

1. Put files at the target directory named in `IMAGE-PROMPTS-4U.md` (`<asset_id>.png` + `<asset_id>_glow.png`).
   Sheets: columns = frames, rows = states, equal cells; add / extend `pivots.json` in that folder.
2. Straight alpha, no matte; run `python3 tools/art/asset_audit_4u.py --check` (exit 0 required).
3. `godot --headless --path . --editor --import` (creates `.import` files; do not commit `.godot/`).
4. Wire the texture in the owning script (keep manifest frame order for `SpriteManifest` assets; 4D frames go in
   `assets/sprites/animations_4d/<actor>/<state>_NN.png`).
5. Run the targeted suite (`test_presentation_4u`, `test_phase4u_qa`) and capture the scene
   (`tools/qa/capture_4u_screens.gd`); update the asset row to INTEGRATED, then VISUALLY VERIFIED after review.
6. Record source and licence in `ASSET-REGISTER-4U.md` (re-run the audit to regenerate it).
