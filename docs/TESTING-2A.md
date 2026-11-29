# การทดสอบ Phase 2A

รันจริงใน Claude Code cloud container (Linux x86_64) วันที่ 29 พ.ย. 2026 · Godot 4.7.2-stable official + export templates 4.7.2 · Chromium 158.0.8127.36 (Playwright, SwiftShader) · branch `claude/starlit-phase-2a` แตกจาก `claude/starlit-phase-1b` ที่ `cbeee63`

## SHA ที่ทดสอบ

| SHA | เนื้อหา | ทดสอบอะไร |
|---|---|---|
| `cbeee63` | ฐาน 1B (ก่อนแตะ 2A) | Headless 441/441 · Web Save QA 4/4 · Web playthrough 1B 31/31 |
| `aea2bcd` | โค้ด Phase 2A | (โค้ดเกมเหมือน `58f109f` ทุกไฟล์) |
| `58f109f` (`58f109fa1f9d2c2f789fa006a1d0ffce4a4d6a9f`) | `aea2bcd` + เช็กสถานีใน `tests/web/web_playthrough_2a.mjs` เท่านั้น | Headless 619/619 · Web Save QA 4/4 · Web playthrough 2A 22/22 |

Web build ของ 2A export จาก working tree ที่สะอาดตรง `58f109f` (`build/web2a_final/BUILD_SHA.txt` = SHA ข้างบน) ไม่ใช่ build ระหว่างพัฒนา

## 1. ฐาน 1B ก่อนเริ่ม 2A (`cbeee63`) ผ่านครบ ไม่พบบั๊ก

| ชุด | คำสั่ง | ผล |
|---|---|---|
| Headless | `godot --headless --path . --script res://tests/run_tests.gd` | **PASSED 441 FAILED 0**, exit 0, ~1 นาที 52 วินาที |
| Web Save QA | `node tests/web/save_qa_1b.mjs "http://localhost:8000/index.html?noenemy"` | **4/4 PASS** (2 นาที 35 วินาที) |
| Web playthrough | `node tests/web/web_playthrough_1b.mjs "http://localhost:8000/index.html?noenemy"` | **WEB 1B PASSED 31 FAILED 0**, ไม่มี console error, 2978 วินาที |

รายละเอียด playthrough 1B:
- เที่ยว A: Follow ผ่านทางลัด, 49317 ms
- รีโหลดหลังเซฟ A: กลับมาที่ (−0.31, 0.45, 15.43) พร้อมเที่ยว 1, คลังแร่ม่วง 1, Lumen following, หลังคาถูกต้อง
- เที่ยว B: Work ออกทางอ้อมแล้วกลับทางลัด, 73516 ms
- รีโหลดหลังเซฟ B: กลับมาพร้อมเที่ยว 2, แร่ม่วง 2, Lumen working; ตัวจับเวลาสถานีต่อจากเดิม 18000 → 18000 ไม่เริ่มใหม่
- ตาย → Clone Bay → เก็บของคืนจาก Beacon → เปิด Pod รับ Lumen คืน; กด E ซ้ำไม่ได้ของเพิ่ม

ไม่มีรอบที่หยุดกลางทาง จึงไม่ต้องมี commit แก้บั๊ก 1B แยก

