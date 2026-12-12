# STARLiT — Phase 4W-05D Gameplay Closure Register

- **Reference Branch:** `claude/starlit-4w05c-building-world`
- **Reference Snapshot SHA:** `5772a52e2e6ea663079351c97b5f8161abf4b47b` (`5772a52`)
- **In-Flight CI Run:** `48910811815` (not assumed complete)
- **Prepared By:** Gemini 4 Hydrogen Medium (Documentation & QA Analyst)
- **Scope:** Consolidation of remaining gameplay closure items (A–M) and QA reliability backlog (05E prep) from existing repository evidence. No production code modified; no new runtime reproduction claimed.

---

## 1. Remaining Gameplay Issues (A–M)

### A. AETHRON Boss Balance
- **Issue ID:** Unnumbered (`HANDOFF-4W-05B.md` § B2 / Open balance items)
- **Current Status:** OPEN — NEEDS HUMAN REVIEW
- **Evidence:** `tools/qa/aethron_fight_4w05b.gd` (production-input headless run in `HANDOFF-4W-05B.md` § B2): `max_hp = 780.0`, defeated in **4.2 s** (Crystal Lance) and **4.8 s** (starter Pulse Rifle) with **0 damage taken** (one telegraph). Trivial compared to the 3 Planet Guardians (37–97 s).
- **Relevant Source Files:** `scripts/world/aethron_boss.gd` (lines 24–25, 55), `data/definitions/underground_4k.json` (`aethron_def()`).
- **Dependencies:** Owner balance target (HP / shield / telegraph tuning); should be coordinated with Issue B (AETHRON ordinary-modal pause).
- **Severity:** P2
- **Minimal Acceptance Criteria:** Updated HP/tuning (if approved by owner) yields a meaningful optional miniboss encounter without breaking `tests/qa/test_phase4k_qa.gd` or `tests/unit/test_weapon_combat_4w1.gd`; claim/save/tracker invariants (`0/3` planetary Guardians) remain intact.
- **Recommended Implementation Model:** Sonnet Medium
- **Human Review Necessary:** Yes (owner must decide target TTK / HP and difficulty feel).

### B. AETHRON Ordinary-Modal Pause Policy
- **Issue ID:** Unnumbered (`HANDOFF-4W-05A.md` § A3, `HANDOFF-4W-05B.md` § B2 / B3)
- **Current Status:** CONFIRMED OPEN
- **Evidence:** `HANDOFF-4W-05B.md` § B2 states true pause (`SceneTree.paused`) stops AETHRON, but ordinary modals (`[I]`, `[O]`, `[H]`, Dialogue, Civ, Beacon) do not because `AethronBoss._physics_process` does not check `host.combat_paused()`, whereas `GuardianBoss` and `DefenseController`/`DungeonController` `Enemy4O` do (`HANDOFF-4W-05A.md` § A3).
- **Relevant Source Files:** `scripts/world/aethron_boss.gd` (lines 192–215), `scripts/world/forest_landing.gd` (`combat_paused()`, lines 1477–1482).
- **Dependencies:** Issue M (Ordinary modal simulation consistency).
- **Severity:** P2
- **Minimal Acceptance Criteria:** When `host.combat_paused()` is true (ordinary modal open), `AethronBoss` freezes state timers, cooldowns, attacks, and summoned drones; resumes cleanly on modal close; zero regression in `test_phase4k_qa.gd` and `test_core_integrity_4w05a_qa.gd`.
- **Recommended Implementation Model:** Hydrogen (or Sonnet Medium if grouped with Issue M).
- **Human Review Necessary:** No (aligns with established 4W-04 / 4W-05A `combat_paused()` policy).

