# STARLiT — Animation System (Phase 4V)

## Principle

Gameplay timing never comes from animation. Hits, harvest progress, Guardian telegraph windows and weak points
are driven by physics delta and state (AGENTS rule). Animation only follows state, so delivering new frames can
change how a move looks but never what it does.

## Explorer (`PlayerVisual`)

| Source | When | Scale |
|---|---|---|
| `slot:player.explorer` | the delivered 96×96 sheet exists (`AssetLibrary4V.sheet_frames`) | slot `pixel_size` 0.0149 |
| `4d` (today) | otherwise: `assets/sprites/animations_4d/explorer/<state>_<nn>.png` | 0.0084 |

`anim_source` and `anim_pixel_size` say which source is in use.

**States in the slot:** idle 4, walk 6, dash 4, shoot 4, melee 6, mine 6, cut 6, harvest 6, swim 6, climb 6,
mount 4, hit 2, down 2, revive 3. The 4D set has idle, walk, dash, shoot, mine, swim, climb, hit, down and revive.
The 4V-only states (cut, harvest, melee, mount) are used only when the delivered sheet contains them. With the 4D
set, cutting and harvesting keep the `mine` frames.

**Action poses:**
- `set_override(&"mine")` is used for mining, cutting and harvesting.
- With a delivered sheet, `mine` maps to `cut` or `harvest` from the tool family (`set_tool(tid, family)`).
- The held tool (`HeldTool` sprite, slot `tool.<id>`, fallback `tools_4u/<id>.png`) is shown only with a
  delivered sheet. The 4D mine frames already paint a pick, so overlaying a tool would draw two.
- The tool is the best owned tool of that family (`HarvestState.best_tool_id`).

**Held weapon:**
- slot `weapon.<id>`, an 80×32 sprite at pixel size 0.006 when delivered;
- otherwise the 4U 40×16 sprite at its old scale;
- the weapon shows only in `WEAPON_HELD_STATES` (idle, walk, shoot, dash) and is hidden in every other pose.

**Frame rates** (`ANIM4D_FPS`): idle 4, walk 10, dash 14, mine 11, shoot 12, swim 8, climb 8; the 4V-only states
cut, harvest, melee and mount run at 10; any other state at 6. The combat sprite uses the same pixel size as the
body, so mixed sources never show two scales at once.

## Lumen (`PetController`)

Slot `companion.lumen`, 96×96. States: idle, follow, curious, discovery, happy, alert, work, skill, rest
(4 each), hit 2, critical 2, recovery 3. Pivot (48, 70).

Until the sheet is delivered, Lumen uses its 4D frames at 0.0072 (`anim_source == "4d"`).

## Guardians (`GuardianBoss`)

Slots `guardian.<id>.<pose>`, 384×384: idle_01, idle_02, telegraph, attack, enraged, defeated.
- A Guardian uses delivered poses only when **all six** exist. Otherwise it keeps the complete night-pack set
  (224 or 256 px at 0.014).
- Prop pivot: (192, 360) for slot art, (112, 176) for the night pack.

Telegraph shapes (`ActionJuice.spawn_guardian_telegraph`), timing, hitboxes, weak points and rewards are untouched.

## Companions / evolution

`CompanionController.form_texture` uses the slot `evolution.<form_id>` (36 forms) when delivered, else the 4L-II
form sprite, else the base sprite with the branch tint.

## Fallback by stable id

Every caller asks by slot id. Missing art never errors:
- `texture()` returns the fallback or `null`;
- `sheet_frames()` returns `{}`.

`AssetLibrary4V.pending` lists the ids the running game asked for that are not delivered.

## Validation

- **Import time:** `tools/art/import_assets_4v.py` checks layout, empty and duplicate frames, and pivot drift
  per state.
- **CI:** the `--self-test` and the regenerated-table diff check.
- **Runtime:** `test_asset_pipeline_4v` (20 checks) writes synthetic delivered sheets under `user://test_saves`. It
  verifies:
  - state slicing and frame regions;
  - the explorer, Lumen and weapon switching to delivered art at the slot scale;
  - the tool family mapping to cut / harvest poses;
  - the tool overlay rule;
  - incomplete Guardian sets being ignored;
  - the fallback afterwards.
- **QA:** `test_phase4v_qa` QA-A..D.

## PENDING ART

Every animation sheet in batches A, C, D and I is **PENDING ART**. The game shows the 4D frames, the 4U weapons,
the 4L-II forms and the night-pack Guardians.
