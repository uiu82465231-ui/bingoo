# Phase 4W-05B · Combat Balance — handoff

Branch `neon/starlit-4w05b-combat-balance`, base `cd8818a` (4W-05A, accepted as READY WITH CI RELIABILITY LIMITATIONS;
CI run `48686697404` attempt 2 on `47abe9b`). Base verified: remote SHA, ancestry of `47abe9b`, clean worktree.

## B0 · baseline measurement (static analysis of data + code; no gameplay change)

**Not available in this session:** the "4W-05B master specification" referred to by the brief is not in the repository and was
not supplied in this conversation. B0 therefore records measurements only. No balance target has been chosen; B1+ waits for that spec.

### Seven weapons (data `data/definitions/sandbox_4s.json`, paper DPS = base_damage x pellets / interval, before Guardian
equipment modifiers, distance falloff, weak point and armour)

| Weapon | dmg x pellets | interval ms | paper DPS | range | pattern | data `status_effect` | runtime consumer of the status effect |
|---|---|---|---|---|---|---|---|
| pulse_rifle | 24 x 1 | 240 | 100.0 | 14.0 | hitscan | none | - |
| plasma_shotgun | 13 x 5 | 580 | 112.1 | 7.5 | cone_spread | knockback | none found |
| crystal_resonance_weapon | 48 x 1 | 460 | 104.3 | 19.0 | beam | armor_pierce | via armor_penetration only |
| venom_pulse_weapon | 38 x 1 | 240 | 158.3 | 14.5 | venom_dot | venom_dot_8dps_3s | Guardian equipment `dot_dps` -> GuardianBoss only |
| arc_blaster | 26 x 1 | 340 | 76.5 | 13.0 | chain_arc | chain_lightning | chain_hops in PlayerController |
| plasma_blade | 36 x 1 | 280 | 128.6 | 3.4 | melee_arc | cleave_120deg | melee_arc pattern (string itself unused) |
| tidal_pulse_weapon | 42 x 1 | 240 | 175.0 | 15.0 | hydro_pulse | hydro_surge | underwater_35pct bonus only (string itself unused) |

### Findings (static; to be confirmed at runtime in B1)
1. **Data promises effects that nothing consumes.** No script reads the strings `knockback`, `cleave_120deg`, `hydro_surge`,
   `armor_pierce`, `chain_lightning`, nor the `environment_bonus` values `close_quarters`, `crowd_control`, `melee_dash`,
   `biological`. Some behaviour exists through other fields (cone pellets, melee arc, `chain_hops`, `armor_penetration`,
   `underwater_35pct`); the Plasma Shotgun's knockback has no implementation. `projectile_speed` has no consumer.
2. **Venom DoT reaches Guardians only.** `dot_dps` comes from the Vespara equipment effect and is applied by `GuardianBoss.apply_dot`;
   ordinary creatures, wildlife and AETHRON never receive it. The Venom Rifle's description promises a general 8/s DoT.
3. **No land / underwater trade-off.** The Tidal Pulse has the highest paper DPS (175) and no land penalty; its underwater
   +35 % only adds. Venom (158) is second. Neither has a drawback beyond its craft cost.
4. **Venom armour.** `brood_carapace_armor` gives `bio_resist 0.35` (consumed in `forest_landing.gd` / `player_controller.gd`, cave spore
   gas and Spore Bloom per its description). Whether it applies to Guardian venom attacks on the player is still to be measured.
5. **Guardian arena conflict.** Vespara's arena rect `(-14.4, -12.4, 8.0 x 6.6)` contains the Phase 2A Brood Mother nest drop point
   `(-11.1, -8.1)`; both encounters can share the clearing. Runtime behaviour when both are active is still to be measured.

## B0R · runtime baseline (fixture-based runtime measurement, production pipeline)