## 2. Headless ที่ `58f109f` — ผ่าน 619/619

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd     # PASSED 619 FAILED 0, exit 0, ~2 นาที 15 วินาที
```

ไม่มี error, warning หรือ ObjectDB leak ตอนปิด

| Suite | ผ่าน | ครอบคลุม |
|---|---:|---|
| 1A: movement_math, dash_controller, sprite_manifest, visual_state, greybox_scene | 168 (15+15+33+5+100) | regression 1A เท่าเดิม |
| `test_1b_rules` | 82 | กฎ 1B เท่าเดิม |
| `test_save_v1` | 63 | SaveV1 ยังอ่านได้; รุ่นที่ใหม่กว่า `SAVE_VERSION` ถูกปฏิเสธ |
| `test_forest_landing` | 128 | ฉาก 1B หลังเพิ่มรัง ตู้ฟัก และแบ่งป่าฝั่งตะวันตก |
| `test_2a_rules` | 70 | บอส/ไข่ไม่ดรอปซ้ำ, pity และเศษไข่, คราฟต์ไข่, ตู้ฟัก + แบตเร่ง, ฟัก/รับครั้งเดียว, XP และเลเวลสกิล, Ember burn ระยะ/คูลดาวน์, Critical 25 วินาที, Standard กลับยาน, Hardcore ตายถาวร, Pod ของ Emberling |
| `test_save_v2` | 57 | round trip SaveV2, เปิด fixture SaveV1 จริงจาก 1B แล้วเขียนกลับเป็น v2, v1 ที่มีบล็อก `phase2a` → INVALID, v2 ที่ไม่มี `phase2a` → INVALID, เวลาฟัก/Critical ที่ tick เป็นเศษส่วนยังเซฟได้ (ปัดขึ้นเป็นมิลลิวินาทีเต็ม), สองตัวติดตามพร้อมกัน → INVALID |
| `test_phase2a_scene` | 51 | ฉากจริง: บอสที่รัง, ยิงจนตาย, ไข่บนพื้น, ตู้ฟัก, Emberling ติดตาม, X เผาหนาม, Critical/ชุบชีวิต, ตายพร้อม Emberling |

เทสต์ใช้ `user://test_saves/` เท่านั้น

## 3. Web Save QA บน build `58f109f` — 4/4

`node tests/web/save_qa_1b.mjs "http://localhost:8002/index.html?noenemy"` → 4/4 PASS ใน 4 นาที 37 วินาที (สคริปต์คาด `save_version` 2 แล้ว)

## 4. Web playthrough 2A บน build `58f109f` — ผ่าน 22/22

`node tests/web/web_playthrough_2a.mjs "http://localhost:8002/index.html?noenemy"` → **WEB 2A PASSED 22 FAILED 0**, ไม่มี console error, 1679 วินาที เดินด้วย WASD กด E/X/K และยิงด้วยเมาส์ เหมือนผู้เล่น

การยืนยันเซฟใช้วิธีเดียวกับ 1B: กด K รอข้อความ “Game saved” แล้วรีโหลดหน้าเดิมทันที

| เวลา | ขั้น | ผลจริง |
|---:|---|---|
| 17 s | เปิดเกม | Standard, รังมีบอส, ยังไม่มี Emberling |
| 393 s | Lumen Follow | แสงเปิดทางลัด |
| 563 s | ถึงรัง | Brood Mother 14 HP, state idle |
| 613 s | ยิงด้วยเมาส์ | บอสตาย ดรอปไข่ Ember (`clears 1`, `eggs_dropped 1`) |
| 666–675 s | E เก็บไข่ | ได้ 1 ฟอง; กด E ซ้ำไม่ได้เพิ่ม |
| 689 s | K + รีโหลดกลางสนาม | ไข่ 1 ฟองในกระเป๋า, บอสยังตาย |
| 984 s | Lumen เป็น Work | ปล่อยช่องสัตว์ติดตามให้ Emberling |
| 1006 s | E วางไข่ในตู้ฟัก | เริ่มฟัก 39500 ms |
| **1047 s** | **K + รีโหลดกลางการฟัก** | **ไข่ฟองเดิม เวลาที่เหลือไม่รีเซ็ต: 35383 → 34717 ms** |
| 1285 s | ฟักตามเวลาเกม | ไข่ฟัก |
| 1297–1309 s | E รับ / E อีกครั้ง | Emberling Lv1 บนยาน แล้วติดตาม; ไม่มีการรับซ้ำ |
| 1322 s | K + รีโหลด | Emberling 1 ตัว following HP 6, Lumen ยัง working |
| **1383 s** | **Lumen WORK + Emberling FOLLOW พร้อมกัน** | ก่อนออกจากยานเก็บเซลล์ในสถานีจนว่าง: running, stored 0, time_left 17333 ms |
| **1597 s** | **X: Ember burn** | **เผา ThornsSouth หายถาวร, +10 XP** |
| **1597 s** | **สถานียังผลิตระหว่างนั้น** | **ออกไป 29.0 s: stored 0 → 1, เซลล์ถัดไป 17333 → 6300 ms** |
| 1663 s | เดินผ่านจุดที่เผาโดยปิดไฟฉาย | ไม่โดนดาเมจ HP 5 → 5 |
| 1674 s | K + รีโหลด | `cleared_thorns ["ThornsSouth"]`, XP 10 คงอยู่ |
| 1679 s | จบ | no console errors |

