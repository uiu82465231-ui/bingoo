# STARLiT — Neon handoff, Package A: Guardian combat overhaul (4V3-05, 4W0-02, 4W0-03)

Branch base: `claude/starlit-gameplay-quality-audit` (game code tested by CI 48239859631; plus `0e88270`). Do not start before reading
GUARDIAN-COMBAT-QA-4V-III and INDEPENDENT-REVIEW-4W-00 section 5.

## 1. Confirmed issues

| ID | Issue | Evidence |
|---|---|---|
| 4V3-05 | Vespara, Kryolith and Neravoss share one attack: chase -> telegraph (0.9-1.05 s) -> straight lunge -> weak point open (1.4-1.6 s). They differ only in numbers, Kryolith's armour scan, Neravoss's underwater rule and art. An agent that never dodges beats Vespara losing 1 HP | `test_guardian_real_4v3_qa -- <id> nododge`: Vespara won (5 -> 4 HP), Kryolith killed the agent in 9.4 s, Neravoss in 4.6 s |
| 4W0-02 | Every weapon fires every 0.24 s (`PlayerController.fire_interval`, set once at line 136). `attack_interval_ms` in `sandbox_4s.json` (shotgun 580, crystal 460, arc 340, blade 280, venom 220, tidal 210) is only used by the UI DPS comparison (`sandbox_state_4s.gd` ~326) | `tools/qa/measure_weapon_rates_4w0.gd`: 16 shots in 4 s for every weapon |
| 4W0-03 | Plasma Shotgun: each of 5 pellets calls `apply_shot`; `GuardianBoss.take_hit` ignores the raw damage and charges the tier value (30) per call -> 150 per trigger, 600 DPS | same tool: 150 per trigger, 2400 in 4 s |
| note | Against Guardians the weapon's `base_damage` is ignored: `guardian_shot_damage()` uses `guardians_4g.json weapon_damage` (30 / 52 / 85 by `GuardianState.weapon_tier`) | `guardian_boss.gd` 189-230 |

Baseline to keep comparable (starter Pulse Rifle, legitimate): 30 per hit x 4.17 hits / s = 125 DPS; first clear 6.8 / 10.3 / 9.3 s.

## 2. Source files and hooks

| File | What | Lines (at `0e88270`) |
|---|---|---|
| `scripts/world/guardian_boss.gd` | state machine (`BossState` DORMANT, AWAKENING, PATROL, COMBAT, TELEGRAPH, ATTACKING, RECOVERING, ENRAGED, RESETTING, DEFEATED), `take_hit` (damage, weak point, armour, scan, DoT, underwater rule), `_check_phase_transition`, `_on_defeated`, `defeated` signal (music victory), `_telegraph_label`, arena clamp | 7, 189, 235, 252, 313, 326, 445 |
| `scripts/world/guardian_controller.gd` | `ARENAS` (home, rect, chunk, underwater), `_sync_all` (boss / pedestal / altar spawn), `interact` (claim, rematch) | 11, 78, 126, 154, 235 |
| `scripts/forest/action_juice.gd` | `spawn_guardian_telegraph` (per-Guardian telegraph shapes, 4U) | 121 |
| `scripts/player/player_controller.gd` | `fire_at` (hitscan, `cone_spread` pellets, `melee_arc`, `chain_arc`), `fire_cooldown` | 30, 136, 517 |
| `scripts/game/sandbox_state_4s.gd` | `active_weapon_def`, `effective_damage` (falloff, chain decay, weak point, underwater) | 206, 300 |
| `scripts/game/guardian_state.gd` | `guardian_shot_damage`, `weapon_tier`, rewards, Cores | |
| `scripts/game/guardian_progression_4r.gd` | weapon effects `weapon_damage_bonus`, `weapon_damage_mult`, `weak_point_bonus`, `underwater_damage_bonus`, `weapon_dot_dps` | 340-357 |