### C. Tidal Pulse Underwater Effective DPS
- **Issue ID:** Unnumbered (`HANDOFF-4W-05B.md` § B1 / Open balance items)
- **Current Status:** OPEN — UNVERIFIED SUSTAINED DPS
- **Evidence:** `HANDOFF-4W-05B.md` § B1 reports Tidal Pulse underwater at **169% per landed hit** (`landed_dps`: Pulse 106.3 vs Tidal 179.7 HP/s) in an 8 s Neravoss breath window, while raw 8 s HP/s showed 205% (Pulse landed 28/34 shots) and unit rule C2 computed 162% unarmoured. Sustained effective DPS across oxygen refills, movement, and full Neravoss fight is not yet measured.
- **Relevant Source Files:** `data/definitions/sandbox_4s.json`, `scripts/game/sandbox_state_4s.gd`, `tools/qa/combat_measure_4w05b.gd`, `tests/qa/test_combat_balance_4w05b_qa.gd`.
- **Dependencies:** None (standalone measurement / optional tuning).
- **Severity:** P3
- **Minimal Acceptance Criteria:** Measure full-fight sustained underwater DPS (Tidal Pulse vs Pulse Rifle / Venom Rifle in Neravoss encounter with oxygen constraints); confirm whether sustained ratio stays within provisional 135–170% band or document variance for owner.
- **Recommended Implementation Model:** Sonnet Medium
- **Human Review Necessary:** Yes (combat feel and underwater weapon trade-off).

### D. Kryolith + Venom Altar Accessibility After Save/Reload
- **Issue ID:** Unnumbered (`HANDOFF-4W-05B.md` § B2 / Open balance items)
- **Current Status:** UNVERIFIED (harness navigation failure)
- **Evidence:** `HANDOFF-4W-05B.md` § B2: Kryolith + Venom fight was won and first reward claimed, but after K/L reload the test agent stood at `(2.8, 14.4)` and failed the Resonance Altar step due to harness navigation (same class as 4W-01A note). Actual player accessibility of Kryolith's altar post-reload is not proven by that run.
- **Relevant Source Files:** `tests/qa/test_combat_balance_4w05b_qa.gd`, `scripts/world/guardian_controller.gd`, `scripts/world/interactable.gd`.
- **Dependencies:** None.
- **Severity:** P3
- **Minimal Acceptance Criteria:** Scene QA navigates from post-reload spawn to Kryolith's Resonance Altar using production movement/LOS rules (`can_use_from`), verifies `[E]` prompt and rematch start/refusal without teleportation.
- **Recommended Implementation Model:** Hydrogen
- **Human Review Necessary:** No.

### E. Camera Obstruction
- **Issue ID:** Audit System 08 (`docs/GAMEPLAY-AUDIT-4V-II.md`), `HANDOFF-4W-04.md` (deferred)
- **Current Status:** PARTIAL / OPEN
- **Evidence:** `GAMEPLAY-AUDIT-4V-II.md` System 08: `test_camera_rmb_boss_qa.gd` (42/0) and tree fade (`4D QA` 44/0) pass, but camera obstruction by tall props and dense industrial machines (240+ building factory) has not been measured.
- **Relevant Source Files:** `scripts/world/forest_landing.gd`, camera/fade logic in `scripts/world/`, `tests/qa/test_camera_rmb_boss_qa.gd`.
- **Dependencies:** None.
- **Severity:** P2
- **Minimal Acceptance Criteria:** Occlusion/fade check or camera clearance verification around tall props, cave walls, and dense factory clusters; player and locked target remain visible or occluders fade cleanly.
- **Recommended Implementation Model:** Sonnet Medium
- **Human Review Necessary:** Yes (real GPU visual readability and comfort).

### F. Full Keyboard Menu Navigation
- **Issue ID:** Audit System 01 (`docs/GAMEPLAY-AUDIT-4V-II.md`), `HANDOFF-4W-04.md`, `HANDOFF-4W-05A.md`
- **Current Status:** PARTIAL / OPEN
- **Evidence:** `GAMEPLAY-AUDIT-4V-II.md` System 01: Web 4V steps 1–4 and `test_ux_4v` (29/0) cover mouse clicks and layout rects, but keyboard-only navigation (`Tab`, `Shift+Tab`, Arrow keys, `Enter`/`Space`, `Esc`) and focus order across menus are untested.
- **Relevant Source Files:** `scripts/ui/main_menu_overlay.gd`, `scripts/ui/phase4j_ui.gd`, `scripts/ui/companion_panel.gd`, `scripts/ui/industry_panel.gd`, `scripts/ui/dialogue_panel.gd`, `scripts/ui/civ_panel.gd`, `scripts/ui/beacon_travel_panel.gd`, `scripts/ui/world_map_4t.gd`.
- **Dependencies:** Issue B / M (modal focus & pause ownership).
- **Severity:** P2
- **Minimal Acceptance Criteria:** Every primary modal (`Esc` menu, Settings, `[I]`, `[O]`, `[H]`, `[8]`, Dialogue/Civ, Beacon panel) has valid initial focus, reachable controls via keyboard-only traversal without focus traps, and clean `Esc` close restoring gameplay focus.
- **Recommended Implementation Model:** Sonnet Medium
- **Human Review Necessary:** No for functional focus-order QA; Yes for ergonomic feel.

