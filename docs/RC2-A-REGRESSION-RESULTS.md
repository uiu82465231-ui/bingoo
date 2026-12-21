# STARLiT V1 — RC2-A ผลการทดสอบ Regression (Before-Fix vs After-Fix)

- **Branch**: `fix/starlit-v1-rc2-recovery`
- **Pinned RC1 Baseline SHA**: `4f54363bf19c28350bfb09ed69eda697ed360823`
- **Final Verified Code & Regression SHA**: `5344ff311ac0aad489c714ee0902c91bcbcc1e76`
- **Engine**: Godot `4.7.2-stable` (`Godot_v4.7.2-stable_win64_console.exe`), Windows x64 Headless, Isolated `APPDATA` Profiles ต่อชุดทดสอบ
- **หมายเหตุด้าน QA Guard**: กติกา 4 ข้อของ `tools/qa/qa_guard.sh` (exit code = 0, ไม่มี `SCRIPT ERROR` / `ERROR:` / `Parse Error` / `Failed to load script`, มี completion marker ที่ `FAILED 0`, และจำนวน checks ผ่านเกณฑ์ขั้นต่ำ) ถูกตรวจสอบครบทุกชุดผ่าน PowerShell runner เนื่องจาก MSYS2/Git Bash ถูกบล็อกระดับ DLL (`-1073741502`) ภายใน Windows sandbox

---

## 1. ผลทดสอบก่อนแก้ไข (Before-Fix Baseline บน RC1 `4f54363`)

| ชุดทดสอบ | ประเภท | ผลก่อนแก้ (RC1 `4f54363`) | หมายเหตุหลักฐาน |
|---|---|---|---|
| `RC2-A TDD Probe: Sweep + Modal Hazards` | Native Integration | **`PASSED 47 FAILED 11`** | ยืนยัน sweep ยุบ 6/6 (`kryolith`/`neravoss` p1-p3 -> `sep=0.00°`), thorns เจ็บใน `[I]`/`[O]`/`[M]`/Nested 4/4, และ Bonus UG L-2 gas/heat ไม่หยุดใน `[F1]` 1/1 |
| `RC2-A TDD Probe: SaveV3 + Craft Atomic` | Native Unit | **`PASSED 21 FAILED 11`** | ยืนยัน `import_json` รับ `INVALID_SCENE_XYZ`, Case A 0-boss+3-installed ผ่านทั้ง `import_json`/`load_into`, Case B forged ผ่าน, และ full bag+bounded locker ทำลายวัตถุดิบ+พลังงาน |
| `Legacy test_forest_landing` (default headless) | Native Integration | **`PASSED 141 FAILED 1`** | Reproduce `nearby CargoLocker prompt matches Ship HUD` ได้ 100% (`proc=1 phys=13`) |
| `Legacy test_forest_landing` (`--fixed-fps 60`) | Native Integration | `PASSED 142 FAILED 0` | พิสูจน์ว่ารากสาเหตุคือ `_process` vs `_physics_process` sync lag |
| `Legacy Main Headless` (RC1 Audit 108 suites) | Native Headless | **`PASSED 6830 FAILED 2`** | CargoLocker HUD mismatch + Rover WorldWrap `jump=1.045` |
| `tests/qa/test_s14_rules.gd` | Fixture / Rules | `PASSED 36 FAILED 0` | Baseline ก่อนแก้ |
| `tests/qa/test_s14_survival_qa.gd` (`--fixed-fps 60`) | Native Simulation | `PASSED 47 FAILED 0` | Baseline ก่อนแก้ |
| `tests/qa/test_s15_rules.gd` | Fixture / Rules | `PASSED 132 FAILED 0` | Baseline ก่อนแก้ |
| `tests/qa/test_s15_release.gd` (`--fixed-fps 60`) | Native Simulation + Restart | `PASSED 71 FAILED 0` + `EXPEDITION_RESTART_OK` | Baseline ก่อนแก้ |

---

## 2. ผลทดสอบหลังแก้ไข (After-Fix บน `5344ff311ac0aad489c714ee0902c91bcbcc1e76`)

### 2.1 ชุดทดสอบหลักตามข้อกำหนด Section 10

| ชุดทดสอบ | ประเภท | Suites | Assertions Passed | Failed | Engine/Script Errors | Exit Code | สถานะ |
|---|---|---|---|---|---|---|---|
| **Full Legacy Main Headless (`tests/run_tests.gd`, `STARLIT_RULES=legacy`)** | Native Headless (Unit + Integration, รวม 5 RC2-A suites ใหม่) | **113** | **6,991** | **0** | **0** | `0` | **PASS** |
| **Sprint 14 Rules (`tests/qa/test_s14_rules.gd`)** | Fixture / Rules | 1 | **36** | **0** | **0** | `0` | **PASS** |
| **Sprint 14 Survival QA (`tests/qa/test_s14_survival_qa.gd`, `--fixed-fps 60`)** | Native Simulation | 1 | **47** | **0** | **0** | `0` | **PASS** |
| **Sprint 15 Rules (`tests/qa/test_s15_rules.gd`)** | Fixture / Rules | 1 | **136** | **0** | **0** | `0` | **PASS** |
| **Sprint 15 Release (`tests/qa/test_s15_release.gd`, `--fixed-fps 60`)** | Native Simulation + Fresh Process Restart | 1 (+child) | **71** | **0** | **0** | `0` | **PASS (`EXPEDITION_RESTART_OK`)** |

