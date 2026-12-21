# STARLiT V1 — RC2-A รายงานความสมบูรณ์เชิงเทคนิค (Technical Integrity Recovery)

- **บทบาทผู้ดำเนินการ**: Principal Gameplay Engineer & Technical Architect
- **ขอบเขตงาน**: `RC2-A Technical Integrity Recovery` (แก้ Release Blockers ด้านคณิตศาสตร์การต่อสู้, Modal Hazard Pause, SaveV3 Consistency, Atomic Crafting, และ 2 Legacy Regressions เท่านั้น)
- **Repository**: `https://github.com/uiu82465231-ui/bingoo`
- **Integration Branch**: `fix/starlit-v1-rc2-recovery`
- **Pinned RC1 Baseline SHA**: `4f54363bf19c28350bfb09ed69eda697ed360823` (`feat/starlit-s15-bosses-ship-repair-release`)
- **Sprint 14 Ancestor SHA**: `3db0b050f450f9d8ca7892c341bb3a9f8f26c581` (ยืนยัน `git merge-base --is-ancestor` = `0`)
- **Final Code & Regression SHA (ผ่านชุดทดสอบเต็มทั้งหมด)**: `5344ff311ac0aad489c714ee0902c91bcbcc1e76` *(Commit เอกสารฉบับนี้อยู่ถัดจาก SHA ดังกล่าวโดยไม่มีการแก้ไขโค้ดเกมหรือโค้ดทดสอบ)*
- **Engine / Stack**: Godot `4.7.2-stable`, GL Compatibility, Jolt Physics, Pure GDScript
- **Branch Safety**: `origin/main` (`67c1347af75591c8d36c49586d99f99b60c093dd`) และ `origin/playtest` (`ee9aadab65c32c88eb7111256e127cb797e7a30c`) **ไม่ถูกแก้ไข**, Draft PR `#3` **ไม่ถูก Merge**, ไม่มีการ Deploy หรือ Force Push, และ RC1 Audit worktree เดิมถูกเก็บไว้เป็นหลักฐานไม่ถูกแก้ไข

---

## 1. สรุปสถานะข้อบกพร่องในขอบเขต RC2-A

| BUG ID | หัวข้อ | สถานะ | Commit SHA |
|---|---|---|---|
| **BUG-01** | Guardian 3-prong `sweep` (`resonance_beam` / `current_surge`) ยุบแฉก `-39°/0°/+39°` ทับกันใน `_tick_tracking()` | **`FIXED AND VERIFIED`** | `96451955a2fcce9ada654fdd3ceb75b50e2a364c` |
| **BUG-06** | Environmental hazards สร้างดาเมจระหว่างเปิด Blocking Modal (`_tick_thorns`, Bonus: Underground non-`phase4j_ui` modal & Underwater timer) | **`FIXED AND VERIFIED`** | `b733b3da2e47a42dbf74a8c27e1ffd60eb5b132a` |
| **BUG-07A** | SaveV3 consistency validation ขาดการตรวจข้ามระบบ (`scene_id`, `planet_id`, defeat/claim/install, habitat `repaired`, Menu import path) | **`FIXED AND VERIFIED`** | `e5a6549b3f4570e71c3f51623a5bfe529570ac8e` |
| **BUG-07B** | `GameState1B.craft()` rollback พัง (`trial` ถูกแก้แล้ว), เรียก `apply_upgrade()` ก่อนหักของ, ไม่ตรวจความจุ Locker/Energy rollback | **`FIXED AND VERIFIED`** | `6efa02cb44fe8b919a604081ed7a7ec5991b3dba` |
| **LEGACY-A** | `test_forest_landing`: CargoLocker prompt ไม่ตรงกับ Ship HUD ในโหมด default headless (multi-physics-tick per process frame) | **`FIXED AND VERIFIED`** | `5344ff311ac0aad489c714ee0902c91bcbcc1e76` |
| **LEGACY-B** | `test_sprint2_world_wrap`: Rover WorldWrap camera jump = `1.045 m` เมื่อเกิด frame hitch ระหว่างโหลด chunk หลังขึ้นรถ | **`FIXED AND VERIFIED`** | `5344ff311ac0aad489c714ee0902c91bcbcc1e76` |
| **BUG-02..05, 08..10** | Standard Mode Isolation, Combat/Boss Balance, Rover Shallow-Sea Softlock, Visual/UI Polish, Hardware Acceptance | **`DEFERRED`** (นอกขอบเขต RC2-A -> ส่งต่อใน `RC2-B-HANDOFF.md`) | — |