### G. Mounted Mobility Effects
- **Issue ID:** Unnumbered (`HANDOFF-4W-02A.md`, `HANDOFF-4W-02D.md` "Not done here", `GAMEPLAY-AUDIT-4V-II.md` System 31)
- **Current Status:** OPEN / UNVERIFIED
- **Evidence:** `scripts/player/player_controller.gd` (lines 322–333) multiplies velocity by `speed_scale * mount_scale`, and `scripts/world/companion_controller.gd` (line 847) exposes `mount_scale`. However, interaction between Thruster Mobility Module (`mod_mobility`, +14% speed via `GuardianProgression4R.move_speed_mult()`) and mounted speed, plus mount traversal across seams/ramps (`System 31`), has not been verified in scene QA.
- **Relevant Source Files:** `scripts/player/player_controller.gd`, `scripts/world/companion_controller.gd`, `scripts/world/forest_landing.gd`, `scripts/game/guardian_progression_4r.gd`.
- **Dependencies:** Issue K (Suit module scene verification).
- **Severity:** P3
- **Minimal Acceptance Criteria:** Scene QA verifies mounted vs unmounted speed with and without `mod_mobility`, plus mount crossing over chunk seam (`z = -3`) and ramp without fall or speed desync.
- **Recommended Implementation Model:** Hydrogen
- **Human Review Necessary:** No.

### H. Companion Morale Gameplay Relevance
- **Issue ID:** Unnumbered (`HANDOFF-4W-02E.md` line 32, `HANDOFF-4W-04.md`, `HANDOFF-4W-05A.md`)
- **Current Status:** OPEN — NEEDS HUMAN REVIEW
- **Evidence:** `HANDOFF-4W-02E.md` explicitly notes: *"Morale 0..100. It currently has no gameplay effect: only the companion panel reads it."* (`scripts/game/companion_state.gd` `_tick_morale`, lines 1165–1185).
- **Relevant Source Files:** `scripts/game/companion_state.gd`, `scripts/game/companion_advanced.gd`, `scripts/ui/companion_panel.gd`.
- **Dependencies:** Owner design decision (whether morale should stay flavor/UI-only or apply a mild labor/combat modifier without punishing casual players).
- **Severity:** P3
- **Minimal Acceptance Criteria:** Either (1) owner confirms morale remains UI/care flavor (document in `COMPANION-SYSTEM.md`), or (2) a non-punitive, bounded bonus (e.g., high-morale labor/stamina efficiency) is wired with unit + scene QA and zero save-compat break.
- **Recommended Implementation Model:** Sonnet Medium (if gameplay hook is added; Hydrogen if doc-only).
- **Human Review Necessary:** Yes (design policy decision).

### I. Crystal Warden Damage Rounding
- **Issue ID:** Unnumbered (`HANDOFF-4W-02C.md`, `HANDOFF-4W-02D.md` line 42)
- **Current Status:** OPEN — NEEDS HUMAN REVIEW
- **Evidence:** `scripts/world/enemy_4o.gd` (lines 178–179): `if kind == "crystal_warden" and state != S.RECOVER: dmg = maxi(1, dmg / 2)`. Integer division truncates small hits (1 or 2 both deal 1), so Companion Bio Harness (+30%) gives 0% gain on 1–2 damage companion hits (`HANDOFF-4W-02D.md` § Companion damage against armour).
- **Relevant Source Files:** `scripts/world/enemy_4o.gd` (lines 166–184), `scripts/world/companion_controller.gd`.
- **Dependencies:** None.
- **Severity:** P3
- **Minimal Acceptance Criteria:** If owner approves changing it: fractional carry or rounded halving preserves intended TTK on Crystal Warden while allowing +30% companion bonus to accrue over hits; otherwise document as intended integer armour behaviour.
- **Recommended Implementation Model:** Hydrogen
- **Human Review Necessary:** Yes (`HANDOFF-4W-02D.md`: changing it rebalances the Crystal Warden fight).

