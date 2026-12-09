# STARLiT — Phase 4W-01A Handoff (to 4W-01B)

Branch: `claude/starlit-phase-4w-weapon-foundation` (not merged, not deployed; `main` untouched; no force-push).
Source: `claude/starlit-gameplay-quality-audit` @ `95243c2`. CI: run 48305781349 green on `655da0b` (headless 3488 / 0, weapon QA 40 / 0, Web QA 10 / 10 groups, deploy skipped). Details in PROGRESS-4W-01A.md.

## What 4W-01A delivers

| ID | Status | Evidence |
|---|---|---|
| 4W0-02 universal 240 ms cooldown | **FIXED** | each weapon fires at `attack_interval_ms / fire_rate_mult`; measured within 1 ms at 30 / 60 / 120 Hz (QA I1, unit timer tests) |
| 4W0-03 Guardian `take_hit` ignored raw damage (shotgun 150 / trigger) | **FIXED** | `WeaponCombat4W.guardian_hit`; shotgun 81.25 / trigger point blank, pellets kept and summed (QA S1–S3, E-series) |
| Guardian effects leaking onto other weapons (rifle 46 + Venom with Venom selected) | **FIXED** (found in A1) | `weapon_effects_for(wid)`; rifle 30, no DoT (QA E4) |
| Double-counted 4R `damage_bonus` / baked `fire_rate_mult` | **FIXED** (data + runtime) | WEAPON-SYSTEM §1b |
| Non-starter weapons dealt raw `base_damage` as HP units to ordinary creatures | **FIXED** | scaled to the rifle with carry (`creature_units`) |
| Blade / Arc hit through walls, Arc chained into dead targets | **FIXED** | line of sight + alive checks (QA S6b–d) |
| Shotgun weaker than the rifle point blank after the fix (11 / pellet) | **BALANCE CHANGE** | `base_damage` 11 → 13 (documented) |
| Combat feedback (BLOCKED / OUT OF RANGE / ×N / graze / Venom ticks) | DONE, rate-limited | WEAPON-SYSTEM §6 |
| Save safety | VERIFIED | no transient combat field in saves (QA R2); reload = world reset (R4, R8) |
| Performance | CPU / headless only | PROGRESS §Performance; no GPU / RTX 3050 claim |

## Preserved

4V3-01, 4V3-06, 4W0-01 and 4W-00B behaviour: their suites stay green (main suite, `test_audit_4v3_qa`, 4U, 4R, 4S, 4G, 4K,
camera / RMB / boss QA). Guardian HP, AI and arenas are unchanged. RMB is still not click-to-fire / click-to-move. No ammunition.

## Open for 4W-01B (not touched here)

1. **4V3-05 shared charge attack** (deferred by the brief).
2. **Balance**: the Tidal cannon (254 trigger DPS on land) and the Venom rifle (222 + 8 DoT) are about 2× the rifle. The Arc has no niche against a single Guardian. See WEAPON-BALANCE.
3. `energy_cost` is still not consumed at fire time (`consume_weapon_energy` has no caller). Wiring it is a design decision (the brief forbids *mandatory* ammunition).
4. Status labels without mechanics: shotgun `knockback`, Tidal `hydro_surge`. The 4S `weak_point_multiplier` is unused (Guardians use the 4G weak point).
5. Cooldown HUD: `CooldownTimer.fraction_left()` exists; no HUD ring is drawn yet.
6. Venom on ordinary creatures (no DoT; they die in 1–5 units). A creature HP / weapon-role pass is needed.
7. **UNVERIFIED**: real-input claim walk to Kryolith's pedestal after a Venom win. The test agent stopped 2.3 m short (approach geometry). The rules are verified in other runs; the agent's path needs a look.
8. 4W0-04 (first-hit carry on the player), 4W0-05 (broth while downed), 4W0-06 (mount speed), 4W0-08 (armour max HP at craft time) and the max-HP / SaveV3 architecture are still open, as classified in INDEPENDENT-REVIEW-4W-00B.
9. `fire_at` CPU cost rose (LOS rays per target); it is still well under a millisecond per trigger. Watch it on low-end Web.

## Needs human review

Combat feel (cadence, shotgun spread ±16°, popups, BLOCKED text) has only been judged by headless agents. **NEEDS HUMAN REVIEW** on
the playtest build before any release claim.
