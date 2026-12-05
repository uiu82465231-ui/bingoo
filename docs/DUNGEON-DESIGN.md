# Dungeon Design (Phase 4O)

Rules: `scripts/game/dungeon_state.gd` (`state.dungeons`, SaveV3 `dungeons_4o`). Scene:
`scripts/world/dungeon_controller.gd`. Enemies: `scripts/world/enemy_4o.gd`.

| Dungeon | Faction | Gate | Zone origin | Rooms |
|---|---|---|---|---|
| Sanctuary of Lost Roots | Verdari | (40, 26) | (0, −200, 0) | entry · light (3 mirrors) · fight (Ancient Defender) · pressure (3 plates) · reward |
| Broken Foundry | Kharuun | (74, −18) | (80, −200, 0) | entry · power (3 relays) · fight (2 Security Drones) · repair (2 parts) · reward |
| Drowned Observatory | Nymari | (84, 22) | (160, −200, 0) | entry · crystal (3) · fight (Crystal Warden) · light (2 mirrors) · reward |
| Silent Archive | — | (98.5, 12) | (240, −200, 0) | entry · power (4) · fight (Defender + Drone) · crystal (4) · pressure (4) · reward; sealed until "Three Hearts of the Planet" |

## Layout

Rooms 12 × 10 m in a row along +x (16 m apart), 3 m corridors, a door at each room's exit that opens when the room is
solved (collision disabled + hidden). An exit portal in the entry room. Themes: roots (green), foundry (ember),
observatory (cyan), archive (violet); one omni light per room.

## Puzzles (5 types)

| Type | Interaction | Solved when |
|---|---|---|
| Light | E rotates a mirror 90°; the beam runs up to the first mis-turned mirror | every mirror on its target (beam reaches the receiver) |
| Crystal | E turns a crystal; its right neighbour turns too | every crystal faces N |
| Power | E flips a relay and both neighbours | every relay lit |
| Pressure | walk onto plates; a wrong plate resets | the mural's glyph order (SUN / MOON / ROOT / TIDE) completed |
| Repair | E picks up spare parts, E at the machine installs them; a Repair Kit replaces a missing part | all parts installed |

Start states are hashed from the dungeon/room ids, are never already solved and are always solvable (built by
applying moves to the solved state; the unit suite solves every room through the public moves).

## Rules

- Doors gate everything: a puzzle behind a closed door cannot be worked; fight kills are bit flags, so a reload
  never respawns a kill and solved rooms stay solved.
- The reward chest pays once (atomic; full bag refuses) and marks the dungeon cleared → `dungeon` objectives.
- Inside: surface systems off (`GameState1B.in_dungeon()`), saves reload inside, death drops the Beacon at the gate.