### J. Industrial Operator Fractional Rounding
- **Issue ID:** Unnumbered (`HANDOFF-4W-02B.md` line 63, `HANDOFF-4W-02E.md` lines 51–53, `HANDOFF-4W-05A.md` line 100)
- **Current Status:** OPEN (intentional trade-off documented, not fixed)
- **Evidence:** `scripts/game/industry_state.gd` (lines 1006–1008): fixed 100 ms step computes `eff := dt * sat * rate / 100000` and `eff += dt * boost * rate / 100000` in integer division. `HANDOFF-4W-02E.md` notes operator boost can lose up to ~2% per step; `HANDOFF-4W-02B.md` notes cycle overshoot is also dropped at completion. Fixing it with unsaved carry would trade away exact reload determinism unless saved.
- **Relevant Source Files:** `scripts/game/industry_state.gd` (lines 1000–1030), `scripts/game/industry_labor.gd`.
- **Dependencies:** SaveV3 `industry_4m` strict schema & 4M/4P determinism/conservation tests.
- **Severity:** P3
- **Minimal Acceptance Criteria:** Either (1) keep current exact-reload integer step and document the ~2% truncation as accepted, or (2) add deterministic remainder carry that passes all 4M (314/0), 4P (23/0), and 4W-02B (23/0) conservation/determinism tests.
- **Recommended Implementation Model:** Sonnet High (if implemented, due to strict SaveV3 schema and determinism invariants).
- **Human Review Necessary:** Yes (whether ~2% operator rounding loss matters enough to touch `industry_4m` determinism).

### K. Remaining Equipment / Module Effects Not Tested in Actual Scenes
- **Issue ID:** Audit System 20 (`docs/GAMEPLAY-AUDIT-4V-II.md`), `4V3-01` follow-up
- **Current Status:** PARTIAL / OPEN
- **Evidence:** `GAMEPLAY-AUDIT-4V-II.md` System 20 notes `test_audit_4v3_qa.gd` G proved `mod_mobility` (+14% speed) and `mod_shield` / armour damage reduction in the scene, while damage (`mod_overclock`), mining (`mining_speed_mult`), harvest (`harvest_speed_mult` / `bio_yield_bonus`), and oxygen (`oxygen_drain_mult`) modules were asserted only via rule functions/callers. (`mod_efficiency` lamp drain was subsequently verified in `test_survival_recovery_4w04_qa.gd`.)
- **Relevant Source Files:** `scripts/game/guardian_progression_4r.gd` (lines 353–450), `scripts/player/player_controller.gd`, `scripts/world/harvest_controller.gd`, `scripts/world/forest_landing.gd`, `tests/qa/test_audit_4v3_qa.gd`.
- **Dependencies:** Issue G (Mounted Mobility).
- **Severity:** P2
- **Minimal Acceptance Criteria:** Scene QA equips and exercises each remaining suit module (`mod_overclock`, `mod_mining`, `mod_harvest`, `mod_oxygen`) with real production actions (shot damage, ore mining time, harvest time/yield, underwater O2 drain) and verifies equip/unequip/reload conservation.
- **Recommended Implementation Model:** Hydrogen
- **Human Review Necessary:** No.

### L. Other Unresolved PARTIAL Systems from the 47-System Audit
- **Issue ID:** Audit Systems 01, 08, 10, 14, 20 (`docs/GAMEPLAY-AUDIT-4V-II.md`) + `4V3-03` (`docs/BUG-REGISTER-4V-III.md`) + `HANDOFF-4W-05C.md` underground gaps
- **Current Status:** PARTIAL / OPEN (updated with 4W-05C evidence)
- **Evidence:**
  - Systems `01` (Main menu -> Issue F), `08` (Camera -> Issue E), `20` (Suit modules -> Issue K) are tracked above.
  - System `14` (Tree cutting): **Verified locally in 4W-05C** (`HANDOFF-4W-05C.md` § C0-F: real `E` at starter tree, charge consumption, move-cancel, reload persistence).
  - System `10` (Environmental collisions): **Partly verified in 4W-05C** (§ C4A: crystal pillars, prism veins, dungeon gate pillar, smelter, defense wall, construction pillar, field storage). Remaining: ship hull and other machine/building models not walked into individually.
  - `4V3-03` / `F4` (Resonance Altar immediate double-E rematch): altar spawns at `cfg.home` immediately on reward claim, allowing accidental rematch on double-tap `E`.
  - `HANDOFF-4W-05C.md` § Remaining genuine limitations: ~70 supported underground modules share tested code paths but were not individually simulated underground.
