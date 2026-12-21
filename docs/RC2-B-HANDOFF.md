# STARLiT V1 — RC2-B Handoff (ต่อจาก RC2-A Technical Integrity Recovery)

- **Baseline ที่ส่งมอบให้ RC2-B**: Branch `fix/starlit-v1-rc2-recovery` (ต่อยอดจาก Pinned RC1 `4f54363bf19c28350bfb09ed69eda697ed360823`, Code+Regression SHA `5344ff311ac0aad489c714ee0902c91bcbcc1e76`)
- **สถานะ RC2-A**: ปิด Release Blockers เชิงเทคนิคครบตามขอบเขต (**BUG-01, BUG-06, BUG-07A, BUG-07B, LEGACY-A, LEGACY-B = `FIXED AND VERIFIED`**) โดยไม่มีการแก้ไข `main` หรือ `playtest` และรักษาชุดทดสอบ Legacy 113 suites (`6991/6991`) + S14 + S15 ผ่าน 100%
- **คำเตือน**: **ห้ามเริ่ม RC2-B โดยพลการก่อนได้รับอนุมัติจาก Project Manager** และห้าม Merge PR #3 หรือ Deploy จนกว่าจะผ่านเกณฑ์ทุกเฟส

---

## 1. งานที่ยังค้างอยู่และจัดลำดับถัดไป (Recommended Next Work)

### Phase RC2-B — Standard Mode Isolation & Survival Economy Loop (`BUG-04`, `BUG-05`)
> **ความสำคัญ**: สูงสุดถัดไป (P1 Release Blockers — แก้ Dual-Ship Paradox, Legacy Leaks, และทำให้ Habitat + Hydroponics มีความหมายจริง)
1. **`BUG-04` (Dual-Ship Paradox & Legacy Leaks in Standard Mode)**:
   - แยก Feature Gate เมื่อ `state.habitat.enabled == true`: ซ่อน/ปิดการทำงานของยาน Legacy ที่สมบูรณ์ (`Level/Ship` Cockpit Star Map, Clone Bay, Pet Pad, Galley, Broken Incubator) ไม่ให้ขัดกับ `CrashedStarshipS13`
   - ปิดหรือซ่อนโลก Legacy ที่ละเมิด Zero-Earth Rule ใน Standard Mode: รังนกโดนัท+ไข่ขาว (โดยเฉพาะรังที่ทะลุตู้ปลูก Bio-Polymer), Nomad Trader, Settlements 16 NPCs, 4 Legacy Dungeons, Raids, รั้วไม้/ป้าย Quarry
   - ปิดคีย์/แท็บ Legacy (`[O]` Workbench, `[B]` Build Mode, `[H]` Companions, `[8]` Industry, `[F2]`/`[F4]` Quests/Factions) ใน Standard Mode และปรับข้อความ Pause Menu ไม่ให้แสดง `"VERDANT MOON · Closed Alpha (4V) · Raids: Standard"`
   - **ข้อควรระวัง**: ต้องรักษา `STARLIT_RULES=legacy` ให้ใช้งานระบบเดิมได้ครบ 100% เพื่อไม่ให้ Legacy 113 suites พัง
2. **`BUG-05` (Survival Economy Exploits & Habitat/Farming Bypass)**:
   - ปิดการเติม O2 ฟรีบนยาน Legacy (`state.location == "ship"`) ใน Standard Mode เมื่อยังไม่ซ่อม Habitat
   - ปิดการผลิต Power Cell ฟรีไม่จำกัดจาก Lumen Battery Station (`1 cell / 10s`) ใน Standard Mode
   - จำกัด `Deposit All -> Locker` ให้ใช้ได้เฉพาะระยะใกล้ Habitat/Locker (ปิด remote deposit จากกลางลานบอส) และปิด `[O]` Legacy Workbench ใน Standard Mode
   - ตรวจสอบ `REEF_VENT` ใน `guardian_controller.gd:354-370` ไม่ให้เป็น duplicate O2 writer หรือฮีล HP ฟรีไม่จำกัด
   - ตรวจสูตร Solar กลางคืนใน `HabitatStateS14.tick_grid()` ให้พลังงานลดลงจริงยามค่ำคืน เพื่อให้ Energy Crystals มีความหมายเชิงการเล่น
   - **หมายเหตุจาก RC2-A**: ตอนนี้ `FinaleS15.start()` และ `Phase4JUI` บังคับ `habitat.repaired == true` เรียบร้อยแล้ว ทำให้ผู้เล่นใหม่ไม่สามารถ Launch จบเกมโดยไม่ซ่อม Habitat ได้อีกต่อไป

---

