# NPC AI (Phase 4O)

16 NPCs, 4 per settlement, covering 12 roles: elder, merchant, smith, grower, guard, scout, scholar, healer,
miner, fisher, engineer, smuggler. Actor: `AnimatableBody3D` capsule (world layer), painted sprite
(`assets/sprites/starlit_4o/npc_<faction>_<role>.png`), name tag, `Interactable` kind `npc_talk`.

## States

IDLE, WALK, WORK, TRADE, TALK, REST, SHELTER, ALERT, DEFEND, RETURN.

`CivilizationState.routine(npc, day_frac, raining, alert)` is a pure function of the planet clock (4N world clock),
the weather and the settlement alert, so routines never need saving and never drift after a reload:

| Day fraction | Default | Merchants |
|---|---|---|
| 0.00 | REST at home | REST |
| 0.18 | WORK at the work spot | WORK |
| 0.46 | TALK at the social spot | TALK |
| 0.56 | WORK | TRADE (shop open) |
| 0.82 | IDLE at the social spot | IDLE |
| 0.92 | REST at home | REST |

- Rain (4N weather) → SHELTER at home unless resting or trading.
- Alert (raid nearby / hostile explorer) → guards, scouts, miners, smiths DEFEND at work; others ALERT at home.
- When the goal spot changes the NPC WALKs (RETURN when heading home); a blocked straight line routes through
  the plaza centre. TALK while the explorer is in dialogue with them (they stop and face the explorer).
- Activation: NPCs only tick in active settlements.

## Dialogue

E opens `DialoguePanel` (modal; Esc goes back from Trade or closes): portrait, name, role, faction + tier,
a line by role/tier, then options — Ask about the settlement (lore), Trade (merchants), quest offers / turn-ins,
Goodbye. Meeting an NPC counts for `talk` objectives.
