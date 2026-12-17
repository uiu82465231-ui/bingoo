# Sprint 10 — Cozy Field Journal, Scan Mode & World Circumnavigation

| Part | Where |
| --- | --- |
| Rules | `scripts/game/journal_s10.gd` (`JournalS10`, `state.journal10`; no nodes, integer-ms timers, WorldWrap math) |
| Scene | `scripts/world/journal_controller_s10.gd` (`ForestLanding.journal_ctl`) |
| Window | `scripts/ui/field_journal_panel_s10.gd` (`FieldJournalPanelS10`) |
| Waystone hook | `FrontierController._load_chunk` |
| Map marker | `WorldMap4T.waystone_marker` |
| Tests | `tests/integration/test_sprint10_journal_circumnav.gd` |

## Controls
| Action | Key | Why this key |
| --- | --- | --- |
| Scan Pulse | **[`]** (backquote, left of 1; sim action `scan_pulse`) | Every letter and digit already has a job: J = Codex, V = dive, F = flashlight, E / I / M / C / K / R / Shift+R / Esc. The pulse never uses [E]. |
| Field Journal | **[F1]** (sim action `toggle_field_journal`) | Same style as the 4O windows on F2 / F4. |
| Close the journal | **[Esc]**, **[F1]** or **X** | One layer only: the Esc menu does not open underneath. |
| Touch the Antipodal Waystone | **[E]** at the stone, or walk within 6 m | |

## 1. Field catalog (`JournalS10.catalog()`)
The catalog is built from the live tables, so it never drifts from the game:
* **Megafauna:** `MegafaunaS7.SPECIES` (size, biomes, temperament, symbiosis hints, drops).
* **Wildlife:** the `survival_s3.json` fauna (description, day / night habits from `night`, drops).
* **Flora & Geology:** `DestructibleWorldS5.KINDS` (Giant Root Tree, Root Forest Tree, Glowcap Tree, Shardpine, Glowberry Bush,
  Cyan / Violet Ore and Crystal Outcrops). Rock, boulder and basalt outcrop share one entry, "Basalt Rocks". The catalog also
  lists the Sprint 6 Cave Hill and the Sprint 8 Sealed Basalt Monolith.

That makes 20 entries: 3 megafauna, 6 wildlife and 11 flora & geology. `entry_for_kind()` maps S5 / decor kinds and
`s8_monolith` to their entry.

### Scanning
* `record_scan(id, bag, locker)` counts each scan per entry and starts a 1200 ms cooldown.
* The first scan of an entry pays a small bonus of **existing** items: Megafauna 1 Luminous Tissue, Wildlife 1 Bio Filament,
  Flora 1 Spore Dust. The bag fills first; any overflow goes to the ship locker. No new item ids exist (the Step 50 graph is
  unchanged).
* Survey points are 30 / 15 / 10 per scanned entry. They are derived from the scans, not saved.

### Choosing a target (`pick_target`)
* A target must be within range on the ground plane: megafauna 32 m, wildlife 16 m, flora 10 m.
* Range is measured with `WorldWrap.wrapped_delta`, so a target across the world seam counts.
* Among targets in range, priority goes to:
  1. entries not scanned yet,
  2. then the rarer category (megafauna, then wildlife, then flora),
  3. then the nearest target.

## 2. Scan Pulse and the Planet Loop (scene)
* **Where it works:** only on the home planet's surface. It does not work aboard, underground, in dungeons or on the moon.
* **Targets** come from these sources:
  * group `megafauna_s7` (canonical `canon_pos`);
  * group `fauna_s3`;
  * resident Frontier chunks: S5 props that are not felled, `DecorS5_*` Cave Hills and S8 monolith nodes. Chunks whose canonical
    centre is beyond reach are skipped.
* **The ring** is a flat `TorusMesh`. It is built once at setup and only shown and scaled for 0.7 s, so no node is added per
  pulse and the occlusion fade never rescans.
* **Feedback:** a soft chime, plus a discovery toast. The toast never shows while a modal or menu is open.
* **[E] is untouched:** the interact target and hit counters don't change.
* **Bands:** the explorer's band is updated only when its Frontier chunk changes (`sector_updates`). Standing still costs nothing.
  * `sector_of(pos)` measures from the landing (0, 0, 9) with `wrapped_delta`.
  * Each axis has 8 bands of 258 m. Band 0 is centred on the landing; band 4 is the far side.
* **Milestones:** `antipode_reached` means the Antipodal Waystone was reached. `circumnav_complete` means every band along x
  (or along z) was visited and the explorer came back to band (0, 0). Each fires once, with a toast and an autosave.

## 3. Antipodal Waystone
* `JournalS10.waystone_site(fs)` is deterministic and cached per seed. It searches chunk rings around the antipode, wrapped:
  `LANDING + (WIDTH / 2, HEIGHT / 2)`. It keeps the nearest spot that:
  * lies in a chunk with a full floor, no road and no Sealed Basalt Monolith;
  * passes `DestructibleWorldS5._spot_ok`: trail band, pond, cave mouth, gate approach, settlement doorsteps, civ clearings,
    legacy props / nodes / wildlife anchors, and every `Rect2.grow(-d)` size-guarded;
  * stays outside the chunk's 4T feature footprint.

  The default seed gives chunk (63, -63), spot (1056.3, -1005.9), about 29 m from the antipode and about 1430 m from the
  landing, Beacons A / B and the Frontier Gate.
* `_load_chunk` adds `JournalS10.waystone_avoid` to the chunk's S5 keep-out before the scatter, then builds `WaystoneS10`:
  * a low-poly basalt obelisk with a honey crystal cap and four rune stones;
  * an S5 glow surface, so the S9 weather glow applies;
  * no collider, so it never blocks a path, and no light;
  * an [E] point of kind `s10_waystone`.
* The World Map (Surface) draws a honey star once the waystone is reached.

## 4. Field Journal window ([F1])
* **Look:** the Canopy look (oak frame, parchment board, honey tab buttons).
* **Tabs:** `JournalTab_megafauna`, `JournalTab_wildlife`, `JournalTab_flora_geology` and `JournalTab_loop`, each showing
  progress (e.g. 2/3).
  * A locked card is "???" plus a habitat hint.
  * A scanned card shows name, scan count, description, size / habitat / temperament, tips and drops.
  * The Planet Loop tab shows the two 8-band rows (`JournalLoopX_n`, `JournalLoopZ_n`), the antipode status and the
    Circumnavigator badge.
* **Modal behaviour:**
  * It is a blocking modal: `acquire_modal(&"field_journal")`, so `combat_paused()` / ModalFreeze apply.
  * It is listed in `ForestLanding._active_modal_root()`, so keyboard focus starts on its first control and is released on
    close.
  * Its `handle_input` runs in the `_handle_input` modal chain before the Esc-menu fallback. While it is open it consumes every
    key.
  * [F1] only opens it when no other modal is open.

## SaveV3 block `journal_s10` (optional, strict)
`{version: 1, scanned: {entry_id: count}, sectors_x, sectors_z, antipode_reached, circumnav_complete}`. It is written only when
not default (any scan, band or milestone).

Refused, and the whole save with it:
* unknown or missing fields;
* unknown entries;
* counts that are fractional or outside 1..999999;
* band masks outside 0..255;
* non-bool flags;
* `circumnav_complete` without a full band mask on either axis.

Older saves load an empty journal.

## Performance guardrails
* 0 `OmniLight3D` / `SpotLight3D`.
* No node per pulse; the ring and the panel are built at setup.
* The idle cost per frame is one chunk-coordinate compare. A distance check runs only within 1 chunk of the waystone.
* The waystone has no collider, so the Web QA routes (Beacons A / B, Frontier road, Kharuun, Frontier Gate) are untouched;
  it stands about 1.4 km away from all of them.
