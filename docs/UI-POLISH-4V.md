# STARLiT — UI Polish (Phase 4V)

## Changes

| Area | Change | File |
|---|---|---|
| HUD right column | Starts at y 48, below the `Menu [Esc]` button. Before 4V the bag panel ran under the button once it held 4+ items | `scripts/ui/hud_1b.gd` |
| Bag row | `HFlowContainer` (`BagRow`) wraps inside the 244 px column: 8 stacks show as two rows | `hud_1b.gd` |
| Bag icons | 7 new early-route icons (fruit, water, ration, survey part, Ember egg, egg shard, spore ore) in `assets/sprites/icons_4v/` (`tools/art/paint_icons_4v.py`). The HUD also loads the 4R Guardian and 4S sandbox item icons. An item with no art gets a two-letter chip instead of an empty slot (`missing_icons` lists them for QA) | `hud_1b.gd` |
| Guardian tracker | `PLANET GUARDIANS x/3` panel + next step (see ONBOARDING-4V) | `hud_1b.gd`, `guardian_state.gd` |
| Settings | 8 volume rows (−/+10 %), applied and saved at once | `main_menu_overlay.gd` |
| Menu | Subtitle reads "Closed Alpha (4V)" (was "Phase 4S"). New **Diagnostics** screen | `main_menu_overlay.gd` |
| Sounds | `ui_open` / `ui_close` on the Esc menu, `ui_click` on volume buttons (UI bus) | `main_menu_overlay.gd` |

## Diagnostic summary export

Opened from Esc → **Diagnostics**. The full text is shown read-only first and stays fixed while the screen is
open; **Refresh** rebuilds it. Then the player can:
- **Copy to Clipboard**, or
- **Save as Text File**: on Windows/Linux it goes to the game's user data folder; on Web it is a browser download.

Nothing is sent automatically.

The summary contains:
- build SHA, engine and renderer;
- OS, GPU name, window and screen size, FPS, memory and node count;
- settings (graphics preset and per-bus volumes);
- progress counts: playtime, chapters, discoveries, Guardians, capsule, difficulty, raid mode, bag/locker counts,
  rounded position;
- music/ambience source, voice counts and the number of delivered art slots.

It does not contain save data, the player or world name, or file paths. `Diagnostics4V.leaks()` checks this in
`test_ux_4v`.

## Resolution QA (`tools/qa/ui_resolution_4v.gd`)

Rendered with Xvfb and OpenGL 3, at 800×600, 960×540, 1280×720 and 1920×1080. For each size:
- HUD with an 8-stack bag and a toast;
- HUD with the tracker at 1/3;
- Esc → Settings.

Automatic checks per size:
- `LeftStack`, `RightStack`, `Objective`, `Prompt` and the Menu button lie inside the visible rect and do not
  overlap;
- every early-route bag item has icon art;
- the tracker shows 1/3 with the next Guardian;
- the menu card fits on screen;
- all 8 volume rows can be reached.

Result: **PASS, 0 issues at all four sizes**.

The UI uses `canvas_items` / `expand` stretch with a 1280×720 base:
- 800×600 renders a 1280×960 logical canvas scaled down; text is small but readable, and Settings scrolls.
- 960×540 and 1920×1080 keep the 1280×720 layout.

Screenshots: `docs/screenshots/4v/ui/`.

## Known UI items (not changed in 4V)

- 800×600: the controls hint line at the bottom is dense. Readable, but a smaller-screen variant is a polish item.
- Font: the default project font, unchanged. A licensed display font is **PENDING ART**. It has no asset slot yet
  (batch I has 8 UI icons and 4 VFX sheets only), so a font needs its own licence entry in ASSET-REGISTER-4V when
  chosen.