### 2.2 ชุดทดสอบเจาะจงหลังแก้แต่ละ Patch (Focused Regression Verification)

| BUG / พื้นที่ | ชุดทดสอบ | Assertions Passed | Failed | Engine Errors | ผล |
|---|---|---|---|---|---|
| **BUG-01** | `tests/integration/test_rc2a_sweep_geometry.gd` (ใหม่) | **45** | 0 | 0 | **FIXED AND VERIFIED** |
| **BUG-01** | `tests/unit/test_guardian_attacks_4w1b.gd` | **63** | 0 | 0 | **PASS** |
| **BUG-01** | `tests/qa/test_guardian_combat_4w1b_qa.gd` (`--fixed-fps 60`) | **308** | 0 | 0 | **PASS** |
| **BUG-06** | `tests/integration/test_rc2a_modal_hazards.gd` (ใหม่) | **36** | 0 | 0 | **FIXED AND VERIFIED** |
| **BUG-06** | `tests/qa/test_core_integrity_4w05a_qa.gd` (`--fixed-fps 60`) | **108** | 0 | 0 | **PASS** |
| **BUG-06** | `tests/qa/test_modal_policy_4w05d_qa.gd` (`--fixed-fps 60`) | **83** | 0 | 0 | **PASS** |
| **BUG-07A** | `tests/unit/test_rc2a_save_invariants.gd` (ใหม่) | **54** | 0 | 0 | **FIXED AND VERIFIED** |
| **BUG-07A** | All 6 Save Suites (`v1`, `v2`, `v3`, `compat_4o`, `candidate_4w06`, `rc2a_save_invariants`) | **296** | 0 | 0 | **PASS** |
| **BUG-07B** | `tests/unit/test_rc2a_craft_atomic.gd` (ใหม่) | **19** | 0 | 0 | **FIXED AND VERIFIED** |
| **BUG-07B** | `tests/unit/test_crafting_lifecycle_4v3.gd` | **23** | 0 | 0 | **PASS** |
| **BUG-07B** | `tests/unit/test_phase4s_sandbox.gd` | **54** | 0 | 0 | **PASS** |
| **LEGACY-A/B** | `tests/integration/test_rc2a_legacy_sync.gd` (ใหม่) | **4** | 0 | 0 | **FIXED AND VERIFIED** |
| **LEGACY-A** | `tests/integration/test_forest_landing.gd` (default headless ไม่ใส่ `--fixed-fps`) | **142** | 0 | 0 | **FIXED AND VERIFIED** |
| **LEGACY-B** | `tests/integration/test_sprint2_world_wrap.gd` (default headless) | **141** | 0 | 0 | **FIXED AND VERIFIED** |

---

## 3. รายละเอียด Regression Tests ที่เพิ่มใหม่ (162 Assertions ใหม่)

1. **`tests/integration/test_rc2a_sweep_geometry.gd` (45 checks)**:
   - แยกทดสอบ Rift Monolith (`kryolith` / `resonance_beam`) และ Tidal Conduit (`neravoss` / `current_surge`) ครบ Phases 1, 2, 3
   - ยืนยันมุม `-39° / 0° / +39°` แยกกันชัดเจนและไม่สะสม offset ที่ ticks 1, 5, 10, 60 ขณะพัดหมุนตามผู้เล่น
   - ยืนยัน Visual Telegraph yaw (`atan2(d.x, d.y)`) และ metadata ตรงกับ Damage Geometry ทุกแฉก
   - ยืนยัน hit detection แฉกนอกแยกจากแฉกกลางและมี safe gap ระหว่างแฉก
   - ยืนยัน Modal Pause หยุด tracking, Retreat/Death ล้าง danger zones, Reload ล้าง active attack, และ Legacy `resonance_beam` คงเป็น single-beam `rect`
2. **`tests/integration/test_rc2a_modal_hazards.gd` (36 checks)**:
   - ทดสอบหนามบนพื้นกับ Inventory `[I]` (real `InputEventKey`), Crafting `[O]`, Map `[M]`, Star Map, Pause Menu, Settings, Focus Loss, และ Nested Modal (`[I]` + `beacon_panel`)
   - ยืนยัน HP ไม่ลด, `_thorn_cooldown` แช่แข็ง, การใช้ Medpatch ใน `[I]` ยังฮีลได้ทันที, ปิด UI แล้วหนามกลับมาทำดาเมจ, และ Save/Reload ไม่ทิ้ง modal ownership ค้าง
   - ยืนยัน Standard Mode O2 + biome exposure timer แช่แข็งใน `[I]`, Underground L-2 gas/heat แช่แข็งภายใต้ `[F1]` Journal ใน Legacy Mode, และ Underwater O2/pressure timers แช่แข็ง (ไม่ถูกรีเซ็ต) ภายใต้ `[I]`
