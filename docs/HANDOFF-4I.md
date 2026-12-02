# STARLiT — Phase 4I Handoff (Seeded Frontier บนดาวดวงแรก)

## 1. สถานะการทำงานและขอบเขต Git
- **Working Directory**: `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`
- **Branch / Base**: `fix/starlit-night-rover-qa` (base `4fd0784`)
- **Final Web Build Hash**: `index.pck = E30DB3D2B64E22D9`, `index.html = FA20F077E3D9EDF2`
- **สถานะ Git**: **ยังไม่ได้ commit, push, merge หรือ deploy** (เก็บงาน Phase 4D–4I ครบถ้วนใน local working tree; คง `build/`, `.godot/`, `.playtest-profile/` ไว้นอก Git)

---

## 2. พิกัดและ Seed อ้างอิง (พิมพ์ตามแล้วพบจุดเดียวกันได้ทุกครั้ง)
- **Default World Seed**: `40291` (`generator_version = 1`) — กำหนดอัตโนมัติครั้งแรกเมื่อข้าม Frontier Gate และบันทึกใน SaveV3 `"frontier"`
- **Frontier Gate (ปากทางเข้า)**: `(36.0, 0.0, 5.0)` — อยู่ด้านตะวันออกของ `QuarryPit` (เปิดช่องกว้าง `4.8 m`, `z = 2.6..7.4` พร้อมเสาไฟอำพันคู่และป้ายสะท้อนแสงตอนกลางคืน + จุดสีอำพันบน Tactical Minimap)
- **พิกัด 3 ไบโอมบน Seed `40291`**:
  - **Chunk `(0, 0)` — Giant Root Forest** (`x = 36..52, z = -3..13`): ลานป่ารากยักษ์ + ผลไม้ป่า + แร่ไซอัน
  - **Seam `x = 52.0, z = 5.0`**: จุดทดสอบวางฐานข้ามรอยต่อ (`Field Storage` วางบนเส้นรอยต่อ, `Power Unit` ฝั่ง `(0,0)` จ่ายไฟให้ `Water Condenser` ฝั่ง `(1,0)`)
  - **Chunk `(1, 0)` — Bioluminescent Wetlands** (`x = 52..68, z = -3..13`): แอ่งน้ำเรืองแสงพร้อมสถานะ `SWIM` ตรงขอบน้ำจริง + ละอองเรณูริมตลิ่ง
  - **Chunk `(2, 0)` — Crystal Highlands** (`x = 68..84, z = -3..13`): เสาผลึกม่วงแดง + แร่ไวโอเล็ต/ไซอันเกาะแนวหิน
  - **4-Chunk Corner**: `(52.0, 0.0, 13.0)` (จุดตัดสี่ chunk `(0,0)/(1,0)/(0,1)/(1,1)`)
- **ระยะพิกัดที่วัดและยืนยันเสถียร**: `cx, cz ∈ [-64, +64]` (`2,048 m × 2,048 m`, chunk ขนาด `16 m × 16 m`, สตรีมแบบ sliding window `3×3` จำกัดไม่เกิน **9 chunks** พร้อมกัน)

---

## 3. เส้นทางทดลองเล่นใน F5 (`scenes/world/forest_landing.tscn`)
1. ออกจากยาน (หรือขับ **Rover**) ไปทางตะวันออกผ่าน **Quarry Road → Cyan Quarry** จะเห็นเสาไฟสีอำพันคู่และป้าย **FRONTIER GATE → SEEDED EXPANSE** ที่ `(36, 0, 5)`
2. ข้ามผ่านปากทางเข้าสู่ **Seeded Frontier** (เกมจะกำหนด `Seed #40291` และขึ้น Minimap `Frontier (0,0) ←Home` พร้อมลูกศรสีอำพันชี้กลับบ้าน)
3. ข้าม 3 รอยต่อ (`x = 52`, `68`, `84`) ผ่านทั้ง **Giant Root Forest → Bioluminescent Wetlands (ลงว่ายน้ำได้) → Crystal Highlands**
4. เก็บทรัพยากร (`[E]`), กด `[B]` วาง **Field Storage / Power Unit / Water Condenser** ริมรอยต่อ `x = 52.0`, ฝากของ, กด `[K]` เซฟ, ปิดเกมแล้วเปิดใหม่ → พื้นถูกเตรียมก่อนวางตัวละครและ Rover กลับมาจุดเดิมพร้อมฐานและของครบถ้วน

---

## 4. ไฟล์ใหม่และไฟล์ที่แก้ไขใน Phase 4I
- **ใหม่**: `scripts/game/frontier_state.gd`, `scripts/world/frontier_controller.gd`, `tests/qa/test_phase4i_qa.gd`, `tests/web/web_playthrough_4i.mjs`, `docs/TESTING-4I.md`, `docs/HANDOFF-4I.md`
- **แก้ไข**: `scenes/world/quarry_pit.tscn` (เปิดช่อง `WallEastNorth`/`WallEastSouth` กว้าง `4.8m` ที่ `z=2.6..7.4`), `data/definitions/content_1b.json` (ปรับชื่อ `Explorer Bag Expansion`), `scripts/game/game_state_1b.gd`, `scripts/game/save_service.gd`, `scripts/game/outpost_state.gd`, `scripts/player/player_controller.gd`, `scripts/world/forest_landing.gd`, `scripts/world/rover_controller.gd`, `scripts/world/outpost_controller.gd`, `scripts/ui/minimap_widget.gd`

---

## 5. ข้อจำกัดที่บันทึกตามจริง
- ระยะพิกัดถูกจำกัดอย่างปลอดภัยที่ `[-64, +64]` (`2,048 m × 2,048 m`) เพื่อป้องกัน floating-point jitter และรักษาพื้นที่สงวนของโลกหลัก ไม่เรียกเป็นโลกไร้ขอบ
- การลงดำน้ำ (`[V]`) ยังสงวนเฉพาะทางเข้าที่มีปลายทางใต้น้ำรองรับใน Bioluminescent Wetlands หลักตามกติกา
- ชุด Web QA เดิม (`boot`, `save`, `4e`–`4h`) รันผ่านครบก่อนแก้เปิดช่อง `quarry_pit.tscn` 1 ไฟล์ ส่วน `web_playthrough_4i.mjs` รันผ่าน **6/6** บน final build `E30DB3D2B64E22D9` แล้ว
