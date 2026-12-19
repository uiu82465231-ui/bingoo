# STARLiT — Guardian combat QA (Phase 4V-III, V3-06 / V3-07)

Command: `godot --headless --path . -s res://tests/qa/test_guardian_real_4v3_qa.gd -- vespara|kryolith|neravoss [nododge]`
(each run ~2.5 min wall clock on the headless dummy renderer; 20 checks for Neravoss, 16 for the others).

## Rules the test keeps

- Allowed: a fixture that **places** the explorer outside the arena and, for Neravoss only, the legitimate underwater progression
  (grant the materials, then craft the real recipes `craft_basic_rebreather` and `craft_pressure_suit` with `GameState1B.craft()`).
  Starter loadout otherwise: Pulse Rifle tier 1, armour tier 0, no modules, 5 HP.
- Not done during the fight: HP edit, invulnerability, boss HP edit, debug kill, teleport, cooldown reset, ammo cheat, oxygen refill, healing by test code.
  (The Wave 3 QA that proved "defeat" did refill player HP and Neravoss oxygen each frame; this one does not.)
- Input: WASD walk (`RealWalk`), RMB lock by a real mouse event on the boss body, held `shoot`, real Dash, E (claim / altar), V (dive / surface), K, L.
- The agent reads the boss state (telegraph start, lunge line) the way a person reads the telegraph ring and reacts within one physics frame.
  It is not a human; a win shows the fight is possible, not that it is fair or fun.
- Fixture-based combat is **not** fresh-save progression (see PROGRESSION-VALIDATION-4V-III).

## First kill, agent that reads telegraphs (starter loadout)

| Guardian | Fight | Won | Boss HP | Time to kill | Player HP start / end | Hits landed | Effective DPS | Avg dmg per hit | Weak point open | Hits taken | Deaths |
|---|---|---|---:|---|---|---:|---:|---:|---|---|---:|
| vespara | first kill | yes | 600.0 | 6.8 s | 5 / 5 | 16 | 88 | 35.6 | 0.8 | 0 (0 dmg) | 0 |
| kryolith | first kill | yes | 900.0 | 10.3 s | 5 / 2 | 36 | 88 | 24.1 | 1.4 | 2 (3 dmg) | 0 |
| neravoss | first kill | yes | 1200.0 | 9.3 s | 4 / 4 | 36 | 129 | 32.3 | 2.3 | 0 (0 dmg) | 0 |
| vespara | rematch | yes | 600.0 | 7.2 s | 5 / 4 | 19 | 83 | 31.2 | 0.2 | 1 (1 dmg) | 0 |
| kryolith | rematch | yes | 900.0 | 10.0 s | 2 / 2 | 38 | 90 | 23.0 | 0.9 | 0 (0 dmg) | 0 |
| neravoss | rematch | yes | 1200.0 | 9.3 s | 3 / 3 | 37 | 129 | 31.3 | 1.9 | 0 (0 dmg) | 0 |

Healing used: 0 in every run (no healing item or ability was used). First reward and rematch reward for each Guardian: claimed once, one Core, `E` again pays nothing,
K then L keeps defeat + claim + exactly one Core + the same item total (13). Neravoss: oxygen 150 -> 139 over the swim in (Rebreather: max 150), V surfaces safely at (51.8, 0.03, -23.2)
with oxygen 150 / 150.

Where the numbers come from: `hits_landed` counts boss HP drops of 5 or more, `effective_dps` is boss max HP over the fight time, `weak_point_seconds` is the time
`weak_point_open` was true. Player HP at the start of Neravoss and sometimes Kryolith was 4 / 5: one point is lost on the way in (the swim at depth; the Highlands
north passage). The source of the 1 HP hit taken 8.4 m from Kryolith in one run is not identified (SUSPECTED: the Highlands ambient Crystal Guardian creature, `crystal_guardian.gd`).

## Danger test: an agent that never dodges (stands, locks, shoots)

| Guardian | Result | Fight time | Hits taken | Damage taken | HP start -> end |
|---|---|---|---|---|---|
| vespara | **won** | 5.8 s | 1 | 1 | 5 -> 4 |
| kryolith | **died** | 9.4 s | 3 | 5 | 5 -> 0 |
| neravoss | **died** | 4.6 s | 2 | 4 | 4 -> 0 |

