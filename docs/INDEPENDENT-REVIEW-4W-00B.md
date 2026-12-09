# STARLiT — Independent integration review (Phase 4W-00B)

**Reviewer:** Claude Sonnet 5.5 (`claude-sonnet-5-5`), a **new session** with no shared context with the sessions that wrote 4V-II / 4V-III / 4W-00.
Godot 4.7.2-stable was downloaded into the session scratchpad and used for runtime checks (not committed). Nothing was merged, deployed,
reset or force-pushed; `main` and `playtest` are untouched.

## 1. Git and CI facts (verified from the repository, not from the reports)

| Item | Verified value |
|---|---|
| `origin/playtest` | `ee9aadab65c32c88eb7111256e127cb797e7a30c` (= reported `ee9aada`; gh-pages deploy of the same SHA) |
| `origin/main` | `67c1347` (untouched) |
| Feature branch at review start | `origin/claude/starlit-gameplay-quality-audit` = `68f574bc14441fd4e875d694dcc693d278b31ea0` (= reported `68f574b`) |
| Ancestry | `ee9aada` is an ancestor of the feature head; merge-base with `playtest` = `ee9aada`; the branch is 27 commits ahead, 0 behind |
| Commits after the CI-tested `075e82a` | one: `68f574b`, **documentation only** (1 line in INDEPENDENT-REVIEW-4W-00.md) |
| CI run 48252902442 (`gh api`) | `workflow_dispatch`, branch `claude/starlit-gameplay-quality-audit`, `head_sha` **`075e82a`**, status completed, conclusion **success**. Deploy skipped (feature branch) |
| Working tree | clean at start (review worked on local `review-4w-00b` tracking the feature branch) |
| Game code changed vs `playtest` (before this review) | 5 files: `game_state_1b.gd`, `sandbox_state_4s.gd`, `click_orders.gd` (comment), `player_controller.gd`, `forest_landing.gd` (identical to what the 4W-00 report lists) |

CI at `075e82a` therefore covers the game code of the feature head. **It does not cover the fix made in this review** (section 3): that needs one new
CI dispatch at the final SHA (not run here).

## 2. Verdict per area

### 2.1 Healing (4V3-06, 4W0-01) — verified, no defect in the queue

Static: the queue `GameState1B.pending_heal` is a plain int, never saved; `_apply_pending_heal()` runs from `_apply_gear_effects` (every physics tick,
surface and underground) and first thing in `_sync_player_into_state()`. Every `saver.save(state…)` call that has a live player goes through
`save_game()` → sync (the two direct calls in `main_menu_overlay.gd` save a fresh / imported state). `load_game` / `new_game` / import replace
`scene.state` with a new object, so a queued heal on the old state cannot leak.

Runtime (new case **H3** in `tests/qa/test_audit_4v3_qa.gd`, real scene, physics frames; HP set between cases as a fixture, no fight):

| Case | Result |
|---|---|
| Underground (Luminous Cavern) | HP 1 → 4, queue 0, one item used |
| Heal and exit the cavern in the same frame | HP 2 → 5 once, state HP 5 |
| Heal, save in the same frame, reload | HP 4 after reload, item count equals the save, no later heal (30 frames) |
| Ten broths in ten frames from HP 1 | capped at 5/5, queue 0, exactly ten items used |
| Heal while downed | HP stays 0 (no revive); **the item is spent** (4W0-05, still true); the queue is **not** cleared while the death sequence runs (`_physics_process` returns early on `dying`), it waits for the respawn, which restores full HP, and is then a no-op |
| Max HP / same-frame damage + heal / two heals / full HP | already covered by H / H2 (27/0 re-run) |

Correction to the 4W-00 report: "the queue is cleared and `heal()` ignores it" while downed is only true after the respawn; during the death
sequence the queue stays at its value. Harmless (no duplication, no leak into the loaded game), but the wording was inaccurate.
**4W0-05 stays an open P3** (item wasted while downed: refusing the use needs a design call on the UI side, not a queue change).

### 2.2 Equipment — formulas verified; one **new blocker found and fixed** (section 3)

`move_speed_mult = max(0.75, 1 + Σspeed_mult + armour speed_penalty)`; `swim_speed_mult = that + armour swim bonus`; `armor_damage_reduction =
clamp(armour armor_reduce + Σdmg_reduce, 0, 0.60)`. **Both stack additively**, not multiplicatively: Mobility 1.14 + Titan (−0.05) = **1.09** and
Titan 0.32 + Shield 0.15 = **0.47** (53 HP per 100 one-damage hits). Re-run: G2 = 1.090 and 53 HP, unchanged after save + load and after a death + respawn. Values are
derived from the equipment every frame, nothing is stored, so equip / unequip / reload cannot stack.

