# Guardian Balance — Phase 4W-01B

All numbers come from headless runs of `tests/qa/test_guardian_real_4v3_qa.gd` (real input: WASD, dash, RMB lock, held
shoot, E, V, K, L) at `--fixed-fps 60`. Raw data: `docs/data/guardian_combat_4w1b_before.json` (0cdb173) and
`docs/data/guardian_combat_4w1b_after.json`. The agent reacts in one physics frame and reads the marked areas
(`GuardianBoss.danger_zones()`); a person will be slower to read, aim and dodge. **Combat feel: NEEDS HUMAN REVIEW.**

## 1. Guardian HP

| Guardian | Old HP | New HP | Why |
|---|---|---|---|
| Vespara | 600 | 5400 | old fight lasted 6 s with 3 telegraphs: no time to show any attack pattern |
| Kryolith | 900 | 6000 | old 8.9 s |
| Neravoss | 1200 | 10200 | old 9.4 s; underwater pace is slower (swim 3.1 m/s) |

Expected duration = HP / effective DPS. Starter Pulse Rifle (tier 1), agent effective DPS (shots landed while dodging):
Vespara ~131, Kryolith ~90 (armour), Neravoss ~105 -> 41 s / 67 s / 97 s, as measured. A person who misses shots or
spends longer dodging is slower; the recovery windows (weak point x1.75) are the way to speed it up.

Not used: damage caps, invulnerability phases, regeneration, armour lock. The old fights were short because the HP was
tiny, not because the weapons were too strong, so weapon damage was not touched (it would change every ordinary enemy).

## 2. Durations (Standard, starter loadout, dodge agent)

| Guardian | Before (0cdb173) | After first clear | After rematch | Target (brief) | Hits taken (first / rematch) |
|---|---|---|---|---|---|
| Vespara | 6.05 s | 41.3 s | 37.2 s | 45–90 s | 1 / 1 (Spore Bloom) |
| Kryolith | 8.92 s | 66.8 s | 73.2 s | 60–120 s | 1 / 0 (Crystal Quake) |
| Neravoss | 9.40 s | 97.2 s | 94.6 s | 90–150 s | 1 / 4 (Pressure Pulse) |

Why it changed: HP x6.7–9 (section 1); every attack now has a telegraph and a recovery, heavy attacks open the weak
point (3–5 windows, 5–7 s of weak point per Standard fight); the old 3 telegraphs per fight are now 12 / 16 / 22 attacks
(Vespara / Kryolith / Neravoss) across three phases.
Vespara is 4 s under the target with a frame-perfect agent; left as is (a person is expected to land in range).

## 3. No-dodge (stands and shoots, Standard, starter)

| Guardian | Before | After |
|---|---|---|
| Vespara | **won** 5.57 s | lost at 14.6 s (5 hits: Sweep 3, Rush 1, Bloom 1), Guardian at 65 % HP |
| Kryolith | lost 7.8 s | lost at 27.1 s (Quake 2, Beam 2, Eruption 1), Guardian at 50 % |
| Neravoss | lost 4.62 s | lost at 11.4 s (Pulse 2, Charge 1; Charge = 2 dmg), Guardian at 86 % |

A non-dodger no longer beats Vespara with the starter rifle; a dodger has a route in every fight (section 2).

## 4. Improved loadouts (Standard, dodge agent)

| Guardian | Weapon | First clear | Rematch | Effective DPS | vs starter |
|---|---|---|---|---|---|
| Vespara | Plasma Shotgun | 36.6 s | 34.3 s | 148 | -11 % time |
| Kryolith | Venom Pulse Rifle (Vespara reward) | 33.4 s | 35.2 s | 180 | -50 % time |
| Neravoss | Crystal Resonance Lance (Kryolith reward) | 87.0 s | 75.5 s | 117 | -10 % time |

Kryolith + Venom pedestal (4W-01A UNVERIFIED): the real E press claimed the Core (`[reward] interact_target
guardian_reward`). The earlier "2.3 m short" was the test walker going straight into the central crystal spire; it now
follows a planned path (`RealWalk.plan`). Not a game bug.

