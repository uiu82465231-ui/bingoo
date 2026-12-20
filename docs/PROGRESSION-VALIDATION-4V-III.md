# STARLiT — Progression validation (Phase 4V-III)

Everything here was run by an agent (no human playtest). "Real input" = held actions and pushed mouse events through the game's input
pipeline (`tests/support/real_walk.gd`); "rule runtime" = the game's own state API without input. A verified graph is not a played path; each
section says which one it is.

## 1. Fresh Standard route with real input (V3-03) — `tests/qa/test_fresh_progression_4v3_qa.gd`, 13 / 13

A fresh scene (`load_save_on_start = false`): empty bag and locker, no Cores, Standard, 5 bag slots, in the ship, opening not done. No fixture, no granted item,
no state edit. Steps and what happened:

| # | Step (input) | Result | Game time |
|---|---|---|---|
| 1 | WASD down the ship ramp | on the landing | 2.0 s |
| 2 | walk to `cyan_landing_a`, RMB lock, E x2 | +2 Cyan ore | 5.2 s |
| 3 | `cyan_landing_b` | +2 Cyan ore (4) | 15.2 s |
| 4 | back up the ramp, aim at the station, C | 2 cyan -> 1 Battery (before the thorn run) | 19.0 s |
| 5 | walk to the training enemy, RMB lock, hold LMB | defeated in 1.0 s, 0 hits taken, no drop | 31.0 s |
| 6 | thorn passages with the real F key (lamp near thorns) and the cell: `cyan_detour_a` +2, `violet_field_a/b` +2 | no death, HP 5 / 5 | 45.5 s |
| 7 | second Battery; TAB to the Cargo Expansion; C | refused: "Need 3 Cyan ore" (see 1.2) | 61.7 s |
| 8 | E at the locker | ore and violet deposited (bag 5 -> 1, locker 0 -> 4), nothing lost | 62.1 s |
| 9 | through the Frontier Gate to the seed's first discovery `dsc_1_1_0` (chunk (1,1)), E | Abandoned Expedition Cache: +1 Trail ration, +1 Clean water | 94.2 s |
| 10 | K, then L | same bag, locker, claims, deaths, position | 95.0 s |

Totals: **wall clock 95.6 s, game time 95.0 s** (headless runs about real time), **active input 66.7 s, waiting 28.6 s**, distance 288.5 m, items collected 8
(6 cyan, 2 violet), crafted 2 Batteries, enemies defeated 1, deaths 0, equipment upgrades obtained 0 (the Cargo Expansion was refused), lamp presses 6.
This is **not a 30 minute session**: the environment could run one, the scripted route is simply short. Not played: tree cutting, the Restorative Broth, a Guardian
(see GUARDIAN-COMBAT-QA), building, companions. Not a human playtest.

### 1.1 What the unprepared first attempts showed (OBSERVED in the same script, earlier versions)

Going for the thorn-guarded ore with the starting lamp only: the lamp charge (12 s) was 0.0 by game second 31, the thorns then hit once every ~1.2 s while slowing the
explorer, and HP went 5 -> 4 -> 3 -> 2 -> 1 -> 0 over 14 s: **a death, respawn in the ship with full HP, the bag left at the death spot**. The same script with a Battery
crafted first (the order the game teaches: cells, then thorns) finished with HP 5 / 5.

### 1.2 The opening zone's ore budget (measured)

Cyan ore in the landing zone: `cyan_landing_a` 2, `cyan_landing_b` 2, `cyan_detour_a` 2 = **6**. A Battery costs 2, and the lamp needs one to reach the detour and the violet field. The
Cargo Expansion costs 3 cyan + 2 violet + 1 Battery (= 5 cyan). Lamp cell 2 + expansion 5 = **7 > 6**. The game says "Need 3 Cyan ore" and does not say where more is. One more cyan has
to come from beyond the zone (Frontier ore nodes). Not a bug (exploring is the point); recorded as friction F2.

## 2. Resource acquisition (V3-04): data coverage vs runtime coverage

`tools/qa/audit_resources_4v2.py` is **data + string coverage**. The runtime proofs are:

| Resource | Source | Tool | Runtime proof | Restriction |
|---|---|---|---|---|
| aqua_crystal | `uw_aqua_a/b` | none | `test_acquisition_4v3` U: +1 each, charges 2 -> 1; full bag refuses and keeps the charge; empty node says "regenerating", recovers after the timer; save round trip keeps the spent charge | dive gear |
| deepwater_fiber | `uw_fiber_a` (underwater), `ug_l3_fiber_a` (cave L3) | none | underwater: `test_acquisition_4v3` U; cave: `test_phase4k_qa` (not re-run as a per-node proof here) | |
| luminescent_pearl | `uw_pearl_a/b`, `ug_l3_pearl_e` | none | `test_acquisition_4v3` U (underwater) | |
| pressure_shell | `uw_shell_a`, `ug_l4_shell_n` | Underwater mining tool (T gate) | `test_acquisition_4v3` U: refused without the tool, bag and charges untouched; +1 with it | craft the tool: 2 aqua crystal + 1 pearl |
| ancient_alloy | `uw_alloy_a` | Underwater mining tool | same | |
| fruit_forest, water_clean | `route_fruit_a/b`, `route_spring` | none | `test_acquisition_4v3` R: once each, a second gather refused, a full bag refuses and the point stays gatherable; also `test_forest_route` (100 / 0, real input) | |
| ore_cyan, ore_violet | landing and field ore nodes | Basic mining tool | the fresh route above (real RMB + E) | 6 cyan, 2 violet in the opening zone |
| egg_shard | Brood Mother pity | none | `test_2a_rules`, `test_phase4n_qa` (rules) | |
| ore_spore | Spore moon crystal | none | `test_phase2b_scene` (scene, simulated input) | needs the Star Map trip |
| Guardian materials (12) | Guardian first clear / rematch | combat | `test_guardian_real_4v3_qa`: first clear and rematch of all three (real shots), one Core each, rematch materials once, overflow to the unlimited locker | |
| tool-gated closure | all `resources_4j` | starter tools: mining, cutting, harvester T1 | `tools/qa/audit_tool_gates_4v3.py`: with the real starter set (`HarvestState.STARTER_TOOLS`) every non-Guardian resource becomes obtainable; 12 materials are Guardian-only | |

