# STARLiT — Phase 4G Handoff (Planet Guardians, Boss Encounters & Planet Progression)

## 1. สถานะการทำงานและขอบเขต Git
- **Working Directory**: `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`
- **Branch / Base**: `fix/starlit-night-rover-qa` (base `4fd0784`)
- **สถานะ Git**: **ยังไม่ได้ commit, push, merge หรือ deploy** ตามข้อตกลง (เก็บงาน Phase 4D + 4E + 4F + 4G ครบถ้วนใน working tree ปัจจุบัน และคง `build/`, `.godot/`, `.playtest-profile/` ไว้นอก Git)

---

## 2. ไฟล์ใหม่และไฟล์ที่แก้ไขใน Phase 4G

### ไฟล์ใหม่
- `data/definitions/guardians_4g.json` — ข้อมูลบอสทั้ง 3 ตัว, เฟส, สกิล, จุดอ่อน (`1.75x`), ระดับอาวุธ (`30 / 52 / 85`), ระดับเกราะ (`+2 / +4 Max HP`), และ Next Sector (`cinder_spire`)
- `scripts/game/guardian_state.gd` (`class_name GuardianState`) — กฎความก้าวหน้าบอส, Guardian Cores, Guardian Codex BBCode, การอัปเกรดอาวุธ/เกราะ, การเปิด Ship Navigation Core และ SaveV3 `"guardians"` + migration
- `scripts/world/guardian_boss.gd` (`class_name GuardianBoss`) — คอนโทรลเลอร์บอสแบบใช้ซ้ำได้ (10 states, 3 phases, telegraph, weak-point window, arena leash/reset)
- `scripts/world/guardian_controller.gd` (`class_name GuardianController`) — ตัวจัดการสปอว์น/ซิงก์บอสทั้ง 3 ตัว, แท่นรางวัล Core แบบไม่ซ้ำ, Drone scan Kryolith และ Crystal Abyss Oxygen Vent
- `tools/art/paint_phase4g_guardians.py` + `assets/sprites/guardians/*.png` (38 ไฟล์ HD-2D + `_glow`)
- `tests/qa/test_phase4g_qa.gd` — ชุดทดสอบอัตโนมัติ 24 รายการ
- `tests/web/web_playthrough_4g.mjs` — ชุดทดสอบ Web build + SaveV3 persistence 6 รายการ
- `docs/GUARDIAN-DESIGN.md`, `docs/TESTING-4G.md`, `docs/HANDOFF-4G.md`

### ไฟล์ที่แก้ไข
- `data/definitions/content_1b.json` — เพิ่มวัตถุดิบบอส 6 ชนิด, อาวุธ/เกราะอัปเกรด 4 ชิ้น และสูตรคราฟต์ 4 สูตรที่ Ship Cargo Locker
- `scripts/game/game_state_1b.gd` & `scripts/game/save_service.gd` — เชื่อม `state.guardians`, SaveV3 `"guardians"` และ hook การคราฟต์อัปเกรดอาวุธ/เกราะ
- `scripts/world/crystal_guardian.gd` — เปลี่ยนชื่อ local enum เป็น `StalkerMode` เพื่อไม่ให้ชน global `class_name GuardianState`
- `scripts/world/forest_landing.gd` — เชื่อม `guardian_ctl`, การยิงทำดาเมจบอส, ปุ่ม `[E]` รับรางวัลแท่น Core และเผยแพร่ `window.__starlit.guardians`
- `scripts/ui/hud_1b.gd` — เพิ่ม `BossPanel` ด้านบนกลางจอพร้อมเลื่อน `_toast` อัตโนมัติไม่ให้ซ้อนทับ
- `scripts/world/phase2b_controller.gd` — เพิ่ม Guardian Codex ใน Star Map และปุ่ม `[C]` เปิดใช้งาน Ship Navigation Core เมื่อครบ `3/3 Cores`

---

## 3. เส้นทางทดลองเล่นใน F5 สำหรับเจ้าของโปรเจกต์
1. **เปิดเกมหลักด้วย F5** (`scenes/world/forest_landing.tscn`)
2. **Vespara, The Brood Sovereign (Brood Sanctuary — ป่าตะวันตก)**:
   - เดินไปทางตะวันตกเฉียงเหนือของค่ายไปยังลาน Brood Sanctuary (`-14.5, 0, -10.2`)
   - สู้ครบ 3 เฟส หลบการพุ่งช่วง Telegraph แล้วยิงจุดอ่อนช่วง `WEAK POINT EXPOSED (1.75x DMG)`
   - กด `[E]` ที่แท่นรางวัลรับ **Brood Core (1/3)** + วัตถุดิบ กลับยานไปคราฟต์ **Weapon Tier 2** / **Armor Tier 1** ที่ Cargo Locker (`[C]`)
3. **Kryolith, The Crystal Titan (Crystal Highlands)**:
   - เดินทางไปโซน **Crystal Highlands** (`53.0, 0, -10.5`)
   - กด `[G]` บิน Survey Drone เข้าใกล้ Kryolith เพื่อสแกนปลดล็อกจุดอ่อนใน Guardian Codex
   - ปราบ Kryolith และกด `[E]` รับ **Crystal Core (2/3)** จากนั้นคราฟต์ **Weapon Tier 3** ที่ยาน
4. **Neravoss, The Abyssal Leviathan (Crystal Abyss — ใต้น้ำ)**:
   - เตรียมชุดดำน้ำครบ (`Pressure-Resistant Suit` + `Advanced Oxygen Tank`) แล้วกด `[V]` ดำน้ำลงสู่ **Crystal Abyss** (`54.0, 0, -72.0`)
   - ใช้ **Oxygen Vent** (`48.0, 0, -68.5`) เติมออกซิเจนระหว่างสู้ ปราบ Neravoss และรับ **Abyssal Core (3/3)**
5. **ปลดล็อก Next Sector (Cinder Spire)**:
   - กลับขึ้นยาน ไปที่ Cockpit กด `[E]` เปิด **Star Map** จะเห็น **Guardian Codex (3/3 Cores)**
   - กด `[C]` เพื่อเปิด **Ship Navigation Core** → ปลดล็อก **Next Sector: Cinder Spire** และเซฟอัตโนมัติใน SaveV3

---

## 4. สรุปผลทดสอบทั้งหมด
- **Headless Suite**: `1393/1393` PASS
- **QA Suites (8 ชุด)**: Phase 4G `24/24`, Phase 4F `37/37`, Phase 4E `35/35`, Wetland `6/6`, Phase 4D `44/44`, Visual Overhaul `31/31`, Feedback Ridge `11/11`, Traverse Lab `21/21` — **0 failed**
- **Web QA (5 ชุด)**: `web_boot` `4/4`, `save_qa_1b` `4/4`, `web_playthrough_4e` `6/6`, `web_playthrough_4f` `6/6`, `web_playthrough_4g` `6/6` — **0 console errors**
- **RTX 3050 6GB Benchmarks**: VSync ON `143.7–144.1 FPS` (720p & 1080p) | VSync OFF `299.8–342.9 FPS` (720p) / `250.7–293.3 FPS` (1080p)
