# Base Defense (Phase 4O)

Rules: `scripts/game/defense_state.gd` (`state.defense`, SaveV3 `defense_4o`). Scene:
`scripts/world/defense_controller.gd`. Buildings are outpost modules (`OutpostState.DEFENSE_ORDER`, merged from
civilization_4o.json "defenses"): Build Mode [B] → [9] category **Defense**, surface only, X dismantles (refund).

## Buildings (10)

| Building | Role | HP | Power | Notes |
|---|---|---|---|---|
| Barricade Wall | block | 60 | — | 2 × 0.5 m collider |
| Barricade Gate | gate | 50 | — | |
| Pulse Turret | turret | 40 | 8 W | range 9, dmg 2, 1.0 s, 10 shots/pack, 40 max |
| Heavy Cannon | turret | 70 | 16 W | range 11, dmg 5, 2.2 s, needs a Defense Core |
| Spike Trap | trap | 30 | — | dmg 2 to raiders on it, 1.5 s |
| Shield Pylon | shield | 50 | 20 W | halves damage to defenses in 4 m |
| Sensor Mast | sensor | 25 | 4 W | +15 s raid warning |
| Repair Station | repair | 40 | 6 W | +2 HP/s to defenses in 6 m |
| Ammo Depot | ammo | 40 | — | holds 60 packs, refills empty turrets in 8 m |
| Rally Beacon | rally | 25 | 2 W | raiders march on it (base anchor) |

- Power: a charged Power Unit (4H) in its radius; powered defenses draw from it while raiders are on the field.
- Turrets fire only with power + ammo + line of sight (ray on the world layer) at enemies passing the filter
  ("Raiders & machines" or "Everything"; friendly factions are never shot on the default filter). E loads ammo
  packs, or cycles the filter when full; any damaged building takes a Repair Kit (+40 HP). Broken buildings stay.
- Companions in Guard mode attack raiders within 7 m of the explorer.

## Raids

IDLE → WARNING (30 s + sensor) → APPROACH (20 s) → ASSAULT (≤ 90 s) → RETREAT (8 s) → RECOVERY (60 s) → COMPLETED → IDLE,
with an 8 min game-time cooldown. Waves: 2 scouts → +1 marksman → +1 heavy. Raiders spawn on three lanes 14 m from
the anchor, chase the explorer when close and otherwise hit the nearest standing defense. All down = won (`defend`
objective +1); assault timer out = lost (defend quests fail). Raider kinds + HP are saved: a reload mid-raid
restores the same raid. Scheduled when "Ashen Threat" is active and a turret is built, or after the Archive quest while
the Ashen are Distrusted or worse.

## Patrols

Burnt Road (62, 6), Slag Ridge (96, −10), Ash Wallow (58, 30): Ashen squads stream in within 30 m; a wiped
squad returns after 5–7 min of game time. Patrols roam only after the Ashen Trading Outpost has been discovered
(`DefenseState.patrols_active`, main step 3): a fresh explorer at the Frontier gate meets wildlife, not raiders
(found by the 4N QA regression: the Burnt Road squad killed the explorer at (52, 13) before this gate).