Configuration keys: `guardians_4g.json` -> `guardians.<id>.{max_hp, speed, armor, damage, attack_cooldown_s, attack_range_m, telegraph_s,
recover_s, phase_thresholds, phase_names, rewards}`, `weapon_damage`, `weak_point_multiplier`; `sandbox_4s.json weapons[] ->
{base_damage, attack_interval_ms, pellets, falloff_start, chain_hops, chain_decay, weak_point_multiplier, armor_penetration}`;
`guardians_4r.json guardian_recipes[].effects -> {damage_bonus, dot_dps, fire_rate_mult, weak_point_bonus, underwater_bonus}`.

## 3. Dependencies and constraints

- SaveV3 blocks `guardians` (4G) and `guardians_4r` are strict; a boss fight is never saved mid-state (reload resets the boss). Keep that.
- One unique Core per Guardian, rematch materials once, overflow to the unlimited locker (tests below).
- Art: `GuardianBoss` loads 6 poses (all or none) through `AssetLibrary4V`; any new move needs a pose name from the existing six or a fallback.
- Music: `defeated` signal drives the victory hold (`MusicDirector4V`).
- Difficulty profiles do not scale bosses today; adding that is a design decision, not part of this package.
- Web performance: benchmark scenarios 09-11 must still engage (the benchmark prints INVALID otherwise).

## 4. Tests that must stay green

`test_guardian_real_4v3_qa` (three Guardians; re-measure and update its numbers), `test_camera_rmb_boss_qa` (42), `test_phase4g_qa` (24),
`test_phase4r_qa` (22), `test_phase4s_qa` (13), `test_phase4u_qa` QA-C (telegraph shapes), `test_phase4r_guardians` (unit),
`tools/qa/benchmark_4v.gd` Guardian scenarios, `tools/qa/measure_weapon_rates_4w0.gd` (re-run, expect data intervals).

## 5. Suggested boundaries

1. **Weapons first (small, separate commit):** set the fire cooldown from the active weapon (`attack_interval_ms`, divided by the active Guardian
   weapon's `fire_rate_mult`), and count a shotgun trigger once per Guardian (or scale the per-pellet Guardian damage). Re-measure.
2. **Then boss identity:** one signature move per Guardian, built on the existing telegraph shapes, deterministic from game time, telegraphed
   >= 0.8 s, dodgeable on foot and underwater. Keep HP, rewards and save blocks. No new item, no new key.
3. Not in scope: new Guardians, AETHRON changes, art, difficulty scaling.

## 6. Acceptance criteria

- `measure_weapon_rates_4w0` shows each weapon at its `attack_interval_ms` (+/- one physics frame); the shotgun no longer multiplies Guardian damage per pellet.
- Each Guardian has at least one move the others do not have; the `nododge` agent no longer beats Vespara untouched, and the dodging agent
  still wins all three with the starter loadout (Neravoss with rebreather + pressure suit).
- Time to kill stays a fight, not a sponge (record the new numbers; no HP increase just to lengthen fights).
- All tests in section 4 green; main suite green; one CI dispatch green.

## 7. Corrections from the 4W-00B review

- **Root cause of 4W0-03 (the real `GuardianBoss.take_hit` defect):** `take_hit(_raw_dmg, …)` (`guardian_boss.gd:189`) never reads its argument. Damage is
  `GuardianState.guardian_shot_damage()` (tier table 30 / 52 / 85) plus Guardian-item bonuses, so *every* call costs the full tier value whatever the weapon's
  `base_damage`, pellet count or falloff. The five shotgun rays are legitimate separate hits (8 degrees apart, `player_controller.gd:565-577`); do **not** deduplicate rays, fix the damage model
  (for example scale the tier value by `raw_dmg / weapon base_damage`, or split the tier value across pellets), then re-measure.
- Tested CI is run **48252902442 on `075e82a`** (plus the 4W-00B fix; its own CI run is recorded in INDEPENDENT-REVIEW-4W-00B).
- `fire_rate_mult` has no consumer anywhere; Venom (220 ms) and Tidal (210 ms) are faster than the 240 ms default, so a per-weapon cooldown makes them faster than the Pulse Rifle.
- 125 DPS is raw potential; effective DPS in the three real fights was 82-129 (GUARDIAN-COMBAT-QA-4V-III).
- `measure_weapon_rates_4w0.gd`: the first Pulse Rifle row reads low (warm-up); use the second pass.