---

## 2. รายการ Commits บน `fix/starlit-v1-rc2-recovery`

1. `96451955a2fcce9ada654fdd3ceb75b50e2a364c` — `fix(rc2): preserve guardian sweep geometry`
2. `b733b3da2e47a42dbf74a8c27e1ffd60eb5b132a` — `fix(rc2): respect hazard modal pause`
3. `e5a6549b3f4570e71c3f51623a5bfe529570ac8e` — `fix(rc2): validate expedition save invariants`
4. `6efa02cb44fe8b919a604081ed7a7ec5991b3dba` — `fix(rc2): make crafting transaction atomic`
5. `5344ff311ac0aad489c714ee0902c91bcbcc1e76` — `fix(rc2): sync ship HUD prompt and clamp camera hitch delta`
6. *(Docs commit ปัจจุบัน)* — `docs(rc2): add RC2-A technical integrity, regression and RC2-B handoff`

---

## 3. การยืนยันสาเหตุและแนวทางแก้ไข (Confirmed Reproduction & Root Causes)

### 3.1 BUG-01 — Guardian 3-Prong Sweep Geometry (`FIXED AND VERIFIED`)
- **การ Reproduce ก่อนแก้ (RC1 `4f54363`)**:
  - ทดสอบกับทั้ง Rift Monolith (`kryolith`, ท่า `resonance_beam`) และ Tidal Conduit (`neravoss`, ท่า `current_surge`) ครบทั้ง Phases 1, 2, 3
  - เริ่มต้นมุมพัด 3 แฉกแยกกัน `-39° / 0° / +39°` แต่เมื่อผ่าน `_tick_tracking()` เพียง 1–5 physics ticks ทั้ง 6 เคสยุบมุมเหลือ `sep=[0.00°, 0.00°, 0.00°]` (FAIL 6/6)
- **Root Cause**:
  - `scripts/world/guardian_boss.gd:748-751` (`_make_attack`, `"sweep"`) สร้างพัด 3 แฉกด้วย `dir.rotated(offset)` แต่ไม่ได้บันทึก `offset` ไว้ใน shape entry
  - `scripts/world/guardian_boss.gd:845-850` (`_tick_tracking`) วนเขียน `s["dir"] = dir` ทับทุกแฉกโดยตรง ทำให้แฉกซ้ายและแฉกขวาถูกทับด้วยทิศกลางตั้งแต่ tick แรก
- **การแก้ไข**:
  - บันทึก `"offset_rad": offset` ในแต่ละแฉกของ `"sweep"` ใน `_make_attack()`
  - ใน `_tick_tracking()` คำนวณทิศแต่ละแฉกจากฐาน `attack.dir` โดยตรง: `var s_dir := dir.rotated(offset_rad) if offset_rad != 0.0 else dir` (ไม่สะสม offset ซ้ำทุก tick) ส่ง `s_dir` ให้ทั้ง `s["dir"]`, `lane_length()`, และ `GuardianTelegraph4W.update_pose()` เพื่อให้ Visual Telegraph และ Hit Detection Geometry ตรงกัน 100%
  - ท่า `rect` เดี่ยวใน Legacy Mode (`offset_rad == 0.0`) คงพฤติกรรมเดิมทุกประการ
- **หลักฐานหลังแก้**: `test_rc2a_sweep_geometry` (`PASSED 45 FAILED 0`), `test_guardian_attacks_4w1b` (`PASSED 63 FAILED 0`), `test_guardian_combat_4w1b_qa` (`308 passed, 0 failed`), `test_s15_rules` (`PASSED 136 FAILED 0`)

---

