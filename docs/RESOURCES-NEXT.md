# STARLiT — แนวทางและโครงสร้างเตรียมเพิ่มทรัพยากรสำหรับเฟสถัดไป (Next-Phase Resource Blueprint)

เอกสารนี้สรุปโครงสร้างพื้นฐานที่เตรียมไว้แล้วในโค้ดปัจจุบัน เพื่อให้การเพิ่มแร่ พืช และดรอปจากสิ่งมีชีวิตในเฟสถัดไปทำได้แบบ Data-Driven โดยไม่กระทบเซฟ SaveV3 และไม่เกิดบั๊คย้อนกลับ

---

## 1. ตารางทรัพยากรตั้งต้นที่ลงทะเบียนไว้ใน `data/definitions/tuning_1b.json`

เรียกใช้งานผ่าน `ContentDB`:
- `db.next_phase_resources()` — คืน `Dictionary` ของรายการทรัพยากรทั้งหมดใน `tuning_1b.json -> next_phase_resources.catalog`
- `db.next_phase_resource(id)` — คืนรายละเอียดรายทรัพยากร
- `db.creature_drop_rule(species_id)` — คืนกติกาการดรอปของสิ่งมีชีวิตแต่ละชนิดใน `next_phase_resources.creature_drops`

| Candidate Item ID | Biome / แหล่งเกิด | Interactable `kind` | การล็อกเป้า/เก็บ | การใช้งานที่วางแผนไว้ |
|---|---|---|---|---|
| `cavern_prism` | Luminous Cavern (`CaveController`) | `cave_vein` | RMB ล็อก `[ MINE ]` → `E` หรือ `LMB` ขุด | อัปเกรดไฟฉายหัวและเสาไฟในถ้ำ |
| `shed_shell` | Biolum Wetlands / Shellback Habitat | `frontier_gather` | RMB ล็อก `[ HARVEST ]` → `E` หรือ `LMB` เก็บ | ชุดเกราะสัตว์เลี้ยง / แผ่นเกราะเปลือกแข็ง |
| `lumina_sap` | Giant Root Forest | `frontier_gather` | RMB ล็อก `[ HARVEST ]` → `E` หรือ `LMB` เก็บ | เชื้อเพลิงตะเกียงและเสบียงระยะไกล |
| `basalt_core` | Crystal Highlands | `frontier_ore` | RMB ล็อก `[ MINE ]` → `E` หรือ `LMB` ขุด | เสริมฐาน Outpost และแท่นป้องกัน |
| `bio_filament` | Shallow Glow Reef (Underwater) | `uw_resource` | RMB ล็อก `[ HARVEST ]` → `E` หรือ `LMB` เก็บ | สายดำน้ำลึกและอุปกรณ์เก็บเกี่ยวใต้น้ำ |

---

## 2. จุดเชื่อมต่อในโค้ดที่พร้อมรองรับทันที

1. **ระบบล็อกเป้าด้วยคลิกขวา (`RMB`) และขุด/เก็บด้วย `E` หรือ `LMB`:**
   - `PlayerController.LOCKABLE_RESOURCE_KINDS` รองรับทุกชนิดแล้ว:
     `["ore", "frontier_ore", "cave_vein", "uw_resource", "frontier_gather", "wetland_pollen", "route_fruit"]`
   - `ClickOrders` แยกสีและป้ายอัตโนมัติ: ศัตรู/สัตว์ = สีแดง `[ LOCKED ]`, แร่/ทรัพยากร = สีฟ้าไซแอน `[ MINE ]` / `[ HARVEST ]`
   - เมื่อกด `LMB` ขณะล็อกทรัพยากร ระบบจะส่งสัญญาณ `player.mine_requested(ore)` ไปยัง `ForestLanding._on_mine_requested()` เพื่อเริ่มขุด/เก็บทันทีเมื่ออยู่ในระยะ (หรือแจ้งระยะที่ต้องเดินเข้าใกล้)
2. **ระบบดรอปจากสิ่งมีชีวิต (`WildlifeBody`):**
   - `scripts/world/wildlife_body.gd` รองรับ `drop_item_id` และ `drop_count` พร้อมเช็ก `bag.space_for()` ก่อนใส่ของทุกครั้ง (ไม่ทำของหายเมื่อกระเป๋าเต็ม)
   - ค่าใน `next_phase_resources.creature_drops` ถูกตั้ง `"enabled": false` ไว้ก่อนเพื่อไม่ให้รบกวนยอดไอเทมของชุดทดสอบปัจจุบัน สามารถเปิดใช้รายสายพันธุ์ได้ทันทีเมื่อโปรโมตไอเทมเข้า `content_1b.json`

---

## 3. ขั้นตอนเช็กลิสต์เมื่อโปรโมตทรัพยากรใหม่เข้าเกมจริง

ใช้สายงาน `cave_vein_alloy_a -> ancient_alloy` เป็นต้นแบบ:
1. เพิ่มนิยามไอเทมใน `data/definitions/content_1b.json` (`id`, `name`, `kind: "resource"`, `max_stack`) และรัน `test_content_db` เพื่อยืนยัน schema
2. เพิ่มไอคอนกระเป๋าใน `assets/sprites/starlit_night/icon_<id>.png` และลงทะเบียนใน `Hud1B._ready()`
3. กำหนด `node_id` แบบคงที่ (deterministic) ใน `FrontierState` / `CaveState` / `UnderwaterState` / `tuning_1b.json`
4. รักษาจำนวน charge เดิมเสมอหาก `bag.add()` ไม่สำเร็จ (กระเป๋าเต็ม)
5. ทดสอบให้ครบ: `RMB` ล็อกเป้า, `E`/`LMB` ขุดเก็บ, ซ้อน stack, กระเป๋าเต็ม, Unload/Reload chunk, และบันทึก/โหลด `SaveV3`
