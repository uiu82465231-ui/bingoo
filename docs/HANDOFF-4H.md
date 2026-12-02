# STARLiT — Phase 4H Handoff (Survival, Outpost Building & Ship Upgrades)

## 1. สถานะการทำงานและขอบเขต Git
- **Working Directory**: `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`
- **Branch / Base**: `fix/starlit-night-rover-qa` (base `4fd0784`)
- **สถานะ Git**: **ยังไม่ได้ commit, push, merge หรือ deploy** ตามข้อตกลง (เก็บงาน Phase 4D–4H ครบถ้วนใน working tree และคง `build/`, `.godot/`, `.playtest-profile/` ไว้นอก Git)

---

## 2. ปุ่มควบคุมจริง (InputMap ที่ตรวจสอบแล้วว่าว่าง)
- **`[B]`** (`build_mode`): เปิด/ปิดโหมดสร้างสิ่งก่อสร้างขณะเดินเท้าบนดาวแรก (ระงับการยิง LMB และคลิกเดิน RMB อัตโนมัติ)
- **`[1–4]` หรือ `[Tab]`**: เลือกโมดูลในโหมดสร้าง (`Field Storage`, `Power Unit`, `Water Condenser`, `Grow Bed`)
- **`[Z]`** (`build_rotate`): หมุนตำแหน่งตัวอย่างทีละ `45°` (ตรวจขอบจริงแบบ Rotated OBB)
- **`[LMB]` หรือ `[E]`**: ยืนยันการวางสิ่งก่อสร้าง
- **`[RMB]` / `[B]` / `[Esc]`**: ยกเลิกโหมดสร้าง
- **`[E]` / `[C]` / `[U]`** หน้าสิ่งก่อสร้าง:
  - `Field Storage`: `[E]` ฝากของ (รองรับย้ายบางส่วน), `[C]` ถอนของ, `[U]` รื้อ (ต้องนำของออกก่อน)
  - `Power Unit`: `[E]` ใส่ Battery Cell (`+60s`, สูงสุด `180s`), `[U]` รื้อ
  - `Water Condenser`: `[E]` ดื่มน้ำ (`+35 H2O`), `[C]` กรอกน้ำสะอาดใส่กระเป๋า (`water_clean`), `[U]` รื้อ (ต้องเก็บน้ำก่อน)
  - `Grow Bed`: `[E]` ปลูก `wetland_pollen` → `[E]` รดน้ำ (จากกระเป๋าหรือดึงจาก Condenser รัศมี `7.5m`) → `[E]` เก็บเกี่ยว `fruit_forest ×2`, `[U]` รื้อ
- **`[Tab]` + `[C]` ที่ Ship Cargo Locker**: สลับเลือกสูตรคราฟต์ชัดเจน (รวม **Ship Cargo Expansion: Bag 3→5 slots**) แล้วกด `[C]` เพื่อคราฟต์เฉพาะสูตรที่เลือก

---

## 3. จุดตั้งฐานที่รองรับและพิกัดแนะนำ
- **Ship Landing Yard**: พื้นที่ `Rect2(-7.5, -2.5, 19.0, 12.5)` — พิกัดแนะนำ `(4.5, 0.0, 3.8)` (หลบทางลาดยาน, Rover Bay, Drone Cradle และบ่อน้ำ)
- **East Field Outpost Clearing**: พื้นที่ `Rect2(10.5, 5.5, 9.5, 7.5)` — พิกัดแนะนำ `(16.5, 0.0, 10.5)` (ใกล้ Relay Camp และทางไป Quarry เดินทางถึงได้ทั้งเดินเท้าและ Rover)

---

## 4. ต้นทุนจริงและกติกาเวลา (Tuning ใน `data/definitions/outpost_4h.json`)
| โมดูล / อัปเกรด | ต้นทุน (หักได้ทั้ง Bag + Ship Locker) | พฤติกรรม & เวลา |
| --- | --- | --- |
| **Field Storage** | `2 ore_cyan`, `1 ore_violet` | ความจุ 6 ช่อง, รองรับย้ายกองบางส่วน |
| **Power Unit** | `2 ore_cyan`, `1 battery` | รัศมีจ่ายไฟ `7.5 m`, 1 Cell = `+60s` (สูงสุด `180s`), 2 เครื่องแบ่งพลังงานแบบยุติธรรม (`2x` drain) |
| **Water Condenser** | `2 ore_cyan`, `2 ore_violet` | ผลิต `1` น้ำทุก `20s` (ถังสูงสุด `4`), หยุดเมื่อไฟหมดหรือถังเต็ม |
| **Grow Bed** | `1 ore_cyan`, `2 ore_violet` | ปลูก `1 wetland_pollen` + รดน้ำ → โตเต็มที่ `30s` เก็บ `2 fruit_forest` |
| **Ship Cargo Expansion** | `3 ore_cyan`, `2 ore_violet`, `1 battery` | อัปเกรดกระเป๋าผู้เล่นถาวร **3 → 5 ช่อง** |

- **กติกาเวลา**: ใช้จำนวนเต็มมิลลิวินาที (`int ms`) และเดินตามเวลาเล่นบน `forest_planet` แม้อยู่นอก chunk (อยู่หน้าเครื่อง 60s = ออกไปสำรวจ 60s), พักอัตโนมัติเมื่อปิดเกมหรือบินไป `spore_moon`

---

## 5. ไฟล์ใหม่และไฟล์ที่แก้ไขใน Phase 4H
- **ใหม่**: `data/definitions/outpost_4h.json`, `scripts/game/outpost_state.gd`, `scripts/world/outpost_controller.gd`, `tools/art/paint_phase4h_outpost.py`, `assets/sprites/outpost/*.png` (24 ไฟล์), `tests/qa/test_phase4h_qa.gd`, `tests/web/web_playthrough_4h.mjs`, `docs/TESTING-4H.md`, `docs/HANDOFF-4H.md`
- **แก้ไข**: `data/definitions/content_1b.json`, `scripts/core/input_setup.gd`, `scripts/game/game_state_1b.gd`, `scripts/game/save_service.gd`, `scripts/player/player_controller.gd`, `scripts/world/forest_landing.gd`, `scripts/ui/hud_1b.gd`

---

## 6. ข้อค้าง / หมายเหตุ QA
- ชุดทดสอบ Headless ผ่านครบ **100%** (1393/1393 + 9 QA suites รวม 4H **29/29**, 0 failed)
- Web QA Core + 4H + 2B ผ่านครบ **100%** (`boot` 4/4, `save` 4/4, `4e` 6/6, `4f` 6/6, `4g` 6/6, `4h` 7/7, `2b` 23/23 — 0 console errors)
- `web_playthrough_2c.mjs` ติด timeout ตอน boot ขณะรันขนานกับ browser อื่น (แนะนำรันเดี่ยวหากต้องการหลักฐาน Web 2C เพิ่มเติม; ฝั่ง Headless ผ่านครบแล้ว)
