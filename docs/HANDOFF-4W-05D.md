# HANDOFF 4W-05D · Gameplay Polish & Runtime Coverage

Branch `claude/starlit-4w05d-gameplay-polish` from `claude/starlit-4w05c-building-world` @ `ada2db3e0d788579884e7bc65872a8f1c012ae89`
(`5772a52` verified ancestor; `5772a52..ada2db3` = `docs/HANDOFF-4W-05C.md` only). Preparation branch
`gemini/hydrogen-starlit-4w05d-preparation` @ `7412e8d` read through `git show` only. `main` / `playtest` untouched. No merge, deploy, PR, 05E.

Legend: **[M]** measured in the running scene · **[F]** fixture coverage (state set up through shipped APIs, labelled in the test) · **[P]** pending owner decision/playtest.

## D1 Modal policy x AETHRON
- [M] Before: Esc / Star Map / focus loss froze AETHRON (true pause) but ordinary modals ([I] [O] [H], civ/dialogue/beacon owner) did not; with [I] open for 4 s during a telegraph the boss attacked (player HP 5 -> 3). `test_modal_policy_4w05d_qa`: 64 passed / 13 failed.
- Fix (smallest shared path): `AethronBoss._physics_process` honours `host.combat_paused()` like `GuardianBoss` / `Enemy4O`. After: 78 passed / 0 failed (opening, nested close, resume mid-telegraph by real key, Medpatch use while frozen, AETHRON excluded from the 3-id Guardian tracker incl. save/reload).
- [M] Defect found by re-running `tools/qa/aethron_fight_4w05b.gd`: AETHRON `defeated(boss)` was connected to `MusicDirector4V.on_victory(_gid: String)` -> engine error, no victory hold. Handler now takes a Variant; QA check fails before / passes after.
- [P] Issue M: field enemies, wildlife and AETHRON drones (`combat_hostile`) still run under ordinary modals (4W-04 policy). Not changed.

## D2 Runtime coverage (`test_runtime_coverage_4w05d_qa`, 105 passed / 0 failed)
- [M] mod_damage x1.178; mod_mining rock swing /1.30, flora/tree via harvest mult; Bio Harvester x1.35 + 1 yield; mod_env O2 x0.85 (x0.425 with Abyssal Rebreather); Mounted Mobility x1.139 on top of mount_scale 1.422 (foot 4.5, +module 5.13, mounted 6.4, +module 7.29), seam x=40 and ramp legs mounted without falling; module conservation, reload, 3rd-slot refusal.
- [M] Kryolith + Venom after reload: full real-input run 21/21 (fight 46.1 s, claim, K/L, WASD ship -> altar, E,E rematch 51.1 s, +5 items). The altar IS reachable. The 05B failure was harness: the explorer was at 1 HP, was killed by a `CrystalGuardian` while walking away, respawned at the clone bay, and the naive straight route stops at a crystal near (50.2, -3.6). Harness now walks ship -> gate -> planned approach.
- [M] Ship hull walls (West/East in+out, NorthLeft/Right out, SouthLow in), 5 ship stations and 8 machine/defense families solid (closest 0.71-1.58 m); spike trap walkable.
- [P] Finding: `OreNode` mining swing ignores `mining_speed_mult` while `mod_mining` text says "+30% faster mining & harvesting" (HarvestNode rock/vein/flora/tree do use it).
- [P] Design note: explorer at 1 HP right after a Guardian kill can be killed by a territorial CrystalGuardian.

## D3 Keyboard & camera
- [M] Before: first Tab/arrow in any modal focused nothing; HUD buttons (`Btn_menu_open`, `QuickbarSlot_*`, `QuickbarSwap`, `Btn_opening_skip`) took focus and sat in every modal's Tab chain; after a mouse click on "Menu [Esc]" + Esc, Space (dash) or Enter reopened the menu.
- Fix: HUD buttons `FOCUS_NONE` (mouse-only); `UiFocus` + `ForestLanding.sync_ui_focus/focus_active_modal/_active_modal_root`: open modal gets initial focus, Tab/Shift+Tab/arrows stay inside it, focus released when the last modal closes, nested menu over [I] returns focus to [I]. Bindings and 05A input isolation unchanged. `test_keyboard_camera_4w05d_qa`: 62 passed / 0 failed (10 passed / 7 failed with the source edits stashed). Esc still closes the whole menu rather than one sub-screen (kept; UX note).
- [M] Regressions: `test_core_integrity_4w05a_qa` 108/0, `test_phase4k_qa` 235/0, `test_camera_rmb_boss_qa` 42/0.
- Camera: [M] placed machines are <= 1.42 m tall and only cover the explorer's centre within ~0.8-1.6 m directly north of them. Crude cave sampling (31x31 grid, tall mesh AABB vs camera ray) shows 7-13 % of sampled cells behind a >=1.4 m mesh on L-1..L-3, but the cells include non-walkable ones; no reproduced readability defect, **no camera change made** (`CameraRig` unchanged). [P] human GPU playtest for occlusion in caves / tall props.

## D4 Balance evidence (nothing changed, all [P])
- [M] Underwater 60 s, Neravoss AI off, 5 m, held shoot (`tools/qa/underwater_dps_4w05d.gd`): Pulse Rifle 250 shots / 244-250 hits, 6222-6375 dmg, 103.7-106.3 DPS, 25.5 dmg/hit, 0.24 s interval. Tidal Pulse 288 shots / 288 hits, 10799 dmg, 180.0 DPS, 37.5 dmg/hit, 0.2087 s interval. Ratios: DPS 169-174 %, per-hit 147 %, rate 115 %; oxygen not limiting in 60 s. Upper edge of the provisional 135-170 % band.
- [M] AETHRON (780 HP): defeated in 4.2 s (Crystal Lance, re-run in 05D) / 4.8 s (Pulse, 05B), 0 damage taken, vs Guardians 37-97 s.
- [P] Trade-offs awaiting owner direction: HP (higher = more forgiving to 1-HP aftermath, less tension); morale effects (more feedback vs. more state to save/balance); damage/industry rounding (integer clarity vs. tiny-increment loss); altar repeat-E timing (anti-misclick vs. friction); AETHRON balance (raising HP/phases vs. keeping it an optional lore miniboss). The pause fix is independent of all of these.

## Gate
FILLED AT END (see bottom).
