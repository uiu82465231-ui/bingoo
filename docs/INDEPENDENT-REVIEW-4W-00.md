# STARLiT — Review & integration readiness (Phase 4W-00)

**Who reviewed:** Claude Opus 5.5, in the same session that wrote the 4V-II / 4V-III work. This is a careful second pass with new runtime
probes, **not an independent review by a different model or person**. The prompt asked for Fable 5.2; a separate Fable run (fresh session,
no shared context) is still recommended before release work.

## 1. Git and CI facts (verified)

| Item | Value |
|---|---|
| `origin/playtest` | `ee9aada` (unchanged) |
| `origin/main` | `67c1347` (untouched) |
| Feature branch at review start | `ee24c5d` = `origin/claude/starlit-gameplay-quality-audit` |
| CI run 48239859631 | **completed, success**, on `2c5c34f`: build-and-headless + 10 Web QA groups; deploy skipped (feature branch) |
| Commits after the tested SHA `2c5c34f` | `ee24c5d` only: **documentation** (2 lines in PROGRESS-4V-III and TESTING-4V-III). The game code at `ee24c5d` is the tested game code |
| Game code changed vs `playtest` (whole branch) | 5 files, +50 / -2: `game_state_1b.gd` (`pending_heal`), `sandbox_state_4s.gd` (queue the heal), `click_orders.gd` (comment), `player_controller.gd` (`damage_reduction`, `heal`), `forest_landing.gd` (`_apply_gear_effects`) |
| Game code changed by this review | `forest_landing.gd`: `_apply_pending_heal()` and its call from `_sync_player_into_state()` (commit `0e88270`) |

## 2. Healing fix 4V3-06

Mechanism: `SandboxState4S.consume_supply` raises `GameState1B.hp` (old behaviour, kept for the rules tests) and adds the heal to
`pending_heal`; `ForestLanding` moves the queue onto `PlayerController.hp` through `heal()` (capped, ignored while down) and mirrors
`state.hp`. Order inside one tick: UI events (Quickbar) -> `_physics_process` applies the queue (~line 616) -> `_handle_input` (K / L, line ~670).

| Case | Result | Evidence |
|---|---|---|
| Heal reaches the authoritative HP | yes | `test_audit_4v3_qa` H (1 -> 4) |
| One item heals once | yes | H, H2 (queue 0 after) |
| Cap at max HP, at full HP | yes (existing rule: a broth at full HP is still eaten for its food / water) | H, H2 case 5 |
| Surface and underground | yes by code: `_apply_gear_effects(false)` runs in the underground branch; **not run in a cave in a test** | code |
| **Save in the same frame as the broth** (an autosave from a UI callback runs before the next physics tick) | **was wrong**: the file got HP 1 with the broth already gone. **Fixed** (`_sync_player_into_state` applies the queue first) | H2 case 1: before FAIL (file hp 1), after PASS (file hp 4) |
| K right after a Quickbar press | safe: the queue is applied in the physics tick before `_handle_input` | code order |
| Load in the same frame | no leak: the loaded HP stays 2, queue 0 | H2 case 2 |
| Damage + heal in the same frame | 3 -> hit 2 -> +3 = 4, deterministic | H2 case 3 |
| Two heals in one frame | capped at max, two items used | H2 case 4 |
| Reload cannot repeat a heal | the queue is never saved; H2 case 2 | H2 |
| Item duplication | none: one `_take_cost` per use | H, H2 |
| Old state references | the queue is a plain int on the live state; `load_dict` writes into the same object; no new references | code |
| Heal while downed | the queue is cleared and `heal()` ignores it (the item is spent, the respawn gives full HP anyway) | P3 note 4W0-05 |

## 3. Equipment fix 4V3-01

`_apply_gear_effects` sets `player.speed_scale = thorns x gear_speed` (swim / dive use `swim_speed_mult`) and `player.damage_reduction` every
frame from `GuardianProgression4R`. The values are derived from what is equipped right now, so nothing is stored and nothing can stack.

