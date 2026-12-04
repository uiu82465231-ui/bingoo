# Creature Habitats (Phase 4L-II)

Six outpost modules, built with Build Mode (B, Tab to the module, E/LMB to place) on the surface or any
underground layer. They use the normal costs (bag + locker), keep-outs and dismantle (U).

| Module | Cost | Effect |
|---|---|---|
| Feeding Station | 2 alien wood, 1 cyan ore | E stocks creature food from the bag (4 stacks). Housed creatures within 9 m eat from it (preferred food first; preferred food adds bond). |
| Companion Rest Pad | 2 fiber weave, 1 alien wood | Resting housed creatures within 6 m recover stamina twice as fast. |
| Creature Habitat | 2 treated timber, 2 fiber weave, 2 cyan ore | Home + work area for 4 creatures. Climate = layer (forest surface, cavern L-1/L-2/L-5, aquatic L-3, thermal L-4; +aquatic next to a Water Condenser). Matching climate: +bond and morale each minute; wrong climate: morale drops. Needed for tier-2 evolution. E opens the Habitat tab; C houses the active companion. |
| Breeding Habitat | 2 treated timber, 2 fiber weave, 2 Lumina sap | Enables breeding (replaces the kit). |
| Advanced Incubator | 2 refined alloy, 1 battery, 1 Lumina sap | +2 incubator slots, built-in aquatic and thermal modules. Removing it never discards an egg (occupied slots stay). |
| Creature Medical Station | 1 refined alloy, 2 Lumina sap, 1 bio filament | Housed creatures within 8 m heal each minute. E = treat all (1 Lumina sap): heals everyone and revives DOWNED (never DECEASED). |

Dismantling a habitat sends its creatures back to the ship and ends their jobs (carried goods go to storage
first). Habitat records (feeder stock, assignments) are saved in `companions_4l2.habitats`.
