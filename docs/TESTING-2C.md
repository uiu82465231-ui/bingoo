# ค่ายเอเลี่ยนบนดาวป่า

เปิดเกมหลักด้วย F5 แล้วเดินจากยานไปทางตะวันออกเฉียงใต้ของลานลงจอด ค่ายอยู่ที่ (14, 0, 9) ใช้ของในกระเป๋าผู้เล่น การเดินอ้อมค่ายหรือผ่านประตูที่เปิดแล้วไม่เปลี่ยนความสัมพันธ์

| จุด | ปุ่ม | ผลเมื่อสำเร็จ |
|---|---|---|
| Generator | E | ใช้ ore_cyan 2 ชิ้นเพื่อเปิดทางลัดและเปลี่ยนค่ายเป็น FRIENDLY |
| Trader | E | รับ battery 2 เซลล์เป็นรางวัลซ่อมครั้งเดียว |
| Trader | C | แลก ore_cyan 1 ชิ้นเป็น battery 1 เซลล์ต่อครั้ง |
| Cache | E | รับ battery 3 เซลล์ครั้งเดียวและเปลี่ยนเป็น HOSTILE |

ค่ายเริ่มเป็น NEUTRAL การค้าขายและรับรางวัลต้องอยู่ในสถานะ FRIENDLY หลังปล้นค่ายจะหยุดค้าขายและให้รางวัล ประตูที่ซ่อมแล้วเปิดค้าง หากกระเป๋าไม่มีที่พอ การแลกเปลี่ยนหรือรับของจะเก็บทั้งวัตถุดิบและสิทธิ์เดิมไว้

SaveV3 เก็บ powered, claimed และ looted ใน forest_camp พร้อมกับกระเป๋า การกระทำที่สำเร็จเรียก autosave ของเกมหลัก เมื่ออ่านเซฟรุ่นก่อนที่ไม่มีบล็อกนี้ ค่ายจะเริ่มเป็น NEUTRAL

## การทดสอบ

- Godot 4.7.2 Headless ผ่าน 810/810 ข้อด้วย `godot --headless --fixed-fps 60 --script res://tests/run_tests.gd` รวมการจ่ายแร่ เปิดทางลัด รับรางวัล แลกของ ปล้น กดซ้ำ กระเป๋าเต็ม บินไปกลับ โหลดขณะอยู่บนดวงจันทร์ และเปิดฉากใหม่จากไฟล์หลังปล้น
- Traverse Lab ผ่าน 21/21 ข้อด้วย `godot --headless --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd`
- Chromium 156 / SwiftShader บน local Web release ผ่าน Web Save QA 4/4 ด้วย `tests/web/save_qa_1b.mjs` และ Web playthrough 2B 23/23 ด้วย `tests/web/web_playthrough_2b.mjs` บน origin เดียวกันในแต่ละชุด ใช้ `?noenemy` สำหรับเส้นทางที่ทำซ้ำได้ ผลรวมถึงการบินไปกลับ ขุดแร่บน Spore moon คราฟต์และใส่เครื่องช่วยหายใจ กด K แล้ว reload ทั้งที่ดวงจันทร์และดาวป่า และไม่มี console error ในรอบเล่นผ่าน

## Web QA ของค่าย (branch `claude/starlit-2c-web-qa`)

รันจริงใน Claude Code cloud container วันที่ 29 พ.ย. 2026 · Godot 4.7.2-stable + export templates 4.7.2 · Chromium 158.0.8127.36 (Playwright, SwiftShader) · Web release export จาก working tree ที่สะอาดตรง SHA (ไฟล์ `BUILD_SHA.txt` ใน build) เสิร์ฟด้วย `python3 -m http.server` แต่ละรอบใช้ origin (พอร์ต) และโปรไฟล์เบราว์เซอร์ใหม่ จึงมี localStorage แยกกัน

### SHA