### 3.2 BUG-06 — Environmental Hazard Damage During Protected Modals (`FIXED AND VERIFIED`)
- **การ Reproduce ก่อนแก้ (RC1 `4f54363`)**:
  - ยืนในดงหนามไม่เปิดไฟฉายแล้วเปิด Inventory `[I]`, Crafting `[O]`, Map `[M]`, หรือ Nested Modal (`Beacon + Inventory`) -> ผู้เล่นโดนดาเมจ (`hp=5 -> 3`) และ `_thorn_cooldown` ยังเดินต่อ (`0.500 -> 0.917`) (FAIL 4/4)
  - **Bonus Bug ที่ยืนยันจากการตรวจ Hazard ทั้งหมดในโค้ด**:
    1. `scripts/world/underground_controller.gd:899` ส่ง `ui_paused or (space and frozen)` เข้า `ug.tick(...)` โดย `ui_paused` ตรวจแค่ `phase4j_ui.is_open()` ทำให้ใน Legacy Mode เมื่อผู้เล่นเปิด Blocking Modal ตัวอื่น เช่น Field Journal `[F1]` หรือ Beacon Panel ค่า Spore Gas / Thermal Heat ใต้ดิน L-2/L-4/L-5 ยังเพิ่มขึ้นและทำดาเมจ (`gas=50.30 -> 57.05`, `heat=49.40 -> 35.90`)
    2. `scripts/game/underwater_state.gd:144-190` + `scripts/game/game_state_1b.gd:339-340`: ใน Legacy Mode ขณะดำน้ำและเปิด `[I]` O2 และแรงดันน้ำยังลด/ทำดาเมจต่อ และใน Standard Mode การส่ง `simulate_pressure = false` ทำให้ `_press_dmg_t` ถูกรีเซ็ตเป็น `0.0` แทนที่จะแช่แข็ง (เปิดช่องกดเปิด-ปิด `[I]` รีเซ็ตตัวนับแรงดัน)
- **Root Cause**:
  - `scripts/world/forest_landing.gd:1228-1248` (`_tick_thorns`) ไม่เคยตรวจ `combat_paused()`
  - `scripts/world/underground_controller.gd:899` จำกัด `frozen` ไว้เฉพาะ `space` Mode
  - `scripts/game/underwater_state.gd` ไม่มีพารามิเตอร์ `modal_paused` สำหรับแช่แข็งนาฬิกา O2/แรงดันขณะดำน้ำ
- **การแก้ไข**:
  - `scripts/world/forest_landing.gd`: ใน `_tick_thorns(delta)` ตรวจ `var paused := combat_paused()`; เมื่อ `paused == true` แช่แข็ง `_thorn_cooldown` และข้าม `player.take_hit(...)` แต่ยังคงเรียก `_apply_gear_effects(in_unlit)` เพื่อให้ `_apply_pending_heal()` ยังฮีลได้ทันทีเมื่อกดใช้ Medpatch ใน Inventory (รักษาสัญญา `4W-05D D1.4` และ `4W-04` ordinary modal policy โดยไม่เปลี่ยนกฎความหิว/กระหายใน Legacy Mode)
  - `scripts/world/underground_controller.gd:899`: เปลี่ยนเป็น `ui_paused or frozen` เพื่อให้ Blocking Modal ทุกตัวแช่แข็ง hazard ใต้ดินครบทั้ง Standard และ Legacy
  - `scripts/game/underwater_state.gd` & `scripts/game/game_state_1b.gd`: เพิ่มพารามิเตอร์ `modal_paused := false` (ส่ง `freeze_suit` = `combat_paused()`) เพื่อแช่แข็ง `oxygen`, `_o2_dmg_t`, และ `_press_dmg_t` ขณะดำน้ำภายใต้ Blocking Modal โดยไม่รีเซ็ตตัวนับเป็น 0
- **หลักฐานหลังแก้**: `test_rc2a_modal_hazards` (`PASSED 36 FAILED 0`), `test_core_integrity_4w05a_qa` (`108 passed, 0 failed`), `test_modal_policy_4w05d_qa` (`83 passed, 0 failed`), `test_s14_survival_qa` (`PASSED 47 FAILED 0`)

---

### 3.3 BUG-07A — SaveV3 Consistency & Controlled RC1 Migration (`FIXED AND VERIFIED`)
- **การ Reproduce ก่อนแก้ (RC1 `4f54363`)**:
  - Case A (0 บอส, 3 installed, `expedition_complete=true`): ผ่านทั้ง `import_json()` และ `load_into()` ด้วย `Status.OK`
  - Case B (`repaired=false`, `expedition_complete=true`, `console_seen=false`, `game_time_ms=0`): ผ่านด้วย `Status.OK`
  - Case C (`scene_id="INVALID_SCENE_XYZ"`): ผ่าน `import_json()` ด้วย `Status.OK` (และ `MainMenuOverlay` Import ข้าม `phase2b.set_zone()` + `_supported_checkpoint()`)