| Finding | Class | Note |
|---|---|---|
| First 1-damage hit after a load / respawn is absorbed (carry starts at 0) | **BALANCE CONCERN** (4W0-04) | arithmetic: 0.53 → floor 0 → absorbed; over 100 hits the total is exact; costs the player at most 1 HP of damage per load / respawn |
| Damage reduction also applies to thorns, oxygen, pressure and underground hazard damage (`take_hit` is the single sink) | **DESIGN DECISION** | Brood Carapace's "spore/toxin resist" (`bio_resist`) is separate and unimplemented (Package B #7) |
| Mobility module speeds mounts (`speed_scale` × `mount_scale`) | **DESIGN DECISION / owner question** (4W0-06) | rover / drone are separate controllers and are unaffected |
| Thorns slow (×0.45) multiplies with gear speed | DESIGN DECISION | consistent with "slow is a multiplier, gear an additive" |
| Broth wasted while downed | **CONFIRMED BUG, P3** (4W0-05) | open |
| **Guardian armour `bonus_hp` (+3 / +5 / +4) reaches `player.max_hp` only in `_apply_world` (load / respawn / new game), not when the armour is crafted, equipped or removed.** The 4G craft paths (`phase4j_ui.gd:732`, `outpost_controller.gd:1307`) also write `max_hp = 5 + guardians.bonus_max_hp()` and drop the 4R armour part | **CONFIRMED BUG, P2 (new, 4W0-08)** | probe: after equipping Titan armour `player.max_hp` = 5 while `bonus_max_hp()` = 5; 10 only after a load. **Not fixed here** (a per-frame max-HP sync is a behaviour change; added to Package B) |
| Swimming | verified by existing G test (Abyssal +25 % swim chosen from `player.traverse`; one frame of lag at the shore) | not re-run |
| Floor guards | code: `_has_ground_support` reads the final velocity | not re-run |

### 2.3 Real-input QA

- `tests/support/real_walk.gd` only presses `move_left/right/up/down` and `dash` through `Input.action_press`; `plan()` is an A* over physics queries
  and never moves the player. Verified by reading it. It does not teleport and does not edit state.
- Floor/minimap QA: the helper that turned keys into `place_order` was replaced by real `Input.action_press` (diff checked). Setup positions
  use `reset_to` — a labelled fixture, never a claim of walking.
- Phase 4N QA: one block (pod harvest cancel, lines 203-246) turns `use_sim_input` on for four frames and off again (line 244): **simulation input is used there
  on purpose** and restored. `_tp()` (line 57) teleports for setup.
- Camera/RMB/Boss QA: RMB goes through a real `InputEventMouseButton`. **Caveat found:** `_test_boss_full` for Neravoss still writes `uw.oxygen = 100.0` every
  frame, sets `player.hp = max_hp`, `is_down = false` and `global_position` (lines 277-280, 340). That is a pre-existing *camera / targeting* fixture, it does not
  produce any reported time-to-kill, but its name suggests a boss fight; treat its "boss defeated" lines as **not** combat evidence (4V3-04 already said this).
- Assertions removed: none silently; four reinterpreted assertions are listed in TESTING-4V-III (not re-audited line by line).

### 2.4 Weapons (no change made; Phase 4W-01A)

Re-measured with `tools/qa/measure_weapon_rates_4w0.gd` (run again in this session):

| Weapon | data interval | real cooldown | damage frames in 4 s | Guardian HP per trigger |
|---|---:|---:|---:|---:|
| Pulse Rifle (1st pass) | 240 | 0.24 | 2 (**warm-up artefact**, boss not yet settled; the 2nd pass reads 16) | 30 |
| Plasma Shotgun | 580 | 0.24 | 16 | **150** |
| Crystal Resonance | 460 | 0.24 | 16 | 30 |
| Arc Blaster | 340 | 0.24 | 16 | 30 |
| Pulse Rifle (2nd pass) | 240 | 0.24 | 16 | 30 |

- **4W0-02 CONFIRMED by code and run.** `fire_cooldown.interval = fire_interval` (0.24) is the only assignment (`player_controller.gd:136`); no code reads the
  weapon's `attack_interval_ms` except the UI DPS compare (`sandbox_state_4s.gd:326-327`). **Seven** weapons exist, not three: 240 / 580 / 460 / 220
  (Venom) / 340 / 280 (Plasma Blade) / 210 (Tidal). Venom (220) and Tidal (210) are *faster* than 240 and are also stuck at 0.24 s. `fire_rate_mult` (1.1 / 1.15,
  `guardians_4r.json`) has **no consumer anywhere**.