ภาพจากรอบนี้ (แปลงเป็น JPG):

| ไฟล์ | ภาพ |
|---|---|
| `docs/screenshots/web2a_01_nest_boss.jpg` | Brood Mother ที่รัง |
| `docs/screenshots/web2a_02_boss_defeated_egg.jpg` | บอสตาย ไข่บนพื้น |
| `docs/screenshots/web2a_03_incubator_hatching.jpg` | ตู้ฟักกำลังฟัก |
| `docs/screenshots/web2a_04_emberling_hatched.jpg` | Emberling Lv1 ฟักแล้ว, Lumen WORK |
| `docs/screenshots/web2a_05_ember_burn.jpg` | Ember burn เผาหนาม, Emberling FOLLOWING + Lumen WORK, สถานี 1/3 |
| `docs/screenshots/web2a_06_after_reload_burned.jpg` | หลังรีโหลด หนามยังหาย |

### รอบที่หยุดก่อนจบ

- รอบ 2A แรกบน build ก่อน cleanup (port 8001) ผ่านทุกข้อจนถึง “reload while hatching 35300 → 34583” แล้วถูกหยุดเอง เพราะจะรันใหม่บน build ที่ตรง SHA สุดท้าย ไม่ใช่เพราะล้ม รอบที่ใช้เป็นผลคือรอบ `58f109f` ด้านบน
- บั๊กที่เจอระหว่างพัฒนาและแก้ก่อน `aea2bcd` (มีเทสต์กันไว้):
  - เวลาฟัก/Critical ที่เป็นเศษมิลลิวินาทีทำให้เซฟกลางการฟักถูกปฏิเสธ (“incubator invalid”) และล็อกเซฟ → แก้ด้วยปัดขึ้นเป็นจำนวนเต็ม, เพิ่มเคสใน `test_save_v2`
  - reference cycle ระหว่าง `GameState1B.p2` กับ `Phase2AState.host` ทำ ObjectDB รั่วตอนปิด → `host` เป็น WeakRef

## 5. ยังไม่ได้ทดสอบ

| กรณี | สถานะ |
|---|---|
| GitHub Pages | ยังไม่ทดสอบ (ทดสอบเฉพาะ export ที่เสิร์ฟจากเครื่อง); ยังไม่ deploy |
| Windows + GPU จริง | ยังไม่ได้เปิดเล่น (container ไม่มี Windows); Web ใช้ SwiftShader ~1 FPS จึงไม่ใช่ผลประสิทธิภาพ |
| Hardcore, Critical หมดเวลา, Pod ของ Emberling, pity/เศษไข่ บน Web | ครอบคลุมใน headless (`test_2a_rules`, `test_phase2a_scene`) แต่ไม่ได้อยู่ใน Web playthrough |
| เวลาเล่นกับผู้เล่นจริง | ยังไม่วัด |
| HUD หัวมุมซ้ายยังเขียน “STARLiT · Phase 1B” | เรื่องข้อความเท่านั้น ไม่ได้แก้ในรอบนี้ |
