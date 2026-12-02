# STARLiT — Phase 4E Handoff (`docs/HANDOFF-4E.md`)

## 1. สถานะ Repository และ Working Tree

> [!IMPORTANT]
> งาน Phase 4D และ Phase 4E ทั้งหมดอยู่บน **local working tree ในเครื่องนี้เท่านั้น** (`C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`) ยังไม่ได้ commit, push, merge หรือ deploy หากย้ายเครื่องหรือดึงจาก GitHub อย่างเดียวจะได้เฉพาะประวัติเดิมที่เคย push ไว้ถึง `4fd0784`

- **Branch**: `fix/starlit-night-rover-qa`
- **Base Commit SHA**: `4fd0784`
- **Build / Profile ที่แยกไว้นอก Git**: `build/` (มี `build/.gdignore`), `.godot/`, `.playtest-profile/`, เซฟทดสอบใช้ `user://test_saves/` เท่านั้น

### รายการไฟล์หลักของ Phase 4E (ต่อยอดจาก 4D)
- **Rules & SaveV3**:
  - `scripts/game/ecosystem_state.gd` (`EcosystemState` — สถานะฝัก 4 จุด, `pollinate()`, `harvest()`, `weather_ms`, SaveV3 `"ecosystem"`)
  - `scripts/game/game_state_1b.gd`, `scripts/game/save_service.gd`
  - `data/definitions/content_1b.json` (เพิ่มไอเท็ม `wetland_pollen`, สถานี `cargo_locker`, สูตร `craft_pollen_ration`)
  - `data/definitions/tuning_1b.json` (เพิ่มบล็อก `"ecosystem"`)
- **Scene & AI / Weather**:
  - `scripts/world/wetland_ecology.gd` (ผีเสื้อ 3 ตัว, ใบบัว 4 จุด, ฝักเกสรบนฝั่ง 4 จุด, อากาศ `calm`/`spore_breeze`, ป๊อปอัปแนะนำครั้งแรก)
  - `scripts/world/root_forest_wind.gd` (ลมและสปอร์นำสายตาใน `GiantRootForest`)
  - `scripts/world/crystal_guardian.gd` (สัตว์ป้องกันถิ่น `CrystalGuardian` ใน `CrystalHighlands`: `CALM → WARN → LUNGE → RETURN`)
  - `scripts/world/forest_landing.gd` (โต้ตอบ `wetland_pollen` ด้วย `[E]`, คราฟต์ `craft_pollen_ration` ที่ `CargoLocker` ด้วย `[C]`, ส่ง `eco` ใน `debug_state()`)
  - `scripts/ui/hud_1b.gd` (ไอคอน `icon_wetland_pollen.png` ใน Bag HUD)
  - `tools/build_forest_landing.gd` (ผูกสคริปต์ทั้ง 3 โซน + SafePoint ของ `CrystalHighlands` ที่ `(49.2, 0, -14.8)`)
- **HD-2D Sprites**:
  - `tools/art/paint_phase4e_assets.py` → `assets/sprites/starlit_night/{pollen_pod_closed,pollen_pod_open,pollen_pod_open_glow,wetland_moth,wetland_moth_glow,crystal_guardian_calm,crystal_guardian_calm_glow,crystal_guardian_warn,crystal_guardian_warn_glow,icon_wetland_pollen}.png`
- **QA & Docs**:
  - `tests/qa/test_phase4e_qa.gd` (35/35 PASS), `tests/web/web_playthrough_4e.mjs` (6/6 PASS), `docs/TESTING-4E.md`, `docs/HANDOFF-4E.md`

---

## 2. เส้นทางทดลองเล่น 5 นาทีสำหรับเจ้าของ (F5)

1. เปิดโปรเจกต์ `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest` ใน **Godot 4.7.2** แล้วกด **F5**
2. เดินออกจากยานไปทางตะวันออกผ่าน **Quarry Road → Cyan Quarry → Crescent Ridge → ช่องเหนือเข้า Giant Root Forest** (สังเกตยอดพืชและละอองสปอร์ที่พัดไปทางตะวันออก)
3. เดินเข้า **Bioluminescent Wetlands** ยืนบนฝั่งตะวันตกเฉียงเหนือ (ไม่ต้องว่ายน้ำ) รอ 2–4 วินาทีดูผีเสื้อแตะใบบัว → ฝักเกสรบนฝั่งจะสว่างและกางออกพร้อมแสงทอง-มินต์แม้ปิดไฟฉาย → เดินเข้าไปหันหน้าเข้าฝักแล้วกด **`E`** (`[E] Harvest wetland pollen`) ตรวจไอคอนเกสร `x1` ใน Bag มุมขวาบน และสังเกตสภาพอากาศที่สลับระหว่างช่วงสงบกับช่วงลมพัดสปอร์
4. เดินลงใต้ผ่านช่องเชื่อมเข้า **Crystal Highlands** จะเห็น **Crystal Guardian** ลาดตระเวนอยู่ด้านใน ลองขยับเข้าใกล้ดูมันชูหนามสีแดงและขึ้น `! TERRITORY` แล้วถอยออกเพื่อดูมันกลับเข้าเขตโดยไม่เสียเลือด
5. เดินกลับยานไปที่ **Cargo Locker** (ด้านขวาบนในยาน) จะขึ้น `[C] Craft ration (1 pollen)` → กด **`C`** คราฟต์เป็น `Trail ration` → กด **`R`** เพื่อกินและดูแถบ `Food` / `H2O` เพิ่มขึ้น → ลองกด **`K`** เซฟและ **`L`** โหลดเพื่อตรวจความต่อเนื่องครับ

---

## 3. ข้อความเริ่มเซสชันสำหรับ Claude Code

```text
รับช่วงงาน STARLiT ต่อจาก Phase 4E Living Ecosystem บนเครื่องนี้โดยตรง (อย่า clone จาก GitHub เพราะงาน Phase 4D และ 4E ทั้งหมดยังอยู่บน local working tree ที่ยังไม่ได้ commit/push):

1. เปิดโฟลเดอร์ทำงาน:
   C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest
   (Branch: fix/starlit-night-rover-qa, Base SHA: 4fd0784 + local 4D/4E changes)
2. อ่านไฟล์ต่อไปนี้ก่อนแก้โค้ด:
   - AGENTS.md
   - docs/HANDOFF-4E.md
   - docs/TESTING-4E.md
   - scripts/game/ecosystem_state.gd
   - scripts/world/wetland_ecology.gd
   - scripts/world/crystal_guardian.gd
3. ตรวจสถานะก่อนลงมือ:
   - git status --short (ห้าม commit build/, .godot/, .playtest-profile/)
   - รันชุดทดสอบยืนยันฐาน:
     godot --headless --path . -s res://tests/qa/test_phase4e_qa.gd
     godot --headless --path . -s res://tests/qa/test_wetland_ecology.gd
     godot --headless --path . -s res://tests/run_tests.gd
4. รอคำสั่งเจ้าของก่อน commit, push, merge หรือ deploy ทุกครั้ง
```