Tool: `tools/qa/combat_measure_4w05b.gd` (`--fixed-fps 60`, real held `shoot`, RMB lock through `click_orders.lock_target`,
`PlayerController.fire_at` -> `effective_damage` -> `apply_shot` / `take_hit`). 30 s windows of simulation time (8 s underwater: one breath).
Fixtures, labelled: target AI off; durable targets get a large HP pool; Guardian weapons crafted through the state; armoured Guardian =
Vespara with Kryolith's armour 0.65; weak point forced open; underwater = `UnderwaterState.enter_dive` at the Neravoss arena with oxygen
and HP restored before each weapon's window (not inside it). Guardian weapons fire faster than their data interval because their crafted
recipe carries `fire_rate_mult` (Venom 1.10 -> 218 ms, Tidal 1.15 -> 209 ms).

Ordinary target = `PrototypeEnemy` (1 unit = one Pulse Rifle hit; 1B bug HP 5). % = vs Pulse Rifle in the same condition.

| Weapon | interval s | ordinary units/s (best range) | % | at 6 m | TTK 5-HP bug | 3 clustered bugs, total units/s | Vespara neutral HP/s | armoured 0.65 | weak point open | Neravoss underwater HP/s (8 s) |
|---|---|---|---|---|---|---|---|---|---|---|
| Pulse Rifle | 0.240 | 4.17 | 100 | 4.17 | 0.98 s | 4.17 (1 target) | 125 | 81 | 219 | 89 |
| Plasma Shotgun | 0.580 | 4.67 (2 m) | 112 | 0.73 (18 %) | 6.4 s at 6 m | 4.67 (1 target) | 125 | 95 | 243 | 121 |
| Crystal Lance | 0.460 | 4.40 | 106 | 4.40 | 0.95 s | - | 132 | 104 | 289 | 123 |
| Venom Rifle | 0.218 | 7.27 | 174 | 7.27 | 0.68 s | - | 227 (DoT 8.7/s of it) | 162 | 391 | 200 |
| Arc Blaster | 0.340 | 3.20 | 77 | 3.20 | 1.38 s | 7.40 (96 / 54 / 72) = 178 % | 96 | 69 | 169 | 86 |
| Plasma Blade | 0.280 | 5.40 (2 m) | 130 | - | 0.87 s | 16.2 (162 each) = 389 % | 162 | 122 | 284 | 146 |
| Tidal Pulse | 0.209 | 8.40 | 202 | 8.40 | 0.45 s | 8.4 (1 target) | 252 | 186 | 441 | 307 (pulse 89: 344 %) |

Confirmed at runtime:
- Every attack cycle respects its interval (shots per 30 s = 30 / interval); each shotgun pellet counts once (2 m: 52 triggers x 5 x 13 / 24 = 140).
- Venom DoT runs on Guardians only and is not tier-scaled: 8 HP/s against the Pulse Rifle's 125 HP/s on Vespara; ordinary enemies get none.
- Tidal Pulse is the strongest weapon on land (202 %) and its underwater edge is 344 % of the Pulse Rifle underwater.
- Venom (174 %) is above its band (110-135 %); Shotgun close range (112 %) is just below its band (115-145 %).
- Arc chaining works (2 hops, decay 25 %); Plasma Blade's 120-degree arc already hits every target in front (multi 389 %).
- Underwater sustained fire is bounded by oxygen: a 30 s window drowned the explorer, which then respawned at the Clone Bay.

## B1 · weapon balance and effects (production-input runtime + unit rules)

Data (smallest change; generators `make_sandbox_4s.py` / `make_guardians_4r.py` regenerate the shipped JSON byte-equal):
- Plasma Shotgun base 13 -> 15 per pellet; `status_effect` knockback -> none; description says "no knockback".
- Venom Pulse base 38 -> 26 (the 8/s burn now also reaches hostile creatures); Guardian recipe UI bonus 16 -> 2.
- Tidal Pulse base 42 -> 25 (+35 % underwater unchanged); Guardian recipe UI bonus 20 -> 1. Recipe `damage_bonus` is UI only and now
  equals the real base difference over the Pulse Rifle (24).
- Pulse, Crystal, Arc, Blade unchanged. No Guardian HP change, no global rescale.

Code:
- `scripts/game/creature_venom_4w05b.gd` (`CreatureVenom`): Venom burn on `PrototypeEnemy` / `Enemy4O`, the Guardian rule
  (8/s, 3 s, 0.5 s ticks, refresh, stronger rate kept, never stacks), ticks through the creature's own `apply_shot` with the shared
  unit carry (defences apply once, no armour twice). Freed on death / expiry; pauses with the tree; not saved.
