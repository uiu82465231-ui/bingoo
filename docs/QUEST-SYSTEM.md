# Quest System (Phase 4O)

Rules: `scripts/game/quest_state.gd` (`state.quests`). Save: SaveV3 optional block `quests_4o` (strict).
UI: Quest Journal [F2] (categories, detail, Track / Abandon / Claim), HUD tracker beside the minimap,
dialogue offers and turn-ins.

## Lifecycle

AVAILABLE → ACCEPTED → IN_PROGRESS → COMPLETED → CLAIMED, or FAILED (abandoned, or a `defend` objective lost; a
failed quest can be taken again). With no record a quest is AVAILABLE when its prerequisites are CLAIMED and the
faction tier is met, else LOCKED (not saved).

## Objective types (12)

talk, deliver, collect, defeat, scan, explore, craft, build, capture, dungeon, defend, boss.

- Event-driven while active: talk, defeat, craft, capture, defend.
- Predicate-driven (read from the world every 500 ms, so **old saves get credit**): collect/deliver (bag; deliver
  consumes on claim), scan, explore (settlements and dungeon gates), build (outpost and defense buildings),
  dungeon (cleared), boss (Vespara, Kryolith, Neravoss, AETHRON, nav core), capture "any".
- Claim is atomic: the reward is test-added to a copy of the bag first.

## Content (46)

- 12 main (auto-accepted when unlocked; auto-claimed when they have no delivery):

| Step | Quest | Giver | Objectives |
|---|---|---|---|
| 1 | Rescue Lumen | — | talk Lumen |
| 2 | First Contact | Elder Thal Verdane | reach Verdari Grove, talk |
| 3 | The Trade Road | Vex Karrow | reach the Ashen outpost, deliver 3 Cyan ore |
| 4 | Roots of the Past | Thal Verdane | clear the Sanctuary of Lost Roots |
| 5 | Forge Alliance | Chief Brak Ironvein | reach the Forgehold, deliver steel plates |
| 6 | The Broken Foundry | Brak Ironvein | clear the Broken Foundry |
| 7 | Guardian of the Brood | — | defeat Vespara |
| 8 | Tides of Memory | Sage Sora Tidewell | reach Nymari Haven, clear the Drowned Observatory |
| 9 | Three Hearts of the Planet | — | defeat Kryolith and Neravoss |
| 10 | The Silent Archive | Sora Tidewell | clear the Silent Archive, defeat AETHRON |
| 11 | Ashen Threat | Gorr Scorch | build a turret, survive a raid |
| 12 | The Next Sector | — | activate the nav core (Cinder Spire unlock unchanged) |

- 20 faction quests (5 per faction, some gated by tier), 8 repeatable (cooldown on game time), 6 exploration.
- The nav core / Cinder Spire unlock is never gated by quests.