- **Root Cause**:
  - `scripts/game/save_service.gd`: `import_json()` ไม่ได้ใช้ header validation เดียวกับ `read()` จึงข้าม `scene_id`, `planet_id`, และกติกา v1/v2 phase blocks
  - `scripts/game/game_state_1b.gd:768-780` (`valid_ship_parts()`): บรรทัด 774 ตรวจ `guardians.is_defeated(gid)` เฉพาะเมื่อ `expected == 1` (ชิ้นส่วนยังอยู่ใน locker) พอติดตั้งแล้ว `expected` เป็น `0` จึงไม่เคยตรวจว่าบอสถูกปราบจริงหรือไม่ และไม่ตรวจเงื่อนไข `expedition_complete`
  - `scripts/s15/finale_s15.gd:35` และ `scripts/ui/phase4j_ui.gd:464-485`: ไม่ได้ตรวจ `habitat.repaired` ก่อนเริ่ม Launch Checks / Finale
  - `scripts/ui/main_menu_overlay.gd:443-444`: แทนค่า `host.state = fresh; host._apply_world()` โดยตรง ไม่ผ่าน pipeline เดียวกับ `ForestLanding.load_game()`
- **การแก้ไข**:
  - `scripts/game/save_service.gd`: แยก `_parse_and_validate_header(text, label)` ใช้ร่วมกันทั้ง `read()` และ `import_json()` (ตรวจ JSON, `save_version`, v1/v2 phase blocks, `scene_id == "forest_landing"`, และ `planet_id` allowlist)
  - `scripts/game/game_state_1b.gd`:
    - เสริม `valid_ship_parts()` ตรวจทุกชิ้นส่วนว่า `(claimed or installed_part)` ต้องมี `habitat.enabled` และ `guardians.is_defeated(gid)` จริง, Legacy save (`not habitat.enabled`) ห้ามถือชิ้นส่วนยาน, และ `expedition_complete` ต้องมี `installed.size() == 3` พร้อมบอสทั้ง 3 ถูกปราบ
    - เพิ่มกฎ required habitat state + **Controlled RC1 Migration** ใน `load_dict()`: หาก `habitat.enabled and expedition_complete and not repaired` -> ยอมรับและปรับ `repaired = true` (โดยคง `energy_kj = 0.0` ไม่แจกพลังงานฟรี) เฉพาะเซฟที่ผ่านเงื่อนไขผลิตจริงจาก RC1 (บอสทั้ง 3 ถูกปราบ, ชิ้นส่วนครบ 3/3, `console_seen == true`, `game_time_ms > 0.0`); ส่วนเซฟปลอม/ไม่สอดคล้องจะถูกปฏิเสธด้วย `Status.INVALID` แบบ atomic ไม่ทับ state เดิมและไม่เขียนทับไฟล์บนดิสก์
  - `scripts/s15/finale_s15.gd` & `scripts/ui/phase4j_ui.gd`: บังคับ `host.state.habitat.repaired` ก่อนเริ่ม Launch Checks และ Finale เพื่อไม่ให้เซฟใหม่เกิดสถานะไม่สอดคล้องอีก
  - `scripts/world/forest_landing.gd` & `scripts/ui/main_menu_overlay.gd`: แยก `apply_loaded_state(fresh)` จาก `load_game()` และให้ `Menu_import_json` เรียกใช้เส้นทางเดียวกัน
- **หลักฐานหลังแก้**: `test_rc2a_save_invariants` (`PASSED 54 FAILED 0`), ชุด save ทั้งหมด 6 suites (`PASSED 296 FAILED 0`), `test_s15_rules` (`PASSED 136 FAILED 0`), `test_s14_rules` (`PASSED 36 FAILED 0`), `test_s15_release` (`PASSED 71 FAILED 0` + `EXPEDITION_RESTART_OK`)

---

### 3.4 BUG-07B — Atomic Crafting Transaction Rollback (`FIXED AND VERIFIED`)
- **การ Reproduce ก่อนแก้ (RC1 `4f54363`)**:
  - คราฟต์ `craft_oxygen_capsule` เมื่อทั้ง Bag และ Locker เต็ม (bounded) -> `craft()` คืน `""` (สำเร็จปลอม), หัก `glowroot`/`ore_cyan` และพลังงาน `1.0 kJ` ทิ้งไปโดยผู้เล่นได้ `oxygen_capsule = 0`!
  - คราฟต์ multi-output (`craft_capture_capsule_basic`, output = 2) เมื่อมีที่ว่างเพียง 1 -> หักวัตถุดิบครบแต่ได้ของไม่ครบ
  - ใน `game_state_1b.gd:591, 605, 615, ...` ตัวแปร rollback `trial` ถูกเรียก `trial.remove(from_bag)` ไปแล้วก่อนใช้ rollback ทำให้ rollback คืน bag ที่โดนหักไปแล้ว และ `guardians.apply_upgrade()` ถูกเรียกก่อนหักวัตถุดิบ
