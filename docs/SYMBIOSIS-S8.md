# Sprint 8 — Megafauna Symbiosis & Living L-1

Rules: `scripts/game/symbiosis_s8.gd` (`SymbiosisS8`, `state.symb8`, no nodes, integer-ms timers, canonical coordinates).
Scene: `scripts/world/symbiosis_controller_s8.gd` (`ForestLanding.symb_ctl`), `MegafaunaBodyS7` (Titan frame / riding / canopy),
`MegafaunaBrainS7` (lure states), `FrontierController._load_chunk` (monoliths). Tests: `tests/integration/test_sprint8_megafauna_symbiosis.gd`.

## Controls
| Action | Keys |
| --- | --- |
| Drop a cooked meal as bait | **Shift + R** (plain R still eats a trail ration; sim action `bait`) |
| Climb a Canopy Titan | hold **Shift** and walk into one of its legs (S6 free climb), W to climb, mantle onto the back |
| Harvest canopy mushrooms / hint at a monolith / pick up a shard | **E** |
| Down a breached monolith's hidden shaft | **E** at the shaft (to L-1; the way back leads to the same shaft) |

## 1. Canopy Titan climbing, riding and canopy harvest
* `ClimbFrame`: a separate child `StaticBody3D` (Layer 1, group `climbable`; the body itself keeps no world layer, S7 contract):
  four corner pillars (0.9 x 7.0 x 1.3 m at the legs) under a flat deck (top 7.5 m, x ±2.3, z −3.05..3.25, flush with the pillar
  faces so a climber never meets an overhang). Open underneath: 2.8 m between the pillars across, 5 m along.
* Riding: while the explorer stands on the deck (`player_on_deck`: walking, on the floor, over the footprint at deck height) each
  Titan step carries it by the Titan's canonical step `mv` plus the turn of its offset (`last_carry`). Only small wrapped vectors are
  used, so crossing the WorldWrap seam needs no shift of its own (the wrap controller moves explorer and camera together, and the
  Titan is drawn at the image nearest the explorer). A rider is never a stomp target. Walk, dash or climb off at any time.
* Two `s8_canopy` clusters on the back (Interactable `max_height_diff` 1.0 m: unreachable from the ground, so they never take [E]
  from ground objects). E pays 2 Lumina Sap, 2 Spore Dust and 1 Bio Filament (bag, overflow to the ship locker). Each cluster then regrows for
  600 000 ms and is hidden meanwhile. Keys: `<titan loot id>#<cluster>`.
* On defeat the frame loses its layer and the clusters are disabled.

## 2. Campfire bait, the Behemoth's lure charge, Sealed Basalt Monoliths
* Bait (`SymbiosisS8.BAIT_ITEMS`: Mossback Roast, Grilled Skewer, Hearty Broth, Glowroot Stew, Emberpepper Curry; drinks are not bait):
  one meal is used up and dropped 1.6 m ahead. The marker is a meal and an amber ground ring; there is no light and no per-frame
  work. It spoils after 90 000 ms, and at most 2 baits can be out at once. A toast confirms the drop.
* `MegafaunaBrainS7` (species with a `lure` entry: the Basalt Behemoth): when it is not chasing the explorer, the nearest bait within
  30 m (wrapped) makes it roar for 900 ms (`LURED`, telegraph `lure`, ring and toast), then charge at 8 m/s (`CHARGE_BAIT`, straight
  and re-aimed every step). On arrival it eats the bait (`bait_reached`); after 6000 ms it gives up (`lure_timeout`). If the bait
  vanishes, the lure ends (`lure_lost`). An explorer within aggro range is still chased first. The Titan is never lured.
* Sealed Basalt Monolith (`SymbiosisS8.monolith_for(spec, seed)`, deterministic): one is placed in 1 of 2 eligible chunks.
  * Eligible chunks are full Crystal Highlands chunks, off the trail band (cz ≠ 0, no road, not partial).
  * It stands ≥ 20 m from the landing / ship / SafeSpawn core, the Frontier Gate, cave entrances, settlements and dungeon gates.
  * Its spot must pass the Sprint 5 scatter rules: trail band, ponds, the gate approach, settlement doorsteps, clearings, legacy
    props / nodes / wildlife anchors.
  * It stays outside the chunk's Phase 4T feature footprint.
  * It is placed before the chunk's S5 scatter, which keeps clear of it (`avoid_shape`).
  * In the scene, the monolith is skipped where one of the explorer's structures or utilities (beacons included) stands.
  * Every `Rect2.grow(-d)` is size-guarded.

  The default seed gives 14 monoliths in 21 x 21 chunks, none near Beacon A / B, the gate, Kharuun or the landing.
* Intact monolith: a solid, climbable rock (cylinder r 1.4 m). Its E point (`s8_monolith`) only gives the hint "far too hard for
  hand tools; it needs a massive impact".
* When a lure charge passes within 2.6 m (`monolith_hit`), the monolith is breached for good (`SymbiosisS8.breach`):
  * it pays 4 Crystal Fragment, 3 Basalt Core and 1 Violet Ore, with a shake and a burst;
  * the rock becomes rubble around a hidden mine shaft, whose E point (`DigControllerS6.KIND_CAVE`, front = monolith + 2.2 m)
    climbs down to L-1, and the way back leads to it.

## 3. Living L-1
* Only while the explorer is in `underground_l1`, the controller polls four times a second.
* The giants overhead are the Behemoth and Titan territories nearest the surface point above the shaft (`cave.return_pos`), at
  their idle wander position for the current game time. They count within 28 m (wrapped) and are skipped while defeated.
* A rumble every 2600 ms while a giant is overhead: a low SFX, plus a ceiling shake through `MegafaunaControllerS7.add_shake`. It
  only moves the camera when Settings → Screen Shake is on.
* Shards: every 30 000 ms a rumble shakes 1–2 Fallen Crystal Shards loose, capped at 6 per shaft.
  * A shard spot must have floor at foot level and be inside a cave room.
  * It stays ≥ 1.6 m from every other E point (ladders, shafts, exits) and from the layer's entry and exit.
  * It needs room for the shard.
  * At most 4 shard nodes exist at once. E picks one up for +1 Crystal Fragment.
  * Shards are not saved; leaving L-1 clears them.

## SaveV3 block `symbiosis_s8` (optional, strict)
`{version: 1, canopy: {key: ms}, breached: ["cx:cz:m8"], baits: [{id, item, pos: [x, z], left_ms}], bait_seq, tremor_cd_ms,
shard_cd_ms, shards: {shaft: n}, stats: {harvests, breaches, lures, tremors}}`. Written only when not default.

Refused:
* unknown or missing fields;
* fractional, negative or over-range timers;
* bait items that are not cooked meals;
* baits outside the world, or with an id above `bait_seq`;
* malformed monolith keys;
* shard counts over the cap;
* fewer breaches than breached monoliths.

Older saves have no block, which means nothing harvested or breached and no baits.

## Performance guardrails
* No dynamic lights on bait, shards, canopy clusters or monoliths.
* No `_process` on idle props: the controller is one node and only polls in L-1.
* Bait and shard meshes are built before they enter the tree and are too small to occlude.
  `OcclusionFadeController._on_node_added` ignores such meshes, so they never trigger a rescan.
* The Titan frame is the only moving Layer-1 body. It is open underneath, and other creatures' ground probes (≤ 3 m) never reach its
  7.5 m deck.
