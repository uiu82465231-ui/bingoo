# Guardian Combat Overhaul — Phase 4W-01B

Branch `claude/starlit-phase-4w-guardian-combat`, built from `claude/starlit-phase-4w-weapon-foundation` @ `0cdb173`.
Weapon pipeline (WeaponCombat4W, 4W-01A) is unchanged; the Guardians' side of the fight was rebuilt.

## 1. Architecture

| Piece | File | Role |
|---|---|---|
| Attack data | `data/definitions/guardian_combat_4w.json` | 9 attacks, per-phase patterns, gaps, difficulty profiles, global rules (hit grace 0.9 s, max 8 hazards) |
| Attack rules (pure) | `scripts/game/guardian_attacks_4w.gd` (`GuardianAttacks4W`) | scheduling, scaling, shapes (circle / ring / fan / rect), hit tests, tracking, zone placement, escape points, walkability grid, lane length |
| Ground markers | `scripts/world/guardian_telegraph_4w.gd` (`GuardianTelegraph4W`) | one marker per shape, built from the same shape dictionary the hit test uses |
| Guardian | `scripts/world/guardian_boss.gd` (`GuardianBoss`) | lifecycle, attack instances, hazards, arena grid, diagnostics (`danger_zones()`, `combat_report()`) |
| Arena / rewards / rematch | `scripts/world/guardian_controller.gd` | arenas, pedestal / altar, rematch confirmation |
| Explorer | `scripts/player/player_controller.gd` | `apply_current()` (bounded push), `last_hit_from` diagnostic |
| Pause | `scripts/world/forest_landing.gd` | `combat_paused()`: menu, Star Map, modal UI, window focus lost |

Guardian entity IDs (`vespara`, `kryolith`, `neravoss`), save fields and reward rules are unchanged.

### Lifecycle (requested names -> `GuardianBoss.BossState`)

| Requested | State | Notes |
|---|---|---|
| IDLE | DORMANT | at home; walking into the arena -> AWAKENING (grid scanned) |
| ENGAGE | AWAKENING -> COMBAT | 0.8 s intro, first attack after 1.0 s |
| SELECT_ATTACK | COMBAT | closes to `keep_distance_m`; when the gap ends, `pick_attack(phase, cursor, dist)` takes the next in-range entry of the phase pattern (deterministic, cursor-based) |
| TELEGRAPH | TELEGRAPH | marker(s) on the ground + cue sound + name label; tracking attacks turn for `track_frac` of the telegraph, then lock (border turns bright) |
| EXECUTE | ATTACKING | each shape is live only during its window; one hit per attack instance; zones become hazards |
| RECOVER | RECOVERING | "RECOVERING" label; after a heavy attack "WEAK POINT OPEN!" + glowing weak-point marker |
| WEAK_POINT_EXPOSED | RECOVERING with `weak_point_open` | only after heavy attacks; the 1.75x multiplier is applied once in `WeaponCombat4W.guardian_hit` |
| PHASE_TRANSITION | ENRAGED | at 70 % / 35 % HP; cancels the attack in progress (nothing lands), 0.95 s, then 0.6 s gap |
| DISENGAGED | RESETTING | explorer leaves the arena (+2.5 m), goes down, or (Neravoss) is not diving: attack and hazards cleared at once, Guardian walks home, HP restored |
| DEFEATED | DEFEATED | attack, hazards, Venom cleared; physics stopped; pedestal / altar logic as before |

Rules that hold in every state: a telegraph always precedes damage; an attack instance hits at most once; a shared 0.9 s
grace stops two overlapping sources from landing back to back; hazards are capped at 8 (oldest removed first) and are
children of the Guardian (freed with it, on reload, on reset, on defeat); nothing ticks while the encounter is paused.

### Arena walkability grid

Each encounter scans its arena once (0.5 m cells, a 0.45 m sphere at body height against the world layer). It is used for:
- **lanes** (Claw Rush, Resonance Beam, Tidal Charge, Current Surge) stop at the first wall / spire / rock; the marker is
  built (and rebuilt while tracking) with that length, so the drawn lane is the hit lane;
- **zone layouts** (Spore Bloom, Crystal Eruption) are never placed on solid cells and always leave a free spot that is
  reachable in a straight line within 80 % of the walking distance of the telegraph;
- the Guardian does not walk through spires.

### Arena changes

- **Vespara**: the old rect `(-18.5, -13.5, 9 x 7.5)` reached 4 m into the WestForest blocker; the Guardian stood against
  that wall. New rect `(-14.4, -12.4, 8 x 6.6)` = the carved nest clearing. Home `(-14.5, 0, -10.2)` -> `(-13.5, 0, -10.9)`,
  3.7 m from the Phase 2A nest drop point so the pedestal / altar never competes with the nest pickup for [E].
- Kryolith and Neravoss arenas unchanged.

### Other fights in the same space

- The Crystal Highlands stalker (Phase 4E) lives inside the Kryolith arena and joined the Guardian fight (one unexplained
  hit in the first 4W-01B run). It, and the Abyss lantern stalker, now ignore an explorer who is inside a running Guardian
  encounter (`GuardianBoss.encounter_near`). Outside an encounter they behave as in 4E.