(The FAIL lines of a `nododge` run are the measurement: the agent died.)

## What the numbers say (V3-07, no balance change made)

- **The three Guardians share one attack: a telegraphed straight lunge** (`GuardianBoss` state machine: COMBAT chase -> TELEGRAPH 0.9-1.05 s -> ATTACKING lunge -> RECOVERING with the
  weak point open 1.4-1.6 s). Stats (HP, damage 1 / 2 / 2, armour, telegraph, speed), the Kryolith armour scan, the Neravoss underwater rule and the visuals differ; the
  moves do not. That is an identity gap, not a bug. A redesign of boss AI is out of scope: **escalation to Neon / Opus** (package below).
- **Fights are short, not sponges.** Boss HP is gone in 7-10 s at 88-129 DPS; the boss gets 2-3 lunges. There is nothing to cut.
- **Vespara is a free win.** An agent that never dodges loses 1 HP (5 -> 4) because one lunge does 1 damage. As the first Guardian this is a gentle ramp; whether it feels
  hollow is NEEDS HUMAN REVIEW.
- **Kryolith and Neravoss punish not reading the lunge.** No dodge = dead in 9.4 s / 4.6 s (2 damage per lunge, 4-5 HP). Reading the telegraph is the whole skill; it is real.
- Because HP is whole numbers and lunges do 1-2, the 4V3-01 fix matters: Brood / Titan / Abyssal armour (-22 / -32 / -25 %) and the Kinetic Shield (-15 %) now turn
  into "about one lunge in four to six is absorbed". Re-test with armour is listed as the next step (not run here).
- No difficulty profile scales boss damage or HP (Explorer / Standard / Hardcore only scale survival drain), so these numbers are the same in all three modes.

## Findings

| ID | Sev | State | Finding |
|---|---|---|---|
| 4V3-03 | P3 | CONFIRMED (observed while building this test) | After claiming a Guardian's first reward at the pedestal, the Resonance Altar spawns on the same spot. A second E press (double tap) starts a rematch at once: the boss respawns at full HP next to the explorer. Repro: defeat a Guardian, stand at the pedestal, press E twice. Suggested fix: ignore the altar for ~1 s after a claim, or put the altar a few metres off |
| 4V3-04 | P2 | CONFIRMED (code + test) | The Wave 3 boss QA gave the explorer full HP (and Neravoss full oxygen) during the fight, so "all three Guardians defeated" in 4V-II proved the encounter exists, not that a player can win. This test removes the refills; the three wins above stand on their own |
| 4V3-05 | P2 | NEEDS HUMAN REVIEW | one shared lunge, Vespara trivial (see above) |

## Not done

- **AETHRON (optional miniboss, L-5):** not re-fought with real input in this phase. Existing coverage: `test_phase4k_qa` section F (shield, weak point, Ancient Tech Core). Status PARTIAL.
- **Armour / module re-test of the fights:** the 4V3-01 fix is covered by `test_audit_4v3_qa`; a Guardian fight with armour equipped was not run.
- **A fight without Dash:** the agent presses Dash once per lunge; a no-dash run was not made.
- **Human feel:** telegraph readability, fairness, fun: PENDING HUMAN REVIEW.

## Escalation package 4V3-05 (boss identity)

- **Problem:** `GuardianBoss` has one attack (the lunge). The three fights differ in numbers, hazards and art only.
- **Reproduction:** read `scripts/world/guardian_boss.gd` states; run the QA above and compare the metrics (3 lunges per fight in every case).
- **Files:** `scripts/world/guardian_boss.gd`, `guardian_controller.gd`, `data/definitions/guardians_4g.json`, `action_juice.gd` (telegraph shapes exist per Guardian since 4U).
- **Expected:** each Guardian gets at least one move of its own (for example Vespara: brood spawn / spore cloud; Kryolith: crystal shard line; Neravoss: pull / pressure wave) using the existing telegraph shapes.
- **Acceptance:** new moves are telegraphed >= 0.8 s, dodgeable, deterministic from game time; this QA still passes; `test_camera_rmb_boss_qa` 42 / 0; boss HP and rewards unchanged.