### Phase RC2-C — Combat Power & Three Alien Bosses Rebalance (`BUG-02`, `BUG-03`)
> **ความสำคัญ**: P1 Release Blockers — คืนคุณค่าให้กับ Boss Encounters, Energy Crystals, และ Bio-Polymer Protection
1. **`BUG-02` (Dead `consume_weapon_energy()` & 2.68s Starter Rifle TTK)**:
   - เชื่อม `SandboxState4S.consume_weapon_energy()` (หรือ Suit Power / Power Cell economy) เข้ากับระบบยิงจริงใน `PlayerController`
   - ปิดการรับดาเมจช่วง `AWAKENING` และปรับ HP / Weak Point window ของบอส Standard ทั้ง 3 ตัว (`neravoss`, `vespara`, `kryolith`) ให้การต่อสู้มีจังหวะอ่านท่า-หลบ-สวนกลับที่สนุก (เป้า ~60–120 วินาที) และทำให้ Prepared Equipment (`Pressure Seal`, `Spore Filter`, `Thermal Protection`, `Power Cells`, `Oxygen Capsules`) สร้างความได้เปรียบที่มีความหมายจริง
2. **`BUG-03` (0m Strict Boss Arena Reset & Cramped Spore Sovereign Arena)**:
   - คืน leash margin (`arena_rect.grow(...)`) + เพิ่ม Grace Timer ~2.5s พร้อมคำเตือนบน HUD ก่อนรีเซ็ตบอส
   - ขยายลาน Spore Sovereign (`vespara`) จาก `8.0×6.6m` เป็น `≥ 13×11m` และเพิ่มเครื่องหมายขอบลานบนพื้นให้ผู้เล่นมองเห็นชัดเจน

---

### Phase RC2-D — Traversal Softlock, Visual Obstruction & Audio/UI Fixes (`BUG-08`, `BUG-09`, `BUG-10`)
1. **`BUG-08` (Rover Shallow-Sea Softlock — Deferred จาก RC2-A Section 08)**:
   - แก้ `scripts/world/rover_controller.gd:484-487` (`_land_ahead()`): เรียก `_over_water(probe_pos)` เสมอโดยไม่รอให้ `hit.position.y < p.y - 0.3` (เพราะพื้น Shallow Sea S12B อยู่ที่ `y = 0.0`)
   - เพิ่ม Emergency Return-to-Pad และปรับ `max_slope_deg` ให้เหมาะกับเนิน Crater Plains
   - เพิ่ม regression test ขับ Rover เข้าหา Shallow Sea chunk แล้วยืนยันว่ารถหยุดก่อนขอบน้ำและไม่เคยเข้าสู่สถานะ `find_exit_spot() == null`
2. **`BUG-09` (Critical Visual / Readability Defects)**:
   - แก้เสาผลึก 2D บังหน้า Rift Monolith (`vis_11`), แก้ฉากหลังท้องฟ้าอวกาศใต้น้ำ Tidal Conduit (`vis_12`), เพิ่ม Hit-Flash feedback เมื่อยิงบอสใน Standard Mode, และปรับฉากจบ Finale (`vis_15..17`) ให้ยานที่ซ่อมครบ 3/3 บินขึ้นโดยไม่ติดปีกหัก/กองดินเดิม
3. **`BUG-10` & P2 Polish**:
   - แก้ Title Screen music context (`victory` -> `main_menu`), ตรวจ UI clipping ที่ `800×600`, และตรวจ Occlusion Fade / Station label clutter

---

### Phase RC2-E — CI Green Verification & Windows Hardware Acceptance
1. Dispatch `.github/workflows/deploy-playtest.yml` บน integration branch (`fix/starlit-v1-rc2-recovery`) และยืนยันครบทั้ง 14 jobs (รวม `web-export`, `web-qa` Playwright, `windows-export`) โดย `deploy` ถูก skip ตาม guard
2. ดาวน์โหลด packaged `STARLiT.exe` ใหม่ ตรวจ SHA256SUMS + Build Info SHA และทำ Interactive Windows RTX 3050 Hardware Acceptance (1080p/60 FPS, Input, Audio, Full Playthrough, Bosses, Finale, Fresh Restart) ก่อนเสนอขอ Owner Approval

---

## 2. เกณฑ์ความปลอดภัยที่ RC2-B ต้องยึดถือต่อเนื่อง

- ห้ามแก้ `main` / `playtest`, ห้าม Merge PR #3, ห้าม Deploy, ห้าม Force Push
- ห้ามรื้อ SaveV3 schema หรือทำลาย backward compatibility ของ Legacy SaveV3 / S14 Standard Save / RC1 Controlled Migration ที่ผ่าน `test_rc2a_save_invariants.gd` แล้ว
- รันชุดทดสอบ 5 ชุดหลัก (`test_rc2a_*`, `test_s14_rules`, `test_s14_survival_qa`, `test_s15_rules`, `test_s15_release`, และ Full Legacy `run_tests.gd`) หลังทุก Milestone โดยไม่ลด assertion หรือขยาย tolerance
