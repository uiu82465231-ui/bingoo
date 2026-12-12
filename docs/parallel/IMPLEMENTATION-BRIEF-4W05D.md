# STARLiT — Phase 4W-05D Implementation Brief & Work Package Plan

- **Reference Branch:** `claude/starlit-4w05c-building-world` @ `5772a52`
- **Goal:** Close remaining approved gameplay defects and audit gaps (Issues A–M in `GAMEPLAY-CLOSURE-REGISTER-4W05D.md`) with minimal context, token cost, and a single consolidated CI run.
- **Scope Guardrails:** Do **not** introduce new gameplay systems. Do **not** begin 05D implementation until 05C CI (`48910811815`) and owner decisions on open balance/policy items are confirmed.

---

## 1. Owner Decisions Required Before / During 05D

1. **Issue A (AETHRON HP):** Keep `780` HP (optional easy miniboss) or raise HP/shielding to a target TTK?
2. **Issue M (Ordinary Modal Policy):** Should field enemies (`PrototypeEnemy`, `CrystalGuardian`) freeze during `[I]`/`[O]`/`[H]` like `GuardianBoss`/`Enemy4O`, or stay active per 4W-04? *(Note: `AethronBoss` Issue B should freeze under `combat_paused()` regardless.)*
3. **Issue H (Companion Morale):** Keep morale as UI/care flavor or add a small non-punitive labor/stamina bonus?
4. **Issue I (Crystal Warden Rounding):** Keep integer `maxi(1, dmg / 2)` or add fractional carry for small companion hits?
5. **Issue J (Industrial Operator Rounding):** Accept ~2% integer truncation in 100 ms steps (preserving exact reload determinism) or add deterministic carry?
6. **Issue L (`4V3-03` Altar):** Add ~1 s grace cooldown or offset Resonance Altar spawn after first reward claim?

---

## 2. Work Packages & Execution Order

### Recommended Sequence
1. **WP-1 (Modal Simulation & AETHRON):** Issues **B + M + A** *(run first — touches `forest_landing.gd` and `aethron_boss.gd`)*
2. **WP-2 (Modules, Mounts & Scene Verification):** Issues **K + G + D + L (System 10 hull/machines)** *(parallelizable with WP-3/4 if file-separated, or sequential after WP-1)*
3. **WP-3 (Combat/UX Edge Cases):** Issues **C + I + L (`4V3-03` altar)**
4. **WP-4 (UI Keyboard Navigation & Camera Obstruction):** Issues **F + E** *(run F after WP-1 so modal ownership is settled)*
5. **WP-5 (Conditional Owner-Approved Items):** Issues **H + J** *(only if owner requests code changes)*

### Work Package Matrix

| WP | Issues | Shared / Overlapping Files | Regression Risk | Model | Can Run Together? |
|---|---|---|---|---|---|
| **WP-1** | **B, M, A** | `scripts/world/aethron_boss.gd`, `scripts/world/forest_landing.gd`, `data/definitions/underground_4k.json` | **Medium** (pause & boss state) | **Sonnet Medium** | Solve B + M + A together to edit `aethron_boss.gd` once |
| **WP-2** | **K, G, D, L (colliders)** | `tests/qa/test_audit_4v3_qa.gd`, `tests/qa/test_combat_balance_4w05b_qa.gd`, `scripts/player/player_controller.gd` | **Low** (mostly additive QA) | **Hydrogen** | Solve K + G together (`test_audit_4v3_qa.gd`); D & L independent |
| **WP-3** | **C, I, L (`4V3-03`)** | `tools/qa/combat_measure_4w05b.gd`, `scripts/world/enemy_4o.gd`, `scripts/world/guardian_controller.gd` | **Low–Medium** | **Hydrogen** (I, `4V3-03`) / **Sonnet Medium** (C) | Independent files; can run in parallel |
| **WP-4** | **F, E** | `scripts/ui/main_menu_overlay.gd`, `scripts/ui/*.gd`, `scripts/world/forest_landing.gd`, camera/fade scripts | **Medium** (UI focus & Web QA) | **Sonnet Medium** | F and E are independent, but F depends on WP-1 modal rules |
| **WP-5** | **H, J** | `scripts/game/companion_state.gd`, `scripts/game/industry_state.gd` | **High** (J: 4M/4P conservation & SaveV3 determinism) | **Sonnet Medium** (H) / **Sonnet High** (J, if coded) | Sequential; **do not** touch `industry_state.gd` without Sonnet High + full 4M/4P gate |

*Note on Neon / Opus:* Not required for any 05D package unless WP-5 Issue J requires redesigning `industry_4m` SaveV3 schema or WP-1 uncovers a structural pause-architecture conflict (none currently expected).

---

## 3. Overlap & Conflict Avoidance

- **`scripts/world/forest_landing.gd`:** Touched by WP-1 (`combat_paused()`), WP-2 (if any module hook is missing), and WP-4 (camera/UI focus). **Do not edit `forest_landing.gd` in parallel** — land WP-1 before WP-2/WP-4.
- **`scripts/world/aethron_boss.gd`:** Touched by both Issue A and Issue B. Keep both in WP-1.
- **`tests/qa/test_audit_4v3_qa.gd`:** Touched by WP-2 (Issues K, G). Batch into one edit.
- **`scripts/game/industry_state.gd`:** High-sensitivity deterministic simulation; isolate in WP-5 only if owner overrules the current integer-step trade-off.

---

## 4. Verification & CI Discipline (Cost Minimization)

- **Per-WP Local Gate:** Run only the relevant focused QA suite(s) + `tests/run_tests.gd` (`godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd`).
- **CI Dispatch:** **Zero intermediate CI dispatches.** Dispatch CI **once** after all approved 05D WPs are integrated on the 05D branch.
- **Phase 4W-05E Handoff:** Once 05D is green, execute 05E QA reliability hardening using the acceptance criteria in `GAMEPLAY-CLOSURE-REGISTER-4W05D.md` § 2:
  1. Shared `ERROR_TYPE_SCRIPT` logger + `MIN_CHECKS` / `RESULT` guard across all standalone `tests/qa/test_*.gd` scripts.
  2. Pre-loop script-error capture in `tests/run_tests.gd`.
  3. Wall-clock deadlines + watchdogs across all 10 `tests/web/*.mjs` scripts.
  4. Fresh 300-load `memory_audit_4v.gd` + `memory_loop_4o.gd` soak on 4W-05D state.
  5. Strict `CI_TESTED_SHA` vs `DOC_HEAD_SHA` tracking in handoff docs.