3. **`tests/unit/test_rc2a_save_invariants.gd` (54 checks) + `tests/qa/test_s15_rules.gd` (+4 checks)**:
   - ยืนยัน Valid Legacy SaveV3, Valid S14 Standard migration, Valid S15 partial progress + repeated deterministic loads
   - ยืนยัน Rejection แบบ atomic ทั้ง `import_json()` และ `load_into()` สำหรับ: `INVALID_SCENE_XYZ`, `mars_invalid`, SaveV1+`phase2b`, duplicate installed ID, unknown installed ID, Case A (0 defeat + 3 installed + complete), partial installed without defeat, claimed in locker without defeat, installed without claimed, Legacy holding ship part, Case B forged (unrepaired + complete without console/time), corrupt JSON, unsupported version
   - ยืนยัน live state และ golden save file บนดิสก์ไม่เปลี่ยนแปลงแม้แต่ไบต์เดียวหลัง rejection
   - ยืนยัน Controlled RC1 Migration สำหรับเซฟผลิตจริงจาก RC1 (`repaired=false` + 3 defeated + 3 installed + `console_seen=true` + `game_time_ms > 0`) ยอมรับและ normalize `repaired=true` โดยไม่แจกพลังงาน (`energy_kj == 0.0`)
4. **`tests/unit/test_rc2a_craft_atomic.gd` (19 checks)**:
   - ครบทั้ง 10 เคส: successful craft (deduct 1x / output 1x / energy 1.0 kJ 1x), repeated press, missing inputs, failed station, insufficient energy + offline relay, full bag + bounded full locker rollback, freed-slot craft, multi-output (`craft_capture_capsule_basic`, output=2) ทั้ง partial-capacity rollback (1/2) และ full success (2/2), upgrade precondition + non-mutation, batch crafting (`SandboxState4S.craft_batch_supply`), และ save/reload หลัง failed craft
5. **`tests/integration/test_rc2a_legacy_sync.gd` (4 checks)**:
   - ยืนยัน Ship HUD prompt ซิงก์กับ `CargoLocker` ใน physics tick เดียวกันโดยไม่รอ `_process`
   - ยืนยัน `CameraRig._process(0.25)` ไม่กระชากเกิน `0.75 m` ในเฟรมเดียว และ `1/60s` คงสูตรเดิม 100%

---

## 4. Remaining Failures & GitHub CI Status

- **Remaining Automated Failures ในขอบเขต RC2-A**: **0** (`PASSED 6991 FAILED 0` บน Legacy 113 suites, `0` failures บน S14/S15/4W-05A/4W-05D/4W-1B QA)
- **GitHub Actions CI Status**:
  - `.github/workflows/deploy-playtest.yml` กำหนด `on.push.branches: [playtest, 'feat/starlit-s*']` และ `workflow_dispatch:` โดยมี guard `deploy.if: github.ref == 'refs/heads/playtest'` (ปลอดภัย ไม่ deploy เมื่อรันบน feature branch)
  - สาขา `fix/starlit-v1-rc2-recovery` จึงไม่ auto-trigger บน push และใน session นี้ `gh auth status` ยังไม่ได้ล็อกอิน (`You are not logged into any GitHub hosts`) จึงไม่สามารถเรียก `gh workflow run` จาก CLI ได้โดยตรง
  - **Action สำหรับ Owner / PM เพื่อรัน CI (ไม่ Deploy)**:
    - เปิด `https://github.com/uiu82465231-ui/bingoo/actions/workflows/deploy-playtest.yml` -> กด **Run workflow** -> เลือก Branch **`fix/starlit-v1-rc2-recovery`** (หรือรัน `gh auth login` แล้วใช้ `gh workflow run deploy-playtest.yml --ref fix/starlit-v1-rc2-recovery`)
- **Known Limitations**:
  - ชุดทดสอบในรอบนี้เป็น Native Headless บน Windows x64 (ตรวจสอบแล้วครบทุกกฎของ `qa_guard.sh`); การตรวจ WebGL2 Playwright (`web_space_survival_release.mjs`) และ Packaged Windows EXE (`STARLiT.exe`) บน RTX 3050 ยังต้องอาศัย GitHub Actions run บน `fix/starlit-v1-rc2-recovery` และรอบ acceptance (RC2-E)
  - ข้อบกพร่องนอกขอบเขต RC2-A (`BUG-02`–`BUG-05`, `BUG-08`–`BUG-10`) ยังค้างอยู่ตามแผน และทำให้สถานะ Release รวมของ STARLiT V1 ยังอยู่ที่ **HOLD** จนกว่าจะปิด RC2-B/C/D/E