- **4W0-03 CONFIRMED, but it is not a duplicate-hit bug.** The cone loop casts **five separate rays** 8° apart (`player_controller.gd:565-577`); at Vespara's size at
  4 m all five legitimately hit and each calls `apply_shot` once. The defect is that `GuardianBoss.take_hit` **ignores the raw damage** and charges the
  tier value (30) per call (`guardian_boss.gd:189-222`; the parameter is `_raw_dmg`), so one pellet costs the same as one rifle round and a trigger is 5 × 30 = 150.
  No ray is counted twice. Classification: **intended pellet geometry + a damage-model gap (weapon `base_damage` is ignored vs Guardians) = balance defect for 4W-01A**,
  not an integration blocker.
- The Pulse Rifle baseline (30 × 4.17 = 125 raw DPS; **measured effective 82–88 DPS in the fights**, because the agent dodges and repositions) is legitimate:
  one hitscan, one `apply_shot`, one `take_hit`.

### 2.5 Guardian combat evidence

- `test_guardian_real_4v3_qa -- vespara` **re-run: 16 / 0, 6.78 s, 0 damage taken, 16 hits, `healing_used` 0**, matching the reported 6.8 s. Kryolith (10.3 s) and
  Neravoss (9.3 s) were **not re-run** (doc-sourced; the test file is identical and has no cheat path).
- Static audit of the test: no `.hp =`, `.oxygen =`, `fire_cooldown.reset`, `global_position =` after the `reset_to` start fixture; boss state is read only
  (`_attack_dir`, `_state_t`). The agent reads the telegraph (reaction = one physics frame); it proves feasibility, not fairness. The test says so itself.
- Identical charge pattern **verified in code**: `guardian_boss.gd` uses `guardian_id` only for colours (161-163, 321) and attack *names* (446-448); the state
  machine is shared; the three Guardians differ in numbers (telegraph 0.9 / 1.05 / 0.95 s, recover 1.4 / 1.6 / 1.5 s, range 6.5 / 7.2 / 8.0 m).
- Preserved (read, not modified): three Guardians, unique Cores, first-clear rewards, rematch materials, Energy Capsule; AETHRON untouched.

## 3. Confirmed blocker found and fixed in this review

**4W0-08a — a save written with max HP above 5 cannot be loaded again (P1, pre-existing since Phase 1B, now reachable through Guardian armour).**

- Cause: `GameState1B.load_dict` compared the file's `player.max_hp` with a **fresh state's** `max_hp` (5): `d.player.max_hp != s.max_hp` → "inconsistent player state".
- Reproduction (runtime probe, before the fix): equip Titan armour → save → load (`_apply_world` sets max HP 10) → save → load again →
  `load_status = 4`, `last_error = "inconsistent player state"`, **`save_locked = true`**. Any death (respawn runs `_apply_world`) or any load while wearing Guardian
  armour, or a 4G armour craft (writes `state.max_hp = 5 + bonus`), then writes a file the next boot refuses. The file is kept on disk, but the game offers F9 (new game).
- Not caught earlier because every Guardian-armour test saves and loads **once** (while `max_hp` is still 5).
- Fix (`scripts/game/game_state_1b.gd`, commit `fix(4w-00b)`): accept `5 <= max_hp <= 64` (`MAX_HP_SANITY`); `hp <= max_hp` is still checked further down. Tampering
  checks stay: 0, 4 and 65 are rejected, HP above max is rejected.
- Regression tests: unit `test_audit_4v3` (`_save_with_bonus_hp`, 5 checks; failed before the fix with `inconsistent player state`, passes now) and scene
  `test_audit_4v3_qa` **G3** (equip → save → load → save → load: status ok, not locked, max 10).

## 4. Tests run in this review

| Test | Result |
|---|---|
| `test_audit_4v3` (unit, new bonus-HP save check) | before fix 20 / **1 FAIL**; after fix 21 / 0 |
| `test_audit_4v3_qa` (H3 and G3 added) | before the downed-case wording change one expectation failed (queue lingers, see 2.1) and was corrected; final **40 / 0**; 3 consecutive reruns of the prior version were deterministic. One earlier run reported 3 failures of which only one was visible in the filtered output; it was **not reproduced** in any later run |
| `tools/qa/measure_weapon_rates_4w0.gd` | reproduces the reported table |
| `test_guardian_real_4v3_qa -- vespara` | 16 / 0, 6.78 s |
| main suite (`run_tests.gd`), `test_reload_soak_4o`, `test_phase4v_qa` after the fix | 3449 / 0, 20 / 0, 29 / 0 (section 5) |

## 5. Regression after the fix

Headless, this container, Godot 4.7.2, on the fix commit `d439d24` (code identical at the docs commit): main suite **3449 / 0** (3444 at 4W-00 + the 5 new unit checks); `test_reload_soak_4o` 20 / 0; `test_phase4v_qa` 29 / 0 (incl. the 100-load soak); `test_audit_4v3_qa` 40 / 0. 

