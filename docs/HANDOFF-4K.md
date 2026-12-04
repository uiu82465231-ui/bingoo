# STARLiT — Phase 4K Handoff & Phase 4L Companion Readiness

## 1. Delivered Scope (Phase 4K)

Phase 4K delivers the complete **5-Layer Underground World, Procedural Cave Generator, Destructible Terrain, Underground Survival, Underground Infrastructure & Mining Elevator Network, L-5 Forgotten Civilization Ruins, AETHRON Miniboss, Multilayer Map (`[M]`), and 56-Sprite Transparent Semi-Pixel HD-2D Art Pack**.

### Key New & Updated Files
- **Core Rules & Generation**:
  - `data/definitions/underground_4k.json` — 6 layers, 5 destructible walls, 11 new creatures (with Phase 4L companion metadata), Aethron boss stats.
  - `scripts/game/cave_generator.gd` (`CaveGenerator`) — Deterministic 5-layer room+corridor generator, merged bedrock perimeter walls, 2.0m grid BFS connectivity verifier.
  - `scripts/game/underground_state.gd` (`UndergroundState`) — Pure-rules layer state, Fog of War, destructible wall HP/deltas, underground gear, L-5 ruins & Aethron state, hazard ticks, SaveV3 `"underground_4k"`.
  - `scripts/game/outpost_state.gd` & `scripts/world/outpost_controller.gd` — Multi-layer `layer_id` support, 7 underground infrastructure modules, underground placement & keep-out validation, same-layer Power Relay, Shelter safe zone, 2-way Mining Elevator travel.
- **World Actors & Controllers**:
  - `scripts/forest/destructible_wall.gd` (`DestructibleWall`) — Solid collider wall with intact/cracked textures, tool-tier gating, RMB lock labels, full-bag loot-pod safety.
  - `scripts/world/aethron_boss.gd` (`AethronBoss`) — L-5 miniboss (Energy Beam, Shockwave, Defense Drones, Energy Shield, 1.75x Weak-Point Exposure, HUD BossPanel, permanent defeat).
  - `scripts/world/underground_controller.gd` (`UndergroundController`) — Single-active-layer streaming, L-1..L-5 world construction, creature AI, L-5 ruins & Aethron lifecycle, timed excavation, layer travel.
  - `scripts/world/cave_controller.gd`, `scripts/world/harvest_controller.gd`, `scripts/world/forest_landing.gd`, `scripts/player/player_controller.gd`, `scripts/player/click_orders.gd` — Strict cross-layer isolation, L-1 doorway compatibility, L-3 local `[V]` diving, `[N]` O2 canister.
- **UI & Navigation**:
  - `scripts/ui/hud_1b.gd` — Contextual `UndergroundPanel`, 19 new 4K item icons, Aethron BossPanel support.
  - `scripts/ui/minimap_widget.gd` — Multilayer Fog of War minimap with rooms, water, walls, shafts, elevators, depth label.
  - `scripts/ui/phase4j_ui.gd` — 4th tab `[M] Underground Map` with layer selector (`L-1..L-5`), Fog of War room canvas, elevator/ruins/Aethron status.
- **Art Assets**:
  - `tools/art/generate_phase4k_assets.py` — Reproducible Semi-Pixel HD-2D sprite generator producing 56 crisp transparent PNGs across `assets/sprites/underground_4k/`, `assets/sprites/outpost/`, and `assets/sprites/resources_4j/`.
- **QA & CI**:
  - `tests/qa/test_phase4k_qa.gd` (235 assertions) + `tests/web/web_playthrough_4k.mjs` (6 assertions) integrated into `.github/workflows/deploy-playtest.yml`.

## 2. SaveV3 Schema Compatibility

- New optional top-level SaveV3 block: `"underground_4k"` (`UndergroundState.to_dict()`).
- Optional per-structure field in `"outpost"`: `"layer_id"` (omitted for `"surface"` structures for 100% backwards compatibility with pre-4K SaveV3 snapshots).
- All SaveV1, SaveV2, and pre-4K SaveV3 files load cleanly without errors; pre-4K mid-cave saves auto-map cleanly to `underground_l1`.

## 3. Owner Playtest Route (Quick Walkthrough)

1. Open the live game URL and walk east to the **Surface Cave Mouth** at `(46, 0, -0.5)` inside Frontier `(0,0)`.
2. Press `[E]` to enter **L-1 Luminous Caverns (`-40m`)** — observe the contextual Underground HUD, Fog of War Minimap, and 3 destructible passage walls.
3. RMB-lock and `[E]/[LMB]` excavate the **East Soft Sediment Wall** (T1 Mining), explore the Crystal Alcove, then open `[M]` to inspect the **Multilayer Underground Map**.
4. Craft **Portable Air Filter**, **Enhanced Explorer Lamp**, **Thermal Protection Module**, and **Emergency Oxygen Canisters (`[N]`)** in `[O]` Crafting Workbench.
5. Descend through **L-2 Ancient Root Network (`-80m`)**, **L-3 Subterranean Wetlands (`-120m`, press `[V]` in lakes to dive near O2 vents)**, and **L-4 Abyssal Mineral Depths (`-160m`)**.
6. Press `[B]` underground to build an **Underground Shelter**, **Portable Light Beacon**, **Air Purifier**, **Underground Power Relay**, and **Mining Elevator** — use `[Tab]` + `[E]` at the Elevator to jump between Surface and discovered layers.
7. Descend to **L-5 Forgotten Civilization (`-200m`)**, activate both Ancient Power Switches, repair the Energy Conduit to unseal the Vault, RMB-lock & defeat **AETHRON — The Forgotten Sentinel**, and claim the **Ancient Technology Core**!

## 4. Phase 4L Companion System Readiness

Phase 4K intentionally lays the data and gameplay groundwork for **Phase 4L (Taming, Companions & Evolution)**:
- All **11 underground creatures** in `data/definitions/underground_4k.json` already define `tameable`, `preferred_food`, `temperament`, `habitat`, `companion_role`, and `evolution_requirements`.
- **Ancient Technology Core** (`ancient_technology_core`) and L-5 builder archives establish the progression hook for advanced companion/base tech in Phase 4L.
- `UndergroundController` isolates creature spawning & AI cleanly per layer so Phase 4L companion-following & taming mechanics can plug directly into `WildlifeBody` and `GameState1B` without rewriting cave geometry or SaveV3.