- **Relevant Source Files:** `scripts/world/guardian_controller.gd` (`_sync_all`), `tools/build_forest_landing.gd`, `tests/qa/test_audit_4v3_qa.gd`, `tests/integration/test_building_world_4w05c.gd`.
- **Dependencies:** Issue E, F, K.
- **Severity:** P3
- **Minimal Acceptance Criteria:** Verify ship hull + representative remaining machine colliders via real walk/dash; resolve or confirm `4V3-03` altar grace delay/offset (1 s cooldown or offset); close remaining System 10 & 14 audit status in docs.
- **Recommended Implementation Model:** Hydrogen
- **Human Review Necessary:** Yes for `4V3-03` (altar delay/placement design preference).

### M. Ordinary Modal Simulation Consistency
- **Issue ID:** Unnumbered (`HANDOFF-4W-04.md` § S2, `HANDOFF-4W-05A.md` § A3)
- **Current Status:** CONFIRMED OPEN
- **Evidence:** Per `HANDOFF-4W-05A.md` § A3 Subsystem Pause Matrix: under ordinary modals (`[I]`, `[O]`, `[H]`, Dialogue, Civ, Beacon), `GuardianBoss` and Dungeon/Defense `Enemy4O` freeze via `combat_paused()`, whereas field `PrototypeEnemy`, `CrystalGuardian`, `AethronBoss`, and `WildlifeBody` keep running. Additionally, `HANDOFF-4W-04.md` § S2 notes scene transitions started from inside non-load panels were not tested.
- **Relevant Source Files:** `scripts/world/forest_landing.gd` (`combat_paused()`), `scripts/world/prototype_enemy.gd`, `scripts/world/crystal_guardian.gd`, `scripts/world/aethron_boss.gd`, `scripts/world/wildlife_body.gd`.
- **Dependencies:** Issue B (AETHRON ordinary-modal pause policy).
- **Severity:** P2
- **Minimal Acceptance Criteria:** Consistent, documented policy for all combat/hostile actors under `combat_paused()` (at minimum `AethronBoss` and `CrystalGuardian`—and `PrototypeEnemy` if approved—freeze alongside `GuardianBoss`/`Enemy4O`), plus scene QA for transitions triggered while a non-load modal is open.
- **Recommended Implementation Model:** Sonnet Medium
- **Human Review Necessary:** Yes (confirm whether field enemies/wildlife should keep moving or freeze during `[I]`/`[O]`/`[H]`).

---

## 2. QA Reliability Backlog (For Phase 4W-05E)

