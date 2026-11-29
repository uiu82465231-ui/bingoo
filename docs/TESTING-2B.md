# การทดสอบ Phase 2B

รันจริงใน Claude Code cloud container (Linux x86_64) วันที่ 29 พ.ย. 2026 · Godot 4.7.2-stable official + export templates 4.7.2 · Chromium 158.0.8127.36 (Playwright, SwiftShader) · branch `claude/starlit-phase-2b` แตกจาก `929b454` (ท้าย 2A)

## SHA ที่ทดสอบ

| SHA | เนื้อหา | ทดสอบอะไร |
|---|---|---|
| `929b454` | ฐาน 2A (docs ผลทดสอบ 2A) | ใช้สร้าง fixture SaveV2 (`tests/fixtures/saves/save_v2_from_2a.json`) ด้วยกติกาและ SaveService ของ build 2A เอง |
| `f231966` | โค้ด Phase 2B | Headless 766/766 · Web Save QA 4/4 · Web playthrough 2B 23/23 (รอบแรก) |
| **`090604e`** (`090604eb73287c4daab869861302fd5944e3ead8`) | `f231966` + แก้ภาพ: ลูกศรเลือกดาวใน Star Map เป็นกล่องเพราะฟอนต์ไม่มีตัว ▶ → ใช้ `>` และลดแสง/สีพื้น Spore moon ที่จ้าเกิน | **Headless 766/766 · Web Save QA 4/4 · Web playthrough 2B 23/23** (ผลหลักของเอกสารนี้) |

Web build ของแต่ละรอบ export จาก working tree ที่สะอาดตรง SHA นั้น (`build/web2b/BUILD_SHA.txt`) รอบ `f231966` ผ่านครบแต่ภาพหน้าจอเห็นสองปัญหาข้างบน จึงแก้แล้วรันใหม่ทั้งหมดที่ `090604e`

