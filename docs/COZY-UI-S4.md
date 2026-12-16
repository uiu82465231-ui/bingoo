# Sprint 4 — Cozy UI overhaul and S1–S3 polish

## Cozy theme (`scripts/ui/canopy_ui.gd`, `scripts/art/canopy_skin.gd`)
Oak frame `#6E4B30` (border `#3E2716`, highlight `#8F6543`), parchment `#F4E9D2` / `#EBDCC0`, recessed slot `#D8C39E` (border `#7D5A3C`,
selected glow `#F5C249`), honey buttons `#E8A849` / `#F3BC63` (border and bottom shadow `#8C5319`), ink text `#3A2516` / `#6B4F37`,
status accents heart `#D94A4A`, berry `#D97A36`, water `#4BA3D9`, sage `#5E9E72`. Builders: `pixel_box`, `frame_box`, `card_box`,
`slot_box(selected)`, `button_box(state)`; legacy remaps: `apply()` (panels), `cozy_text()` (neon label colours by hue),
`legacy_button()` (dark-blue / teal "on" / red danger buttons). Thicker pixel borders freeze the old content margins first, so layouts do not move.

| Screen | Change |
| --- | --- |
| HUD (`hud_1b.gd`) | Oak-framed panels (status, bag, Guardian tracker, minimap, dive / underground), heart / berry / water gauges in recessed troughs, cream + honey text, no neon. `WeatherLine` and `InventoryPanel` stay visible by default. |
| Quickbar (`main_menu_overlay.gd`) | Oak strip with recessed square slots; the selected weapon slot glows honey. Still 6 slots (4S, reference-only). |
| Esc menu / Settings / Sandbox (`main_menu_overlay.gd`) | Oak card, honey buttons, selected tabs in lighter wood with a glow rim, red danger buttons, text remapped by hue. |
| Title (`title_screen.gd`) | Oak frame, oak banner header (title, subtitle, status), parchment inner card with ink text, honey buttons. |
| Campfire Cooking (`cooking_panel.gd`) | Oak banner with a close X (`CookClose`), parchment RECIPES board (card per recipe: output icon, input icons with `xN`, effect, missing line, amber `COOK` = `CookBtn_<id>`) and INVENTORY `n / slots` board (recessed slots `CookSlot_<n>`, item detail card). |

## Polish (S1–S3)
* Seam: `Enemy4O` measures every distance / step on the shortest toroidal path (its `home` and raid structure goals are canonical while the body is shifted with the lattice); `DroneState.site_in_range` / `nearest_unfound` and the pin bearing use `WorldWrap`.
* Cooking with a full bag: the dish goes to the ship locker and the message says so; unknown recipe ids are refused before any lookup.
* Fauna: no aggro while the explorer is aboard the ship; a wind-up fizzles (no bolt, no hit) when the target leaves reach; the cooking window releases its modal when the explorer goes down.
* Kharuun rest spots: Rukka Deep and Vell Gearhand stood on their building footprints; moved 0.6 m in front (generator `tools/data/make_civilization_4o.py`).
* `SpaceshipState.energy_stored_kj` already round-trips through SaveV3 `ship_4p` (commit d718604, `test_capsule_charge_persist.gd`); nothing to change.

Tests: `tests/unit/test_sprint4_polish.gd`, `tests/integration/test_canopy_ui_screens.gd` (Cozy Theme checks).