## 5. Difficulty (dodge agent, starter)

| Guardian | Explorer | Standard | Hardcore |
|---|---|---|---|
| Vespara | 39.6 s, 0 hits | 41.3 s, 1 hit | 41.8 s, 3 hits |
| Kryolith | 65.6 s, 1 hit | 66.8 s, 1 hit | 82.4 s, 1 hit |
| Neravoss | 91.5 s, 1 hit | 97.2 s, 1 hit | 88.4 s, 2 hits (Pulse) |

Profiles (`guardian_combat_4w.json` -> `difficulty`):

| | Explorer | Standard | Hardcore |
|---|---|---|---|
| telegraph | x1.30 | x1.00 | x0.85 |
| recovery | x1.25 | x1.00 | x0.85 |
| gap between attacks | x1.25 | x1.00 | x0.85 |
| tracking turn rate | x0.75 | x1.00 | x1.25 |
| zones per attack | -1 | 0 | +1 |
| hazard life | x0.8 | x1.0 | x1.15 |
| damage per hit | max 1 | as data | heavy attacks +1 |

Explorer keeps every Guardian, reward and rematch (no progression gate). The agent's times are similar across
difficulties because it dodges almost everything; the difference for a person is the reading time and the cost of a
mistake (Explorer: 1 damage per hit; Hardcore: heavy hits 2–3). The QA measures the profile values directly
(`docs/data/guardian_combat_4w1b_qa_cases.json` -> `difficulty_kryolith`: Quake telegraph 1.56 / 1.20 / 1.02 s, damage
1 / 1 / 2, eruption zones 2 / 3 / 4, hazard life 2.0 / 2.5 / 2.88 s). The menu was not changed.

## 6. Damage, healing, oxygen

- Damage taken per Standard fight: 1 hit (1 HP) first clears; up to 4 in the Neravoss rematch.
- Healing: none during fights. Between the fight and the rematch the agent used the game's Restorative Broth from the
  Quickbar (+3 HP each; 1 used for Kryolith and Neravoss). The broths are a labelled fixture grant.
- Note for review: the menu now pauses the encounter, and the Quickbar sits in the menu, so a broth can be used mid-fight
  without time pressure. Healing is limited by broth count (crafted). Left for human review.
- Neravoss oxygen (Basic Rebreather + Pressure Suit, max 150): 138 after the swim, lowest 91 in the Standard first
  clear (97 s), 72 in the Explorer first clear, 76 in one Standard rematch. Not changed: no infinite oxygen, drain unchanged. After the victory V
  surfaces; oxygen refills at 25/s (about 2 s from ~100).

## 7. Weapon investigation (no weapon tuning in 4W-01B)

| Item | Measurement | Decision |
|---|---|---|
| Tidal Pulse Cannon on land | 254 vs rifle 125 trigger DPS on Vespara (4W-01A) | Guardian reward weapon, ~2x rifle on land; changing `base_damage` changes ordinary enemies too: 4W-02 item with enemy measurements |
| Venom Pulse Rifle | Kryolith 180 effective DPS vs rifle 90 (2x): the DoT is not reduced by crystal armour while hits are | same: 4W-02, with the armour rule for DoT |
| Arc Blaster single target | 97.5 vs 125 (4W-01A) | intended (crowd weapon); no Guardian niche: 4W-02 |
| Plasma Shotgun on Guardians | 148 vs 131 effective (Vespara), 81 dmg per trigger at 3 m, one delivery | fine; no change |

No label claims an effect that is not implemented (the 4W-01A label audit still holds).

## 8. Weak point / recovery

Weak-point windows per Standard fight: 3–5; recovery after a heavy attack 1.6–1.9 s (Standard). The multiplier is the 4G
1.75x (Lance x1.25 on top), applied once in `WeaponCombat4W.guardian_hit`; QA checks rifle x1.75 and Lance x2.1875 inside
the window and x1.0 outside it.