- `PlayerController._deliver_hits` attaches it for the weapon that fired; `_secondary_eligible`: a plain `WildlifeBody` (passive wildlife)
  is a Blade-sweep or Arc-hop secondary only when locked on purpose.

After B1, ordinary bug, units/s, % of Pulse (tool run + scene QA R section; both production input):

| Weapon | before | after | band | status |
|---|---|---|---|---|
| Shotgun 2 m | 112 % | 130 % (6 m: 20 %) | 115-145 | in band |
| Crystal | 106 % | 106 % | 90-115 | in band |
| Venom incl. burn | 174 % | 127 % | 110-135 | in band |
| Arc single | 77 % | 77 % (3 targets 178 %) | 70-95 | in band |
| Blade 2 m | 130 % | 130 % | 115-145 | in band |
| Tidal land | 202 % | 119-120 % | 95-125 | in band |
| Tidal underwater | 344 % | 169 % per landed hit | 135-170 | in band (top) |

Vespara neutral HP/s after: Pulse 125, Shotgun 146, Crystal 132, Venom 158, Arc 96, Blade 162, Tidal 150; armoured 0.65: Venom 114, Tidal 111.
Tidal underwater note: the 8 s Neravoss fixture shows 205 % on raw HP/s because the first weapon window (Pulse) lands only 28 of 34 shots;
per landed hit (`landed_dps`, tool output) Pulse 106.3 vs Tidal 179.7 HP/s = 169 %, and the unit rule C2 computes 162 % on an unarmoured target.

Field classes (A works / B via another field / C descriptive / D missing feature / E reserved):
knockback D (claim removed: Enemy4O / WildlifeBody are StaticBody3D, no safe push) · cleave_120deg B (`melee_arc`, dot >= 0.5, line check)
· chain_lightning B (`chain_hops` 2, decay 0.25, 6.5 m, line check) · chain_hops A · armor_pierce B (`armor_penetration`) · armor_penetration A
(Guardian armour only) · hydro_surge B (`underwater_35pct`) · environment bonus `underwater_35pct` A, other environment strings C
· projectile_speed E (all hitscan) · sandbox_4s `weak_point_multiplier` C (production passes weak_point=false; the Guardian 1.75 x (1 + 0.25)
applies once in `take_hit`).

Tests: `tests/unit/test_combat_balance_4w05b.gd` (26 checks, registered in `run_tests.gd`), `tests/qa/test_combat_balance_4w05b_qa.gd` (16).
Fail-before: the scene QA against the pre-B1 `player_controller.gd` fails V1, V3, V4 (no burn on creatures), A2 (Arc hop into unlocked
wildlife, hp 997), B2 (Blade hit unlocked wildlife, hp 988); all 16 pass after. Updated stale data assertions (new values, same strictness):
`test_phase4r_guardians` (UI bonus 2 / 1), `test_weapon_combat_4w1` (shotgun 15, Venom 26, Tidal 25), `test_weapon_4w1_qa` (S1, S4, E1, E7),
`test_phase4r_qa` (Venom shot 26). Focused runs: weapon 4W-01A QA 40/0, Guardian 4W-01B QA 308/0, 4R QA 22/0, unit suites green.

## B2 · Guardians, arena ownership, difficulty, bio resistance, AETHRON

### Vespara / Brood Mother arena conflict (reproduced, fixed)
Brood Mother spawn (-11.5, -9.6) and nest drop (-11.1, -8.1) lie inside Vespara's arena rect. Runtime reproduction on the old code
(Brood AI on, explorer at the 2A route end (-10.6, -8.0)): Vespara engaged 900 / 900 frames while the Brood Mother was active and
lunged (9 hits); after the fix 0 frames. Fix = mutually exclusive ownership, no geometry or save-ID change:
- `GuardianBoss.nest_holds_arena()`: while the Brood Mother is alive in its nest, arena entry does not wake Vespara (one hint toast);
  after such a visit Vespara waits for a fresh entry, so the Brood Mother's fall never chains straight into Vespara while the egg is picked up.