- **Root Cause**:
  - `scripts/game/game_state_1b.gd:567-661`: ไม่ได้แยก snapshot ก่อนทำธุรกรรมออกจาก `trial`, ไม่ตรวจ `trial_locker.space_for(out_id)` สำหรับจำนวน `out_n - to_bag`, ไม่เช็คผลคืนค่าของ `bag.remove`/`locker.remove` ในสาขา `PROTECTION`, เรียก `guardians.apply_upgrade()` ก่อนหักของ, และหัก `habitat.draw_energy(1.0)` โดยไม่มี rollback
- **การแก้ไข**:
  - `scripts/game/guardian_state.gd`: เพิ่มฟังก์ชัน pure `can_apply_upgrade(recipe_id)` ตรวจเงื่อนไขโดยไม่ mutate และให้ `apply_upgrade()` เรียกใช้
  - `scripts/game/game_state_1b.gd`: ปรับ `craft()` เป็น 2-phase atomic transaction:
    1. Validate ทุกเงื่อนไขก่อน mutate (recipe, station, `energy_kj >= 1.0`, `count > 0`, วัตถุดิบรวม, unique gear/tool/protection/cargo/upgrade via `can_apply_upgrade`, และจำลอง `trial_bag` + `trial_locker` เพื่อตรวจความจุจริง `out_n` หลังหักวัตถุดิบ)
    2. Snapshot `bag_before`, `locker_before`, `energy_before` ก่อน commit; หากขั้นตอนใดล้มเหลว (remove, `draw_energy`, `apply_upgrade`, หรือ `left_locker != 0`) ทำ rollback ครบทั้ง 3 อย่างทันที
- **หลักฐานหลังแก้**: `test_rc2a_craft_atomic` (`PASSED 19 FAILED 0`), `test_crafting_lifecycle_4v3` (`PASSED 23 FAILED 0`), `test_phase4s_sandbox` (`PASSED 54 FAILED 0`), `test_s14_rules` (`PASSED 36 FAILED 0`)

---

### 3.5 Legacy Regression Failures (A & B) (`FIXED AND VERIFIED`)
- **Failure A — `test_forest_landing :: nearby CargoLocker prompt matches Ship HUD`**:
  - **Root Cause**: ใน Windows default headless หนึ่ง `_process` frame อาจมีหลาย `_physics_process` ticks (`proc=1 phys=13`). `ForestLanding._update_interaction()` อัปเดต `interact_target` ใน `_physics_process` แต่ `hud.refresh()` (ซึ่งอัปเดต `_ship_hud.offer`) รันเฉพาะใน `_process()` ทำให้ `_ship_hud.offer` ค้างข้อความของ PetPad ไว้จนกว่าจะถึง `_process` ถัดไป
  - **Fix**: เพิ่ม `Hud1B.sync_prompt(prompt: String)` ใน `scripts/ui/hud_1b.gd` อัปเดต `_prompt.text` และ `_ship_hud.offer` เฉพาะเมื่อข้อความเปลี่ยน (zero allocation / zero redraw เมื่อคงเดิม) และเรียกต่อท้าย `_update_interaction()` ใน `scripts/world/forest_landing.gd`
- **Failure B — `test_sprint2_world_wrap :: S2 rover: camera on the rover moved by the same delta, no whip (jump=1.045)`**:
  - **Root Cause**: เมื่อ `rv.board()` เปลี่ยน `camera_rig.target` จาก player มายัง `rv.body` (ห่าง `2.6 m`) และเกิด frame hitch ระหว่าง `ensure_floor_for()` โหลด chunk (`delta ≈ 0.0734s`), สูตร `2.6 * (1 - exp(-7.0 * 0.0734)) = 1.045 m` ทำให้กล้องกระชากเกิน `1.0 m` ในเฟรมเดียว
  - **Fix**: ใน `scripts/world/camera_rig.gd` (`_process(delta)`) จำกัด step ของการ smooth กล้องเป็น `var dt := minf(delta, 1.0 / 30.0)` (พฤติกรรมที่ `>= 30 FPS` เหมือนเดิม 100% แต่กันกล้องกระชากเวลาเกิด hitch โหลด chunk) — ไม่ลด assertion และไม่ขยาย tolerance ในเทสต์
  - **หมายเหตุ RC2-D**: ปัญหา Rover ขับลง Shallow Sea แล้วลงไม่ได้ (`BUG-08`) ยังถูก **DEFERRED** ไว้สำหรับ RC2-D ตามขอบเขต Section 08