## 1. Headless ที่ `090604e` — ผ่าน 766/766

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd     # PASSED 766 FAILED 0, exit 0, 2 นาที 34 วินาที
```

ไม่มี error, warning หรือ ObjectDB leak

| Suite | ผ่าน | ครอบคลุม |
|---|---:|---|
| 1A (5 suites) | 168 | เท่าเดิม |
| `test_1b_rules` · `test_save_v1` · `test_forest_landing` | 82 · 63 · 128 | เท่าเดิม (ฉาก 1B มีคอนโซล Star Map เพิ่ม แต่เส้นทาง/จุดโต้ตอบเดิมไม่เปลี่ยน) |
| `test_2a_rules` · `test_phase2a_scene` | 70 · 51 | เท่าเดิม |
| `test_save_v2` | 58 (เดิม 57) | V1 → เขียนกลับเป็น V3 แล้ว; แร่ของ V1 คงเดิม และโหนด Spore crystal ใหม่เริ่มเต็ม (แยกเป็นเช็กใหม่ 1 ข้อ) |
| `test_2b_rules` (ใหม่) | 58 | content + Kit PetGear, `can_breathe` (Emberling/Lumen × ป่า/สปอร์ × มี/ไม่มีอุปกรณ์), `travel_check` ทุก blocker (ไม่อยู่บนยาน, Beacon, Pod ของ Lumen, ดาวเดิม, ดาวไม่รู้จัก), ข้อความ Star Map, บินไปคนเดียว (Emberling พักบนยาน, Lumen Work ผลิตต่อ, ไม่เริ่มเที่ยวป่า), สั่ง Follow บนดาวที่หายใจไม่ได้ถูกปฏิเสธ, ขุด Spore crystal, คราฟต์ rebreather atomic (ขาดของไม่หักอะไร, ใช้แบตจาก locker ได้, คราฟต์ซ้ำไม่ได้), ใส่ได้เฉพาะบนยาน, ไปกลับ 2 รอบไม่สูญอะไร, ตายบนดวงจันทร์ → Beacon/Pod อยู่บนดวงจันทร์ และบล็อกการบินจนกู้คืน, load_dict ปฏิเสธ 10 แบบโดย state ไม่เปลี่ยน |
| `test_save_v3` (ใหม่) | 34 | เปิด SaveV2 จริงจาก build 2A (Emberling, หนามที่เผา, รัง, เที่ยว, คลังคงอยู่; ทุกฟิลด์ V2 + บล็อก phase2a กลับมาเหมือนเดิม) → เขียนเป็น V3 พร้อม `.bak` ของ V2; SaveV1 ก็ยังเปิดได้; เซฟ/โหลดบนดวงจันทร์ (ดาว, ตำแหน่ง, กระเป๋า, โหนดที่ขุดแล้ว, อุปกรณ์, ความคืบหน้าบนดาวป่า) แบบไม่สูญ; ปฏิเสธ V2 ที่อ้างดาวที่สองหรือมี phase2b, V3 ไม่มี phase2b, version 4, Emberling Follow บนดวงจันทร์โดยไม่มีอุปกรณ์ (ไฟล์และ state ไม่ถูกแก้) |
| `test_phase2b_scene` (ใหม่) | 54 | ฉากจริง + Jolt: คอนโซลเป็นเป้า E และไม่แย่งเป้าสถานีแบต, เปิดเซฟ 2A ในฉาก, Star Map (เปิด/Esc/เลือก A-D/บินไปดาวเดิมไม่ได้), บิน → โหนดป่าซ่อน+ปิด collider, ดวงจันทร์แสดง, แมลงป่าหาย, เดินผ่านจุดที่เป็นสันหินบนดาวป่าได้, navmesh คลิกขวาของดวงจันทร์ครอบพื้นจริง, ขุด 2 ครั้ง = 2 ชิ้น, **เซฟ/โหลดกลางสนามบนดวงจันทร์ ในจุดที่ทับสันหินของป่า** (ตำแหน่งคงเดิม), คราฟต์ + ใส่ที่ Pet pad, Emberling ออกเดินบนดวงจันทร์, เซฟ/โหลดอีกครั้ง, บินกลับ (หนามที่เผายังหาย, แร่/เที่ยวเหมือนเดิม), เดินออกบนดาวป่าแล้วเริ่มเที่ยวใหม่ |

## 2. Web Save QA บน build `090604e` — 4/4

`node tests/web/save_qa_1b.mjs "http://localhost:8004/index.html?noenemy"` → 4/4 PASS ใน 5 นาที 24 วินาที (สคริปต์คาด `save_version` 3 แล้ว) · รอบ `f231966` ก็ผ่าน 4/4 (3 นาที 45 วินาที)

## 3. Web playthrough 2B บน build `090604e` — ผ่าน 23/23

`node tests/web/web_playthrough_2b.mjs "http://localhost:8003/index.html?noenemy"` → **WEB 2B PASSED 23 FAILED 0**, ไม่มี console error, 1013 วินาที (รอบ `f231966`: 23/23, 589 วินาที)

เริ่มจากเปิดเกมครั้งแรกด้วยโปรไฟล์ใหม่ ใส่ SaveV2 ที่ build 2A เขียนไว้ลงช่องเซฟของเบราว์เซอร์ (`localStorage`) แล้วรีโหลด จากนั้นเล่นด้วย WASD, เมาส์, E/C/K เหมือนผู้เล่น การยืนยันเซฟใช้วิธีเดิม: กด K รอข้อความ “Game saved” แล้วรีโหลดหน้าทันที

| เวลา | ขั้น | ผลจริง |
|---:|---|---|
| 38 s | เปิดเซฟ 2A | ดาวป่า, Emberling following, Lumen working |
| 148 s | E ที่คอนโซล | Star Map เปิด เลือก Spore moon ไว้ |
| 148 s | **ก่อนบิน** | แผนที่แสดง “Lumen (WORK) stays on the ship and keeps making battery cells” และ “Emberling cannot breathe spore haze without a Spore rebreather: it waits aboard. You can still land and explore alone” |
| 178 s | E บิน | ถึง Spore moon · Emberling `ship` (รอบนยาน) · Lumen `working` |
| 363 s | ลงคนเดียว | ยืนบนพื้น (y 0) ตรงที่บนดาวป่าเป็นสันหิน, ไม่มีเที่ยวป่าเริ่ม, Emberling ยังอยู่บนยาน |
| 478 s | E ขุด 2 ครั้ง | ได้ Spore crystal 2 ชิ้น |
| **492 s** | **K + รีโหลดกลางสนามบนดวงจันทร์** | ดาวเดิม ตำแหน่งเดิม (−7.55, 0, −0.73) กระเป๋าเดิม Emberling ยังรอบนยาน; หนามที่เผา/เที่ยว/คลังของดาวป่าอยู่ครบในเซฟ |
| **652 s** | **กลับยาน: Lumen Work ระหว่างสำรวจ** | 58.8 s ที่อยู่ข้างนอก: เซลล์ในสถานี 1 → 3 (เต็ม) |
| 680–687 s | C / C ที่ Pet pad | คราฟต์ Spore rebreather (spore 2 + cell 1) แล้วใส่ให้ Emberling |
| 715 s | E ที่ตู้ฟัก | Emberling Follow บน Spore moon ได้ |
| 820 s | เดินออก | Emberling เดินตามบนดวงจันทร์ ห่าง 1.53 m |
| **842 s** | **K + รีโหลด** | Emberling following + rebreather, ไม่มีอุปกรณ์สำรองงอกขึ้นมา |
| 963–974 s | Star Map → Verdant moon | บินกลับ: ป่ากลับมา Emberling ยังตาม Lumen ยัง Work; หนามที่เผา เที่ยว รัง เหมือนตอนออก |
| **1013 s** | **K + รีโหลดที่บ้าน** | ดาวป่า, `travels 2`, `visited [forest_planet, spore_moon]`, อุปกรณ์ยังติดตัว Emberling |
| 1013 s | จบ | no console errors |

ภาพจากรอบ `090604e` (JPG):

| ไฟล์ | ภาพ |
|---|---|
| `docs/screenshots/web2b_01_star_map.jpg` | Star Map พร้อมกฎบรรยากาศก่อนบิน |
| `docs/screenshots/web2b_02_landed_moon.jpg` | ลง Spore moon แล้ว (Emberling รอบนยาน) |
| `docs/screenshots/web2b_03_mining_spores.jpg` | ขุด Spore crystal |
| `docs/screenshots/web2b_04_rebreather_fitted.jpg` | ใส่ rebreather แล้ว Emberling Follow |
| `docs/screenshots/web2b_05_emberling_on_moon.jpg` | Emberling เดินตามบน Spore moon |
| `docs/screenshots/web2b_06_home_again.jpg` | กลับดาวป่า |

### รอบที่หยุดหรือไม่มีผลสรุป

- หลังแก้ภาพ (`090604e`) รอบแรกของ Web playthrough และ Save QA จบทันทีโดยไม่มีผลสรุป log แสดงว่าเซิร์ฟเวอร์ทดสอบหายไปหลัง worker ของเซสชันรีสตาร์ต (curl ไปที่พอร์ตไม่ได้ สคริปต์จึงไม่เริ่ม) เปิดเซิร์ฟเวอร์ใหม่ ตรวจว่าเสิร์ฟ `BUILD_SHA.txt` = `090604e` แล้วรันทั้งสองรอบใหม่ → ผลด้านบน
- ไม่พบบั๊กเชิงกติกาในรอบ Web; สิ่งที่แก้ระหว่างพัฒนา (มีเทสต์กันไว้): objective ที่บ้านยังไม่ชี้ไป Star Map ขณะข้อความ Ember burn ยังค้าง, และลูกศรเลือก/ความสว่างบนดวงจันทร์ตามที่บอกข้างบน

## 4. ยังไม่ได้ทดสอบ / ข้อจำกัด

| กรณี | สถานะ |
|---|---|
| ฉากแยกของดาวที่สอง | ยังเป็นโซนชั่วคราวในฉากเดียวกัน (`SporeMoon`) ตามที่สั่ง; การแยก `ship_builder` / `planet_landing.gd` ยังอยู่ในแผน |
| GitHub Pages | ยังไม่ทดสอบ ยังไม่ deploy (ทดสอบเฉพาะ export ที่เสิร์ฟในเครื่อง) |
| Windows + GPU จริง | ยังไม่ได้เปิดเล่น; Web ใช้ SwiftShader จึงไม่ใช่ผลประสิทธิภาพ |
| ตาย/Beacon/Pod บนดวงจันทร์ใน Web | ครอบคลุมใน headless (`test_2b_rules`) เท่านั้น — ดวงจันทร์ยังไม่มีศัตรูหรืออันตราย |
| ภาพ | placeholder: Spore crystal ใช้สไปรต์แร่ cyan ย้อมสี, เห็ด/หินเป็น primitive; บนพื้นสีเหลืองผู้เล่นและ Emberling ยังดูกลมกลืนกับพื้น ควรปรับเมื่อทำภาพจริง |
| Lumen ใส่อุปกรณ์ | ยังไม่มี (Lumen ไม่มีช่อง gear ใน 2B: Work ได้ทุกดาว, Follow ได้เฉพาะดาวป่า) |
| เวลาเล่นกับผู้เล่นจริง | ยังไม่วัด |