Not proven by a per-node runtime test in this phase: the cave L3 / L4 nodes (covered by `test_phase4k_qa`'s playthrough), creature loot tables, NPC trading, quest rewards.

## 3. Crafting lifecycle (V3-05) — `tests/unit/test_crafting_lifecycle_4v3.gd`, 23 / 23, plus `test_audit_4v3_qa` G and H

| Path | Checks (all with a real `SaveService` round trip) |
|---|---|
| Starter: Battery | refused with 1 ore (nothing consumed); 2 ore -> 1 Battery; refused again with none; after reload 1 Battery, no ore back |
| Upgrade: Weapon T2 | refused without materials; spends 2 ore + 1 Chitin plate once; shot damage 30 -> 52; a second craft refused, materials kept; tier and damage the same after reload |
| Environmental: Basic Rebreather | spends 2 ore + 1 pollen once; max oxygen 100 -> 150; a second craft refused, bonus not doubled; same after reload |
| Guardian armour | refused before the Guardian is beaten; spends exactly its cost; active: -22 % damage, +3 HP; a second craft refused; swapping to Titan armour replaces the bonus; persists |
| Guardian weapon | Venom Pulse: crafted and active (+16 damage, 8 / s venom); persists |
| Effect in play (scene) | Mobility +14 % speed, Titan -5 %, Abyssal +25 % swim, Brood -22 % damage (100 hits of 1 -> 78 HP), Kinetic Shield -15 %; swapping removes them. **These did nothing before the 4V-III fix (4V3-01).** Restorative Broth +3 HP **did nothing before the fix (4V3-06)** |
| Capsule | covered by `test_phase4r_qa` (cancel refund, mid-build save / reload); not re-run with real input here |

## 4. Cross-seed physical traversal (V3-09) — `tests/qa/test_seed_traversal_4v3_qa.gd`, 150 / 150

Seeds 40291, 4242, 777, 12345, 1, 99, 2024, 31337, 8080, 555; a fresh scene per seed; real WASD and Dash.
100 legs per run (10 per seed): ship ramp, gate east with Dash, the z = -3 seam north and south with Dash, three free legs, **three generated features per seed** (30 in all, 7 variants),
K + L position. Per frame: never below y -0.3, no step over 1.2 m (Dash is 0.28), minimap zone follows the chunk (`Frontier (0,-1)` after the seam on all 10 seeds), a blocked leg can walk away.
Result: minimum y 0.00, maximum step 0.28 m, no teleport, no leg stuck for good, the seam crossed on 10 / 10 seeds both ways (one southward return was blocked by a feature, reported, not a failure),
12 of 30 feature legs reached their centre, the others stopped at the feature's walls as designed.
Honesty: the hand-built legacy area (landing, gate, quarry, marsh) is identical on every seed, so legs there test one geometry ten times; only the 30 feature legs and the chunks beyond the gate differ by seed.
Not covered: caves and Mistfall Grotto by walking (rule coverage: `test_phase4u_qa` QA-D BFS on 10 seeds), shorelines and swimming on the other seeds, Beacon travel.

## 5. Four play styles (V3-10): a verified graph, not four played paths

Facts read from data and proven by the runs above. Nothing here forces a factory, a farm, breeding or a companion.

| To reach | Needs | Optional systems it does not need |
|---|---|---|
| Vespara | the starter loadout (Pulse Rifle, 5 HP); won in 6.8 s with it, and an agent that never dodged lost 1 HP | companion, base, factory, farm |
| Kryolith | the starter loadout; won in 10.3 s (2 hits taken); an agent that never dodged died in 9.4 s | same |
| Neravoss | Basic Rebreather (2 cyan + 1 wetland pollen) and Pressure Suit (2 pressure shell + 2 deepwater fiber; the shells need the Underwater mining tool = 2 aqua crystal + 1 pearl, all underwater) | same; **pollen comes from marsh pods that open when moths feed (spore wind) or from a Grow Bed**: event-gated, early in game time |
| Energy Capsule | all three Guardians (2 brood shard, 2 titan shard, 2 abyssal shard, 1 resonant crystal, 1 resonant bio tissue, 1 abyssal resonance tissue) | |
| Better weapons (path B) | Arc Blaster: 3 violet + 2 crystal fragment + 2 Batteries (raw); Plasma Shotgun needs steel plate and Plasma Blade needs refined alloy (**processing machines**); Venom / Crystal / Tidal need the matching Guardian | |
| Companion path (C) | none for any Guardian; a companion is a helper, not a gate (Guardian fights above had none) | |
| Builder path (D) | none for any Guardian; steel plate / refined alloy for two weapons come through processing | |

Not verified: an input-driven playthrough of paths B, C and D. Path A (explorer) is the fresh route above plus the Guardian runs.