---

## 4. รายชื่อไฟล์ที่แก้ไขและเพิ่มทั้งหมด (Files Changed)

### Production Scripts (12 ไฟล์ — net `+65` บรรทัด)
- `scripts/world/guardian_boss.gd` — เก็บ `offset_rad` และหมุน sweep จาก base direction
- `scripts/world/forest_landing.gd` — modal pause ใน `_tick_thorns()`, แยก `apply_loaded_state()`, เรียก `hud.sync_prompt()`
- `scripts/world/underground_controller.gd` — ส่ง `ui_paused or frozen` ให้ `ug.tick()`
- `scripts/game/underwater_state.gd` — เพิ่ม `modal_paused` แช่แข็งตัวนับ O2/แรงดันขณะดำน้ำ
- `scripts/game/game_state_1b.gd` — ส่ง `freeze_suit` เข้า `uw.tick()`, เสริม `valid_ship_parts()` + controlled RC1 migration, ทำ `craft()` เป็น atomic rollback
- `scripts/game/guardian_state.gd` — เพิ่ม `can_apply_upgrade()` แบบ pure
- `scripts/game/save_service.gd` — แยก `_parse_and_validate_header()` ใช้ร่วมกันทั้ง `read()` และ `import_json()`
- `scripts/s15/finale_s15.gd` — บังคับ `habitat.repaired` ก่อน launch finale
- `scripts/ui/phase4j_ui.gd` — บังคับ `habitat.repaired` ใน Ship Repair Console launch checks
- `scripts/ui/main_menu_overlay.gd` — `Menu_import_json` เรียก `host.apply_loaded_state(fresh)`
- `scripts/ui/hud_1b.gd` — เพิ่ม `sync_prompt(prompt)`
- `scripts/world/camera_rig.gd` — clamp `_process` hitch `dt = minf(delta, 1.0 / 30.0)`

### Regression Test Files (5 ไฟล์ใหม่ + 2 ไฟล์อัปเดต)
- `tests/integration/test_rc2a_sweep_geometry.gd` *(ใหม่ — 45 assertions)*
- `tests/integration/test_rc2a_modal_hazards.gd` *(ใหม่ — 36 assertions)*
- `tests/unit/test_rc2a_save_invariants.gd` *(ใหม่ — 54 assertions)*
- `tests/unit/test_rc2a_craft_atomic.gd` *(ใหม่ — 19 assertions)*
- `tests/integration/test_rc2a_legacy_sync.gd` *(ใหม่ — 4 assertions)*
- `tests/qa/test_s15_rules.gd` *(อัปเดต — เพิ่ม 4 assertions สำหรับ BUG-07A + ตั้ง `repaired=true` บน permutation fixture)*
- `tests/run_tests.gd` *(อัปเดต — ลงทะเบียน 5 suites ใหม่ -> รวม 113 suites)*

### Documentation Deliverables (3 ไฟล์ใหม่)
- `docs/RC2-A-TECHNICAL-INTEGRITY.md`
- `docs/RC2-A-REGRESSION-RESULTS.md`
- `docs/RC2-B-HANDOFF.md`

---

## 5. การควบคุม Baseline Performance (Section 09)

ตรวจสอบ `git diff 4f54363bf19c28350bfb09ed69eda697ed360823..5344ff311ac0aad489c714ee0902c91bcbcc1e76 -- scripts/`:
- **Dynamic Lights ที่เพิ่ม**: `0`
- **Fullscreen Shaders ที่เพิ่ม**: `0`
- **Global Scene Scans ที่เพิ่ม**: `0`
- **Per-frame Node/Resource Allocations ที่เพิ่ม**: `0` *(มีเพียง `trial_bag` / `trial_locker` `RefCounted` ใน `GameState1B.craft()` ซึ่งทำงานเฉพาะเมื่อผู้เล่นกดคราฟต์)*
- **Unbounded Collections / Orphan Nodes ที่เพิ่ม**: `0`
- Save validation ทำงานแบบ O(N) ตามขนาดข้อมูลเฉพาะตอน load/import เท่านั้น ไม่เพิ่มภาระใน gameplay frame