| # | Item | Classification | Evidence & Notes | 05E Acceptance Criteria |
|---|---|---|---|---|
| 1 | **Standalone QA false PASS risk** | **CONFIRMED / OPEN** | `HANDOFF-4W-02A.md`, `4W-04.md`, `4W-05A.md`: `tests/run_tests.gd` has `OS.add_logger` catching `ERROR_TYPE_SCRIPT`, but standalone `tests/qa/test_*.gd` scripts use their own counters and exit 0 on mid-script errors. | All standalone `tests/qa/test_*.gd` scripts share a common runner/logger helper that fails & exits non-zero on any `ERROR_TYPE_SCRIPT` (verified with negative control). |
| 2 | **Missing completion markers** | **CONFIRMED / OPEN** | `HANDOFF-4W-04.md` § S3: older scripts (e.g., `test_wetland_ecology.gd`) lack `MIN_CHECKS` guards and standard `PASSED n FAILED m` summary lines. | Every standalone QA script asserts `MIN_CHECKS` / completion flag and emits a standardized `RESULT` summary line; zero silent early-return passes. |
| 3 | **Script errors before main suite loop** | **CONFIRMED / OPEN** | `HANDOFF-4W-02A.md` line 91: `tests/run_tests.gd` `Logger` only attributes script errors during an active suite window; errors during preload/init before the loop are unattributed. | `tests/run_tests.gd` records pre-loop `ERROR_TYPE_SCRIPT` events and fails the overall run with non-zero exit if any occur. |
| 4 | **Web `alpha-4v` mining reliability** | **CONFIRMED (root cause) / UNVERIFIED (CI pending)** | Failed step 8 in CI `48686697404` (att 1), `48735821424`, `48812247171`. Commit `5772a52` diagnosed `walkTo` tolerance (`1.8154 m` > `1.8 m` `range_m`) and tightened `web_playthrough_4v.mjs` approach; CI `48910811815` running. *(Do not duplicate active Claude investigation.)* | CI `alpha-4v` passes consistently on `5772a52+`; `interact_diag` remains in place for first-failure attribution. |
| 5 | **`commercial-4u` cave transition reliability** | **UNVERIFIED (non-reproduced)** | Failed once in `48686697404` attempt 1 at step 17 (`pos=19.15,0,8.52`); passed in attempt 2 and `48812247171`. Root cause of that single occurrence not proven. | Bounded `DIAG[...]` remains active on step 17; verify stability across consecutive CI runs or isolate SwiftShader frame-timing tolerance. |
| 6 | **`commercial-4u` Beacon navigation reliability** | **UNVERIFIED (non-reproduced)** | Failed once in `48782551270` at step 13; passed 22/22 in `48812247171` after bounded walk/watchdog update. Original stall root cause not proven. | Step 13 `WALKPATH-FAIL` + `DIAG` stay active; no unbounded loops; passes cleanly across CI runs. |
| 7 | **Previously observed Web QA hangs** | **FIXED (for 4U) / OPEN (other Web scripts)** | `web_playthrough_4u.mjs` fixed in `56e7eb2` (per-walk deadline, 50-min watchdog, bounded `browser.close`). Other `tests/web/*.mjs` scripts have not been audited for unbounded `walkTo` / `browser.close` hangs. | Audit all 10 `tests/web/*.mjs` scripts to enforce per-walk deadlines, script-level wall-clock watchdogs, and bounded `browser.close()`. |
| 8 | **Memory loop and reload soak coverage** | **OPEN / UNVERIFIED** | `memory_audit_4v.gd` (300-load) passed in 4V-II; `test_reload_soak_4o.gd` (20/0) passes; `tools/qa/memory_loop_4o.gd` noted unverified in `HANDOFF-4W-04.md`; 4W-05B/C states not yet covered by a fresh 300-load soak. | Run `memory_audit_4v.gd` (300-load) and `memory_loop_4o.gd` on current 4W-05C/D state; confirm 0 leaks, 0 orphans, 0 replaced-state retention. |
| 9 | **Actual tested SHA vs documentation SHA** | **CONFIRMED / OPEN** | Repeated across 4W-02A..4W-05C: handoff doc commits follow CI-tested SHAs, or CI runs on intermediate SHAs (`48910811815` on `5772a52`). | Record exact `CI_TESTED_SHA` vs `DOC_HEAD_SHA` (and `git diff --name-only <tested>..<head>` = docs-only) in every handoff gate. |
| 10 | **Human playtest not yet performed** | **NEEDS HUMAN REVIEW** | Explicitly noted across `HANDOFF-4W-04.md`, `4W-05A.md`, `4W-05B.md`, `4W-05C.md`, `GAMEPLAY-AUDIT-4V-II.md`. | Owner executes `docs/parallel/OWNER-PLAYTEST-CHECKLIST-4X.md` after Phase 4W-06 integration. |
| 11 | **Real GPU verification not yet performed** | **UNVERIFIED / NEEDS HUMAN REVIEW** | All headless/CI runs use dummy renderer or SwiftShader; RTX 3050 hardware benchmark (`benchmark_4v.gd`) and visual inspection pending. | Run non-headless GPU benchmark and visual check on target PC hardware (RTX 3050) post-06. |