| Check | Result | Evidence |
|---|---|---|
| Values match descriptions | Mobility x1.14, Titan x0.95, Abyssal swim +25 %, Brood -22 %, Titan -32 %, Abyssal -25 %, Kinetic Shield -15 % | `test_audit_4v3_qa` G |
| Combined | Mobility + Titan x1.090; Titan + Shield -47 % (53 HP per 100 hits) | G2 (new) |
| Unequip / swap | bonus gone / replaced | G, `test_crafting_lifecycle_4v3` |
| Save + load | unchanged, not stacked | G2 (new) |
| Death + respawn | modules and armour kept and still applied | G2 (new) |
| Floor guards | `_has_ground_support` reads the final velocity, which already includes `speed_scale`; Dash uses `dash_speed` (not scaled) | code |
| Water transitions | the swim value is chosen from `player.traverse` of the previous frame: one frame of lag at the shore, no state change | code |
| Rounding | whole-HP damage with a carried fraction (`floor`). Bias: the carry starts at 0, so the first 1-damage hit after a load or respawn is always absorbed (at most 1 HP in the player's favour per load / respawn) | P3 note 4W0-04 |
| Mount speed | `speed_scale` also multiplies while riding (`mount_scale` is separate): the Mobility module speeds up mounts too | P3 question 4W0-06 |

Nothing was rebalanced.

## 4. Real-input QA validity

- `tests/support/real_walk.gd` only presses `move_*` / `dash` with `Input.action_press`; `PlayerController` reads them through `Input.get_vector`
  when `use_sim_input` is false (its default). 4N QA sets sim input on for one pod check and back off (line 244) before the owner-spot walks.
- RMB checks push a real `InputEventMouseButton` through the viewport -> `_unhandled_input` -> `click_order` action -> lock only. `place_order` has
  no production caller; it is still used on purpose by the rover / drone scene tests (queued order dropped on boarding) and documented.
- Assertions removed: none silently. Four `test_camera_rmb_boss_qa` assertions changed meaning (two `mode == lock` checks now read the real lock
  target; the pond check no longer reads `mode == blocked`; "RMB on ground starts a walk" became "starts no walk"), each recorded in TESTING-4V-III.
- `RealWalk.plan()` (A* over physics queries) is a test navigation aid; it is labelled as such and never moves the player itself.

## 5. Guardian combat evidence and DPS

The 4V-III fights (`test_guardian_real_4v3_qa`) use the starter Pulse Rifle, no HP edit, no oxygen refill, no boss HP edit, no debug kill, no
cooldown reset; the only position changes are the start fixture and the game's own V dive. The agent reads `boss._attack_dir` / `_state_t`
(read-only) to dodge.

Measured with `tools/qa/measure_weapon_rates_4w0.gd` (new):

| Weapon | `attack_interval_ms` in data | Real cooldown | Shots in 4 s held | Guardian HP per trigger |
|---|---:|---:|---:|---:|
| Pulse Rifle | 240 | 0.24 s | 16 | 30 |
| Plasma Shotgun | 580 | **0.24 s** | 16 | **150** |
| Crystal Resonance | 460 | **0.24 s** | 16 | 30 |
| Arc Blaster | 340 | **0.24 s** | 16 | 30 |

- **The Pulse Rifle DPS of 4V-III is legitimate:** 30 per hit (Guardian tier-1 table) every 0.24 s = 125 DPS, weak point x1.75, armour as designed.
  One hitscan -> one `apply_shot` -> one `take_hit`; no duplicate registration; the cooldown is a physics-delta timer; holding LMB fires exactly like the agent.
  It stays the **balance baseline**: Vespara 6.8 s, Kryolith 10.3 s, Neravoss 9.3 s.
- **New confirmed defects (not fixed here; boss / weapon balance is Package A):**
  - 4W0-02 (P2): every weapon fires every 0.24 s; `attack_interval_ms` is read only by the UI DPS comparison. The Guardian weapons' `fire_rate_mult`
    (Venom x1.1, Tidal x1.15) therefore does nothing either.
  - 4W0-03 (P2, high): each Plasma Shotgun pellet calls `apply_shot`, and `GuardianBoss.take_hit` ignores the raw damage and charges the 30-point
    tier value per call: **150 per trigger, 600 DPS** — Vespara in about 1 s, Neravoss in about 2 s.
  - Design note: against Guardians the weapon's own `base_damage` is ignored (the 4G tier table decides), so 4S weapon choice changes Guardian
    damage only through pellets and Guardian-weapon bonuses.
- The first held trigger after `clear_orders()` needs a release (`_shoot_needs_release`): an input-safety rule, by design.

## 6. Findings of this review

| ID | Sev | State | Finding | Action |
|---|---|---|---|---|
| 4W0-01 | P2 | CONFIRMED, **fixed** (`0e88270`) | a save in the same frame as a consumed broth wrote the pre-heal HP | `_apply_pending_heal()` before the save sync; `test_audit_4v3_qa` H2 |
| 4W0-02 | P2 | CONFIRMED (measured) | weapon `attack_interval_ms` ignored; all weapons 0.24 s | Package A |
| 4W0-03 | P2 high | CONFIRMED (measured) | Plasma Shotgun deals 5 x 30 per trigger to Guardians | Package A |
| 4W0-04 | P3 | CONFIRMED (code) | damage-reduction carry starts at 0: first 1-damage hit after a load / respawn is free | note |
| 4W0-05 | P3 | CONFIRMED (code) | a broth eaten while downed is spent without effect | note |
| 4W0-06 | P3 | question | the Mobility module also speeds up mounts | owner |
| 4W0-07 | — | correction | 4V-III treated `fire_rate_mult` as delivered by weapon data; 4W0-02 shows it is not | Package B lists it |

## 7. Tests run in this review

| Test | Result |
|---|---|
| `test_audit_4v3_qa` (H2 healing edges + G2 combined modifiers added) | 27 / 0 (before the 4W0-01 fix: 21 / 1) |
| `tools/qa/measure_weapon_rates_4w0.gd` | measurement above |
| main suite + 4V / 4S / 4R / reload-soak QA after the fix | see section 8 |

## 8. Regression after the fix

Headless, this container, after `0e88270`: main suite **3444 / 0**; `test_phase4v_qa` 29 / 0 (incl. the 100-load soak); `test_reload_soak_4o` 20 / 0;
`test_phase4s_qa` 13 / 0; `test_phase4r_qa` 22 / 0; `test_audit_4v3_qa` 27 / 0. GitHub CI: run **48252902442** (dispatch, no deploy) on `075e82a` (the game code of this review): build-and-headless success, all 10 Web QA groups success, deploy skipped.
Not re-run here: the other QA suites (no code they cover changed) and the Web suites locally.

## 9. Recommendation

**READY to integrate this branch into `playtest` when the owner approves**: its game changes are small, fix confirmed defects, and are covered
by targeted tests and by CI on the tested SHA (plus a re-run after `0e88270`). **Not ready for a release claim:** 4W0-02 / 4W0-03 and the open
items of 4V-III (Packages A and B, the 5 PARTIAL systems, the human playtest) remain.