- A deliberate hit on Vespara still starts its fight; `Phase2AController._sync_brood_ownership` then withdraws the Brood Mother
  (hidden, no collision, not processed) and returns it unchanged when the encounter ends (leave, death, reset, defeat). Transient, never saved.
- `PlayerController._secondary_eligible`: an Arc hop / Blade sweep never wakes a sleeping Guardian (only a locked one).
Scenario QA (`test_combat_balance_4w05b_qa.gd -- arena`, 18 checks): walk-in = Brood fight, Arc hop does not wake Vespara, Vespara
first (deliberate hit, Brood withdrawn, untargetable), leave (Brood back, same HP, nothing granted), re-enter, death + respawn,
save / reload mid-encounter, Brood first (real shots, 1 clear, 1 drop, then Vespara wakes on entry), Vespara defeat + one claim
(Brood clears unchanged), rematch with a regrown nest. Fail-before on the old code: 12 of 18 fail. The 4V-III real-fight fixture
and the 4W-01B Guardian QA `_boss` fixture now record the Brood Mother as cleared through `Phase2AState.boss_defeated` (the 4V-III run
had been passing with the Brood Mother's AI off).

### Guardian real-input fights (production input; fixed 60 Hz, deterministic, so a repeat gives the same time; rematch = second sample)
| Guardian | starter Pulse (Standard) | rematch | no-dodge | improved weapon | Explorer | Hardcore | target |
|---|---|---|---|---|---|---|---|
| Vespara | 37.2 s, 2 hits | 37.2 s | died at 16.9 s | Shotgun 29.0 s, 0 hits | 37.7 s, 0 hits | 37.2 s, 1 hit (rematch 3) | 45-90 |
| Kryolith | 66.8 s, 1 hit | 73.2 s | died at 27.1 s | Venom 46.1 s | 65.6 s, 1 hit | 75.2 s, 2 hits | 60-120 |
| Neravoss | 97.2 s, 1 hit | 94.6 s | died at 11.4 s | Venom 69.4 s, 0 hits | - | - | 90-150 |
Kryolith and Neravoss equal the earlier references (66.8 / 97.2 s): the starter weapon is unchanged. Vespara 37.2 s vs 41.3 s before:
the earlier run fought with the Brood Mother standing in the arena; 7.8 s under the 45 s experience target with an agent that reacts in
one frame, so Guardian HP is unchanged (no serious problem shown; human playtest decides). Standing still loses to all three. Attack
identities, telegraphs, hazards and rematch rules unchanged (4W-01B QA green). Kryolith + Venom: fight won and claim made, but
after the K/L reload the agent was at (2.8, 14.4) and the altar step failed: harness navigation, same class as the 4W-01A note.

### Difficulty
All eight profile parameters (telegraph, recover, gap, turn rate, hazard count / duration, damage cap, heavy damage) have runtime
consumers in `GuardianAttacks4W` / `GuardianBoss` (unit Y1); 4W-01B QA measures them on Kryolith. No defect found, no change.

### Brood Carapace bio_resist 0.35
Real `GuardianBoss._hit_player` deliveries, 10 x 3: no armour 30 / 30; Carapace claw_rush 23 (x0.78), spore_bloom 15 (x0.78 x 0.65, once).
Only `spore_bloom` and underground spores (not volcanic gas, heat, oxygen) carry the bio flag; thorns, oxygen, pressure do not (unit K4-K7).

### Hostile wildlife flag
Some wildlife attacks the explorer but was a plain `WildlifeBody`. `WildlifeBody.combat_hostile` (set at four spawn sites: underground
fauna with damage > 0, Abyss lantern stalker, Crystal Guardian, AETHRON drones) makes them Venom / Arc / Blade targets; frontier, cave
and wetland wildlife stay passive (hit only when locked).

### AETHRON (optional; production input, `tools/qa/aethron_fight_4w05b.gd`)
Fixture: travel_to_layer(underground_l5), placed at the arena edge, air filter. No HP refill, no debug kill. Crystal Lance: won in 4.2 s;
starter Pulse Rifle: won in 4.8 s (one telegraph, 0 damage). Claim once, second claim refused, save / reload keeps one Core, planetary
tracker stays 0/3. NEEDS HUMAN REVIEW: 780 HP (from Phase 4K) is trivial next to the Guardians' 4W-01B HP; not changed here (owner decision).
True pause stops AETHRON (tree pause); ordinary modals do not (GuardianBoss checks combat_paused, AethronBoss does not): recorded for 05D.

Focused QA after B2: combat QA 38/0 (V, A/B, R, K, N), unit 34/0, 4W-01B Guardian QA 308/0, 4W-01A weapon QA 40/0, camera/RMB 42/0,
4W-05A core 108/0, 4W-02D 55/0, 4W-02E 11/0 (+ unit 79/0), 4W-04 103/0, 4K (AETHRON) 235/0, 4R 22/0, Phase 2A scene 51/0, 2A rules 70/0.

## B3 · regression and CI
- Workflow: new step "Phase 4W-05B combat balance scene QA" runs `tests/qa/test_combat_balance_4w05b_qa.gd` (`--fixed-fps 60`) in build-and-headless.
- Full main regression (local, `--fixed-fps 60`): PASSED 4335 FAILED 0 (reference 4301 + 34 new unit checks).
- Remaining for owner: AETHRON HP (trivial fight), Vespara 37 s vs 45-90 s target, provisional bands need a human playtest,
  AethronBoss ignores ordinary modals (05D).

- CI run 48735821424 on 2aed543 (workflow_dispatch, one run): build-and-headless SUCCESS (main 4335/0 on CI, combat QA 38/0,
  4V-III Vespara fight green), 9 of 10 Web QA groups SUCCESS, deploy SKIPPED. alpha-4v FAILED at step 8 only ("RMB lock + [E] mines
  cyan ore", 21/22): the same step and count failed on the 4W-05A run 48686697404 (pre-4W-05B code) and passed on that run's
  rerun. No 4W-05B change touches mining, ore lock or RMB. As section 28 asks for a recurrence, step 8 of
  `tests/web/web_playthrough_4v.mjs` now records the first-failure state (each RMB attempt, prompt, lock, position, location,
  layer, chunks, menu / focus, bag before / after E) in the check detail. Diagnostics only, committed after the run; no rerun dispatched.

## Diagnostic CI gate (acf4b87)
- Verified: branch head = remote = `acf4b87`, clean tree, descends from `2aed543`; production code (scripts / data / scenes / workflow) identical to the 2aed543 run; the commit changes only the handoff and `tests/web/web_playthrough_4v.mjs` (read-only state reads, assertion `locked && mined` unchanged, `node --check` ok). Deploy is gated on `refs/heads/playtest`.
- Diagnostics distinguish A (lock failed: `lockTries`), B/C/D (E delivered / mining flag / toast / prompt in before_e, after_e), E (cyan count before / after), F (position, location, layer, chunks, menu, focus). Not exposed: raw key delivery below the page.
- CI run 48754101265, attempt 1, head acf4b87 (one authorized dispatch): build-and-headless SUCCESS (main 4335/0, combat QA 38/0), all 10 Web QA groups SUCCESS including alpha-4v step 8, deploy SKIPPED.
- Not a proven fix: alpha-4v step 8 failed on 48686697404 and 48735821424 and passed here with identical gameplay code, so the root cause is still unknown; the diagnostics stay in place for the next failure.

## Open balance items (not changed here)
AETHRON dies in 4.2-4.8 s (780 HP); Vespara starter fight 37.2 s vs the provisional 45-90 s (human playtest); Tidal underwater 169% is per landed hit, not sustained DPS; Kryolith + Venom post-reload altar walk unverified (agent navigation); AethronBoss ignores ordinary modals; Arc / Blade hostile-target change (`combat_hostile`) covered for bugs, Phase 4O enemies and four flagged creature types, companion combat suites green, wildlife-targeting by a human not exercised.

## Status
READY FOR 4W-05C WITH CI RELIABILITY LIMITATIONS.