| SHA | เนื้อหา |
|---|---|
| `633935d` | ฐานที่รับช่วง (`integration/phase-2c`) ไม่มี commit ใหม่กว่า |
| `0450b70` | เครื่องมือ QA: บล็อก `camp` ใน `window.__starlit`, fixture SaveV3 จริงจาก build 2B (`tests/fixtures/saves/save_v3_from_2b.json`, ไม่มี `forest_camp`), สคริปต์ `tests/web/web_playthrough_2c.mjs` |
| `641cbf0` | แก้บั๊ก 1 (ข้อความค่ายที่เป็นศัตรู) + ปรับ waypoint ของสคริปต์ |
| `fa68513` | สคริปต์เก็บ toast ทุกอันระหว่างกดปุ่ม (เทสต์เท่านั้น) |
| **`571c16c`** (`571c16c1817628cccda8646d46c60ad83d9792f9`) | แก้บั๊ก 2–3 (prompt ของค่ายตามสถานะ, ต้นไม้บังลานค่าย) — **ผลหลักทั้งหมดด้านล่างรันบน build นี้** |

### คำสั่งและผล

| ชุด | คำสั่ง | ฐาน `633935d` | **`571c16c`** |
|---|---|---|---|
| Headless | `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | 810/810 | **813/813**, exit 0, ~10 วินาที, ไม่มี error/warning (+3 ข้อใหม่ใน `test_forest_camp`) |
| Traverse Lab | `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd` | 21/21 | **21/21** |
| Web Save QA | `node tests/web/save_qa_1b.mjs "http://localhost:8011/index.html?noenemy"` | – | **4/4** (6 นาที 48 วินาที) |
| Web playthrough 2B | `node tests/web/web_playthrough_2b.mjs "http://localhost:8012/index.html?noenemy" out` | – | **23/23**, no console errors (Star Map, rebreather, บินไปกลับ, K+reload บนทั้งสองดาว) |
| Web ค่าย เส้นทาง A | `node tests/web/web_playthrough_2c.mjs A "http://localhost:8009/index.html?noenemy" out` | – | **18/18**, no console errors, 2590 วินาที |
| Web ค่าย เส้นทาง B | `node tests/web/web_playthrough_2c.mjs B "http://localhost:8010/index.html?noenemy" out` | – | **13/13**, no console errors, 1242 วินาที |

หมายเหตุ: headless หนึ่งรอบระหว่างที่เบราว์เซอร์ทดสอบ 3 ตัวรันพร้อมกันพิมพ์ `WARNING: Jolt Physics job system exceeded the maximum number of jobs` (ผ่าน 813/813) รันซ้ำตอนเครื่องว่างไม่มี warning

### เส้นทาง A — ซ่อม ค้าขาย บินไปกลับ (เกมใหม่ เล่นด้วยคีย์บอร์ด/เมาส์)

| ขั้น | ผลจริงบน `571c16c` |
|---|---|
| เริ่ม | ค่าย NEUTRAL ประตูปิด |
| ขุดแร่ไซแอน 3 ชิ้น (cyan_landing_a 1, cyan_landing_b 2) | กระเป๋า ore_cyan 3 |
| E ที่ Generator | ใช้ 2 ชิ้น (3 → 1) ค่าย FRIENDLY ทางลัดเปิด · prompt เป็น "FRIENDLY camp · Generator running" |
| E ซ้ำ | "Generator already running." ไซแอนยัง 1 |
| เดินผ่านทางลัด | ไปถึง z 5.77 (เหนือแนวประตู z 7) |
| E ที่ Trader | เซลล์ 0 → 2 · E ซ้ำ "Repair reward unavailable." ยัง 2 |
| C ที่ Trader | ไซแอน 1 → 0, เซลล์ 2 → 3 · C ซ้ำ "Trade requires 1 cyan ore." ไม่เปลี่ยน |
| Star Map → Spore moon → กลับดาวป่า | ทางลัดยังเปิด ค่าย FRIENDLY `claimed` ยังจริง · E ที่ Trader อีกครั้ง เซลล์ 3 → 3 |
| K รอ "Game saved" แล้วรีโหลดทันที | FRIENDLY, ทางลัดเปิด, claimed, เซลล์ 3, ไซแอน 0 · เดินผ่านทางลัดได้หลังรีโหลด |

### เส้นทาง B — ปล้นและรีโหลด (อีกโปรไฟล์ เริ่มจาก SaveV3 ของ 2B)

ใส่ SaveV3 ที่ build 2B (`2be6015`) เขียนไว้ลงช่องเซฟของเบราว์เซอร์แล้วรีโหลด (ข้อ 3 ของคำสั่งทดสอบก่อน เพราะใช้เซฟเดียวกันต่อ)

| ขั้น | ผลจริงบน `571c16c` |
|---|---|
| เปิด SaveV3 ที่ไม่มีบล็อก `forest_camp` | ค่าย NEUTRAL (powered/claimed/looted = false) · Emberling following + Spore rebreather, Lumen working, travels 2, หนามที่เผายังหาย, กระเป๋า battery 2 + ore_cyan 3 |
| E ที่ Generator (ซ่อมก่อน) | ไซแอน 3 → 1 ทางลัดเปิด |
| E ที่ Cache | เซลล์ 2 → 5 ค่าย HOSTILE · ทางลัด**ยังเปิด**ตามกติกาปัจจุบัน (ซ่อมแล้ว) · prompt "HOSTILE camp · Cache empty" |
| E ซ้ำที่ Cache | "Cache empty. The camp is hostile." เซลล์ยัง 5 |
| K รอ "Game saved" แล้วรีโหลดทันที | HOSTILE, looted, ทางลัดเปิด, เซลล์ 5, ไซแอน 1 |
| หลังรีโหลด: Cache E / Trader E / Trader C | ไม่ได้อะไร · Trader ตอบ "The camp is hostile: no repairs, rewards or trade." ไซแอนยัง 1 |

ภาพ: `docs/screenshots/web2c_A1_generator_friendly.jpg`, `web2c_A2_trader.jpg`, `web2c_A3_after_reload.jpg`, `web2c_B1_raided_hostile.jpg`, `web2c_B2_after_reload.jpg`

### บั๊กที่พบและแก้ (ทำซ้ำ → แก้เฉพาะจุด → ทดสอบซ้ำ)

1. **ข้อความผิดเมื่อค่ายเป็นศัตรู** — ทำซ้ำ: ซ่อม → ปล้น Cache → กด E หรือ C ที่ Trader · เดิมขึ้น "Cache empty. The camp is hostile." ทั้งที่กด Trader · แก้ใน `ForestCamp.act()` ให้ Trader/Generator ตอบ "The camp is hostile: no repairs, rewards or trade." (`641cbf0`) + เช็ก headless
2. **prompt ไม่เปลี่ยนตามสถานะค่าย** — ทำซ้ำ: ซ่อมแล้วยืนที่ Generator ยังขึ้น "[E] Repair generator (2 cyan)"; ปล้นแล้วยืนที่ Cache ยังขึ้น "Raid cache…" · แก้ `ForestLanding._camp_prompt()` สร้าง prompt จาก powered/claimed/looted (`571c16c`) + เช็ก headless และ Web
3. **ต้นไม้บังลานค่าย** — ทำซ้ำ: เดินเข้าค่ายจากลานลงจอด Generator/Trader/Cache และป้ายถูกพุ่มไม้บัง · สาเหตุ: พร็อพต้นไม้ของบล็อก SouthEastForest เดิม (หนึ่งต้นลอยที่ (9.6, 1.38, 11.4) และแถวหน้าที่ z 14) ไม่ได้ย้ายตอนย่อบล็อก · ย้ายไป z 16.6–17.8 ใน `tools/build_forest_landing.gd` แล้ว regenerate ฉาก (`571c16c`) · ภาพ B1 ยืนยันว่าเห็นสถานีครบ

ปัญหาของสคริปต์ทดสอบเอง (ไม่ใช่บั๊กเกม): waypoint เดิมพาไปชนก้อนแร่ cyan_landing_b จนเดินต่อไม่ได้ (รอบ A แรกถูกหยุด) และ toast ของสถานีแบตทับข้อความค่ายก่อนสคริปต์อ่าน (รอบ B ที่ `641cbf0` ได้ 11/12 แต่จำนวนเซลล์ถูกต้อง) แก้สคริปต์แล้วรันใหม่ทั้งหมดบน `571c16c`

### ยังไม่ได้ทดสอบ

- GitHub Pages / deploy จริง, Windows และ GPU จริง (Web ใช้ SwiftShader)
- ปล้นค่ายโดยไม่ซ่อมก่อนบน Web (ครอบคลุมใน headless: `test_camp_rules`, `test_forest_camp`)