- The Phase 2A nest boss shares the Vespara clearing. Making it stand down too would make the 2A fight impossible while
  Vespara is undefeated, so it was left unchanged: **open design question** (see HANDOFF).

## 2. Attacks

Times are Standard; damage is explorer HP (5 base). "Heavy" = opens the weak point in the recovery.

### Vespara — Brood Matriarch (keep 2.4 m; gaps 1.6 / 1.3 / 1.05 s)

| Attack | Shape | Telegraph | Execute | Recovery | Dmg | Notes |
|---|---|---|---|---|---|---|
| Claw Rush | lane 1.8 m wide, length dist + 2 (4.5–9.5, stops at walls) | 0.95 s, tracks 50 % at 110°/s | 0.4 s, Guardian dashes along it | 1.6 s | 1 | heavy; step sideways after the lock |
| Spore Bloom | 2 / 3 / 3 zones r 1.4, one under the explorer | 1.1 s | arms | 0.9 s | 1 | hazards live 4.0 s; one hit per zone |
| Sweeping Claw | fan r 3.6, 120° | 0.75 s | 0.15 s | 1.1 s | 1 | close range only (0–3.8 m) |

Patterns: P1 Rush, Sweep · P2 Rush, Bloom, Sweep · P3 Bloom, Rush, Sweep, Rush.

### Kryolith — Crystal Colossus (keep 3.0 m; gaps 2.0 / 1.6 / 1.3 s)

| Attack | Shape | Telegraph | Execute | Recovery | Dmg | Notes |
|---|---|---|---|---|---|---|
| Crystal Quake | disk r 4.2; from phase 2 a ring 4.2–7.2 m 0.6 s later | 1.2 s | 0.15 s (+0.6 s ring) | 1.9 s | 1 | heavy (core exposed); ring is dodged by stepping back into the spent disk |
| Crystal Eruption | 3 / 3 / 4 zones r 1.2 | 1.2 s | burst | 1.0 s | 1 | crystals stand 2.5 s; one hit per zone; escape route kept |
| Resonance Beam | lane 1.3 m wide, 13 m (stops at spires) | 1.0 s, tracks 50 % at 70°/s | 0.5 s | 1.0 s | 1 | standing behind a spire is safe (the lane ends there) |

Patterns: P1 Quake, Beam · P2 Eruption, Quake, Beam · P3 Eruption, Beam, Quake, Beam.
Armour: unchanged 4G rule (armour unless scanned or weak point open); no armour lock; no weapon is required.

### Neravoss — Abyssal Leviathan (keep 3.0 m; gaps 1.8 / 1.5 / 1.2 s; underwater)

| Attack | Shape | Telegraph | Execute | Recovery | Dmg | Notes |
|---|---|---|---|---|---|---|
| Tidal Charge | lane 2.2 m wide, dist + 2.5 (6–12) | 1.05 s, tracks 45 % at 90°/s | 0.5 s, Guardian charges | 1.7 s | 2 | heavy |
| Pressure Pulse | circle r 4.6 | 1.45 s | 0.15 s | 1.1 s | 1 | swim out (sprint-swim helps) |
| Current Surge | lane 4.4 m wide, 14 m | 1.0 s, tracks 30 % | 1.4 s | 0.6 s | 0 | pulls toward the Guardian at 3 m/s (player cap 3.5 m/s, 0.25 s window refreshed while inside); never damage, never locks movement; move_and_slide keeps walls / floor |

Patterns: P1 Charge, Pulse · P2 Surge, Pulse, Charge · P3 Surge, Pulse, Charge, Charge.
No repositioning attack was added (optional in the brief; the arena has four spires and a narrow north passage).
Oxygen rules unchanged (drain 1/s, sprint 1.8x, Rebreather / Suit capacity, vent refill, 25/s surface refill).

## 3. Readability

- Every attack draws its exact hit shape on the ground: filled area that grows with the telegraph, a solid border, plus a
  non-colour cue per type — chevrons along lanes, edge lines on fans, a double edge on rings, spokes on placed hazards.
  So shape and direction read without colour.
- Border turns bright when a tracking attack commits; fill becomes solid while live.
- Unshaded, no flashing (fill alpha ramps, no strobe); drawn 7 cm above the floor at render priority 2 (Low graphics too).
- Cue sound at every telegraph (per-Guardian synth cue, existing), name label above the Guardian, 4U emblem at its feet.
- Recovery: label "RECOVERING" / "WEAK POINT OPEN!" plus a glowing weak-point sphere.
- Phase change: toast with the phase title, ENRAGED label, burst.
- Pause: the menu, the Star Map, a modal window or losing window focus freezes the encounter; it resumes as it was.

## 4. Rematch confirmation and rewards

- The Resonance Altar charges for 1.5 s after it appears (claim, reload, return): E does nothing but say so.
- E asks "Start a <Guardian> rematch? Press [E] again to confirm. Walk away to cancel."; a second E in the same burst
  (< 0.5 s) is ignored; E again within 6 s starts the rematch. Walking 3.6 m away, opening the menu or waiting 6 s cancels.
- Claiming rematch materials (altar with a pending reward) is one press, as before.
- Rewards unchanged: one unique Core per Guardian (first clear), overflow into the locker, rematch materials repeatable,
  Energy Capsule +120 kW / +500 kJ when all three Cores are united (4R, unchanged, covered by 4R QA).
