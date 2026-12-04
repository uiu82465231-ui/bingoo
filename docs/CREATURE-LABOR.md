# Creature Labor (Phase 4L-II)

A housed creature (Creature Habitat) can take one of 9 base jobs it is able to do
(`CompanionState.jobs_of`: species roles + every branch tier reached). Work runs on logical state in whole
milliseconds (`CompanionAdvanced.tick_ms`, called from `GameState1B.tick`), so it keeps going when the
chunk is not loaded.

| Job | Works at | Cycle | Result |
|---|---|---|---|
| Miner | Field Storage | 40 s | cyan ore, cyan ore, basalt core (round robin) |
| Harvester | Field Storage | 40 s | Lumina sap, bio filament |
| Lumber Worker | Field Storage | 45 s | alien wood |
| Transporter | processors | 20 s | machine output → storage first, else one recipe batch storage → machine |
| Processor Assistant | processor | continuous | +35 % machine progress while powered |
| Farmer | Grow Beds | 30 s | waters dry beds, harvests ripe ones into storage |
| Water Carrier | Water Condenser | 30 s | clean water → storage |
| Guard | its habitat | — | stands guard (GUARDING) |
| Research Assistant | its habitat | 90 s | research points; every 3 points an OBSERVED species becomes SCANNED |

Work area: same layer as the home habitat and within 14 m of it (`work_radius_m`). Storages are Field
Storage, Underground Shelter and Emergency Supply Locker.

**The loop:** Miner → Field Storage → Transporter → Alloy Furnace (`smelt_alloy_cyan`: 2 cyan ore + 1
basalt core) → Transporter → Field Storage (Refined Alloy). Nothing is created twice: items are removed from
one inventory and added to another in the same step. If storage is full the yield stays carried
("Storage Full") and is delivered later — never lost.

Statuses shown in the Work tab, the roster and above the worker: Working, Transporting, Resting (stamina
low; resumes at 60 %), Hungry (food 0 and no feeder in reach), Waiting for Materials, Storage Full,
No Accessible Target, Power Offline (assistant on an unpowered machine), No Habitat, Guarding, Researching.
Every finished cycle costs stamina (trait `efficient` lowers it) and gives work XP.

Recalling, storing, setting active or a death ends the job. The 4L "base work" (Mining/Logging/… straight
into the ship locker) still exists for creatures at the ship.