**CI gate closed.** Run **48276288663** (`workflow_dispatch`, branch `claude/starlit-gameplay-quality-audit`, tested SHA **`212b4ca9e4180fdfe8a5bb92effbb56633149d8c`**, which contains `d439d24` fix + tests, `382fd28` UIDs and the review doc) finished **success**. The workflow runs `test_audit_4v3_qa` (H3 and G3 included) in `build-and-headless`.

| Job | Result |
|---|---|
| build-and-headless | success |
| web-qa: cave-camera-resources, engineering-4p, civilization-4o, commercial-4u, boot-save-frontier, core-gameplay-4r, underground-companions, world-4t, alpha-4v, industry-living-planet (10 groups) | all success |
| deploy | **skipped** (gated by `github.ref == 'refs/heads/playtest'`) |

No new failures. Later commits (`ee0c18e`, this record) change documentation only.

## 6. Remaining risks and unverified claims

- CI on the fix: **run 48276288663 green on `212b4ca`** (section 5). The max HP check is a range check only; consistency with equipped armour is recorded in the Package B handoff section 6 (with 4W0-08).
- Not re-run: Kryolith and Neravoss real fights, `nododge` numbers (4.6 s / 9.4 s deaths), Web suites, benchmark, the other QA suites (4R / 4S) after the fix, swimming and floor-guard behaviour of the gear (existing G tests), mounted movement (code only).
- 4W0-08 (armour max HP applied only at load / respawn) is open; players see the HP bonus only after dying or reloading.
- 4W0-05 (broth wasted while downed), 4W0-04 (first-hit carry), 4W0-06 (mount speed) are open and classified above.
- Phase 4N QA keeps one intentional sim-input block; the Neravoss camera test keeps oxygen / HP fixtures.

## 7. Handoff corrections

**Package A (`NEON-HANDOFF-GUARDIANS-4W.md`)** — verified: 4W0-02, 4W0-03, 4V3-05, file / line references (`player_controller.gd` 30 / 136 / 517, `sandbox_state_4s.gd` 326,
`guardian_boss.gd` 189-230). Corrections:
1. "Branch base … CI 48239859631 plus `0e88270`": the tested CI is **48252902442 on `075e82a`**, and the base now also contains the 4W-00B fix.
2. Add that `fire_rate_mult` has no consumer at all and that Venom (220 ms) and Tidal (210 ms) are *faster* than the 240 ms default, so a per-weapon cooldown changes
   the **starter-weapon baseline for no weapon** but makes those two faster than the Pulse Rifle.
3. "125 DPS" is raw potential; the measured effective DPS of the Pulse Rifle in the three fights is 82-129 (table in GUARDIAN-COMBAT-QA).
4. The shotgun cause is the **per-call tier damage in `take_hit`** (raw damage ignored), not duplicate hits; five rays hit legitimately. Fix options in 5.1 are right but should say "do not
   deduplicate rays".
5. The measurement tool's first row reads low (warm-up); compare the second Pulse Rifle pass.

**Package B (`NEON-HANDOFF-EQUIPMENT-4W.md`)** — verified: all seven missing consumers (no caller of `bio_power_bonus_pct`, `crystal_power_bonus_pct`, `battery_cap_bonus_pct`,
`machine_speed_bonus_pct`, `companion_damage_mult`; no function for `bio_resist`, `companion_armor`, `companion_stamina_mult`), line references 418 / 422 / 426 / 430, 669 / 734 / 948, 726, 855.
Corrections:
1. "Already applied: armour bonus HP" is **inaccurate**: `bonus_hp` is applied only in `_apply_world` and the two craft paths drop the 4R part (4W0-08). Add as row 8, with an
   acceptance test: equip / unequip Titan armour changes `player.max_hp` at once and survives save → load → save → load.
2. Add the save-validation fix (section 3) to "must stay green": `test_audit_4v3` + G3.
3. "Preserve" list stays valid: integer energy conservation, item conservation, WeakRef back-references, SaveV3 compatibility, companion damage rounding.

Neither package was started.

## 8. Final review conclusion

**READY WITH LIMITATIONS (CI gate closed: READY FOR 4W-01A).**

- No remaining integration blocker *after* the section 3 fix, which removes a save-lock that was reachable by ordinary play with Guardian armour.
- Limitations: 4W0-08, 4W0-05, 4W0-04, 4W0-06 are open and recorded; Packages A and B still own the weapon / Guardian / equipment work.
- Existing weapon and balance defects (4W0-02, 4W0-03, 4V3-05) are scheduled for 4W-01A and do not block it.
