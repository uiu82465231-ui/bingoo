# การทดสอบเส้นทางสำรวจ Lookout (Lookout survey route)

รันจริงใน Claude Code cloud container (Linux x86_64, 4 คอร์, ไม่มี GPU, ไม่มี Windows) วันที่ 30 พ.ย. 2026 · Godot 4.7.2-stable + export templates 4.7.2 · Chromium 158.0.8127.36 (Playwright, SwiftShader, 1280×720, โปรไฟล์ใหม่ต่อรอบ, origin แยกต่อรอบที่ `127.0.0.1`) · branch `feature/starlit-lookout-survey-route` แตกจาก `bf0608d` (หัว `origin/codex/starlit-river-glade-climb-chunks` ไม่มี commit ใหม่กว่า)

## SHA

| SHA | เนื้อหา |
|---|---|
| `bf0608d` | ฐาน (เอกสารส่งต่อ) · gameplay เหมือน `306e583` (`git diff 306e583 bf0608d -- scripts tools scenes data` ว่าง) |
| `ee25a96` | พื้นที่ + chunk + สถานี + SaveV3 (Headless 992/992) |
| `1990b00` | เทสต์ rules/scene + fixture เซฟจาก build ฐาน (Headless 1083/1083) |
| `c63fb7f` | สคริปต์ Web ของเส้นทางใหม่ |
| **`7c1a73b`** (`7c1a73b1baceecb097156d24af81b55a03cee546`) | แก้ objective บนดาดฟ้าเมื่อพก ration (ดู "บั๊ก") — **Web release ทุกชุดของรอบสุดท้าย export จาก commit นี้** (`build/survey/BUILD_SHA.txt`) |
| `d27a331`, `c50d5a7`, commit นี้ | README / AGENTS.md / ภาพ / เอกสารนี้ (ไม่แตะ gameplay) |

## ไปยังพื้นที่ใหม่

F5 → ออกจากยาน เดินตะวันตกเข้า River Glade → E ผลไม้ → ว่ายข้ามแม่น้ำ → E น้ำพุ → E บันไดเดิม ปีนขึ้น LOOKOUT CAMP → C คราฟต์ trail ration → **เดินขึ้นเหนือออกจากดาดฟ้า** ตามป้าย SURVEY TRAIL (สันหน้าผาระดับเดียวกับดาดฟ้า x −20..−16.5, z −10..4.5)

1. **SURVEY PART** 3 จุด: A (−19.3, 2.4, 2.8), B (−17.5, 2.4, −4.0), C (−19.3, 2.4, −8.4) · รหัสคงที่ `survey_part_a/b/c` · กด E ซ้ำไม่ได้เพิ่ม
2. **REST POINT** (−19.2, 2.4, −1.4): E กิน ration (กติกาอาหาร/น้ำเดิม) · เข้าแนวสันเมื่ออาหารหรือน้ำ < 30 มีคำเตือนให้กินก่อน (ไม่บล็อก)
3. **SURVEY STATION** ปลายเหนือ (−17.6, 2.4, −9.0): prompt แสดง "needs 3 survey parts (have n) · unlocks: return ramp + reward (2 cells, 1 trail ration)" → E ขึ้นขั้นยืนยัน → E อีกครั้งซ่อม (เดินออกไปยกเลิกการยืนยัน) · ไฟสถานะแดง→เขียว ป้าย OFFLINE→ONLINE
4. **รางวัลครั้งแรก** E ที่สถานีหลังซ่อม: 2 battery cells + 1 trail ration (ทั้งชุดหรือไม่ได้เลย กระเป๋าเต็ม = รอรับทีหลัง การซ่อมและทางลัดอยู่ครบ)
5. **RETURN RAMP** ทางลาดลงตะวันออกจากสัน (z 1..3) เปิดเมื่อซ่อมแล้ว ลงถึงทาง shortcut ใกล้ลานลงจอด (−8.9, 0, 2) → เดินกลับยาน = เส้นทางสำรวจเสร็จ

**หัวข้อภารกิจ:** `Survey: Walk north…` (บนดาดฟ้าเมื่อมีหรือกิน ration แล้ว) → `Find survey parts on the ridge (n/3)` → `Repair the survey station…` → `Take the station reward (E), then the return ramp east` / `Take the return ramp east of the ridge` → `Return to the ship` · Beacon, Pod ของ Lumen และ Emberling Critical/Pod อยู่เหนือหัวข้อสำรวจ

**chunk:** `survey_south` (ราว, part A, rest point) | รอยต่อ z −2.5 บนพื้นสัน | `survey_north` (ราว, part B/C, สถานี) และ `survey_ramp` (ทางลาด, ผนัง, สิ่งกีดขวาง) · โหลด 15 m / ถอด 17 m แบบ chunk แม่น้ำเดิม · พื้นสันเป็น collider ถาวรในฉาก (รองรับ checkpoint ตอนเปิดเกม) · บันไดเดิม ทางกลับเดิม (ลงบันได + ว่าย) และจุดเกิดที่ยานไม่เปลี่ยน · ดาดฟ้าเหลือราว 3 ด้าน (ด้านเหนือเปิดสู่สัน)

**เซฟ:** SaveV3 บล็อก `lookout_survey` = `{started, parts[], repaired, reward_claimed, shortcut_used, complete}` ตรวจเข้ม (แต่ละขั้นต้องมีขั้นก่อนหน้า) · เซฟเก่าที่ไม่มีบล็อกนี้ → พื้นที่เริ่มใหม่ ข้อมูลอื่นครบ · checkpoint บนทางลาด (chunk) → จุดปลอดภัยของ survey ใกล้สุด

**ค่าทดลอง** (`tuning_1b.json` → `survey`): parts 3, รางวัล battery 2 + trail_ration 1, เตือนเมื่อ need < 30, เวลายืนยันซ่อม 6 s · ไอเท็มใหม่ `survey_part` (stack 3)

## ผล

### ฐาน `bf0608d` (รันเองก่อนแก้ แยกจากผลอ้างอิงในเอกสารเดิม 992 / 21 / 41)

| ชุด | ผลที่รันเอง |
|---|---|
| Headless `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **992/992** (14 s) · Jolt warning 1 ครั้งใน `test_camp_scene` |
| Traverse Lab `… --script res://experiments/phase_3_traverse/test_traverse.gd` | **21/21** |
| Web River Glade `node tests/web/web_playthrough_route.mjs …` (export จาก `bf0608d`) | **41/41**, 0 console errors, 1344 s |
| GitHub Pages https://uiu82465231-ui.github.io/bingoo/ | **ตรวจออนไลน์ไม่ได้**: egress proxy ของ environment นี้ปฏิเสธ host `uiu82465231-ui.github.io` (HTTP 403) · อ่านจาก branch `gh-pages` แทน: commit `b5b8226` "Publish tested River Glade Lookout Web release 306e583", `BUILD_SHA.txt` = `306e5831a4563117620658b083d615d9e801f4e9` (ไม่ใช่ผลการเปิดเกมออนไลน์) |

### รอบสุดท้าย `7c1a73b` (Web export จาก commit นี้)

| ชุด | คำสั่ง | ผล |
|---|---|---|
| Headless (3 รอบ) | `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **1084/1084** ทุกรอบ (18–20 s) · Jolt warning 2 ใน 3 รอบ ทั้งสองครั้งใน `test_phase3_first_planet` (ต้นแบบ F6) ขณะเบราว์เซอร์รันพร้อมกัน |
| Traverse Lab | `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd` | **21/21** |
| **Web เส้นทางสำรวจ (ใหม่)** | `node tests/web/web_playthrough_survey.mjs "http://127.0.0.1:8051/index.html?noenemy" out` | **40/40**, 0 console errors, 3186 s |
| Web River Glade | `node tests/web/web_playthrough_route.mjs "http://127.0.0.1:8052/index.html?noenemy" out` | **41/41**, 0 console errors |
| Web ค่าย 2C เส้นทาง A | `node tests/web/web_playthrough_2c.mjs A "http://127.0.0.1:8053/index.html?noenemy" out` | **18/18**, 0 console errors |
| Web ค่าย 2C เส้นทาง B | `node tests/web/web_playthrough_2c.mjs B "http://127.0.0.1:8054/index.html?noenemy" out` | **13/13**, 0 console errors |
| Web ข้ามดาว 2B | `node tests/web/web_playthrough_2b.mjs "http://127.0.0.1:8055/index.html?noenemy" out` | **23/23**, 0 console errors |
| Web Save QA | `node tests/web/save_qa_1b.mjs "http://127.0.0.1:8054/index.html?noenemy"` | **4/4** (5 นาที 54 วินาที) |

เทสต์ใหม่ใน headless: `test_survey_rules` 36, `test_lookout_survey` 56 (= 92) · `test_forest_route` / Web River Glade ปรับ 3 จุดตามดีไซน์ใหม่ (ดาดฟ้าชี้ไปสัน, ราวดาดฟ้า 3 ด้าน)

### Web เส้นทางสำรวจ (คีย์บอร์ด + เมาส์, เกมใหม่, local release `7c1a73b`)

ยาน → ผลไม้ → ว่ายข้าม → น้ำพุ → บันไดเดิม → C คราฟต์ ration (objective ชี้ขึ้นเหนือ) → ขึ้นสัน (survey เริ่ม 0/3) → part A (1/3) · E ซ้ำไม่เพิ่ม → rest point E กิน (อาหาร 72.4 → 99.8) → ข้ามรอยต่อ z −2.5 บนพื้นสัน (y 2.4: −0.55 → −2.77) → part B (2/3) → สถานี: prompt แสดงของที่ต้องใช้และสิ่งที่ปลดล็อก, E ด้วย 2 parts ถูกปฏิเสธไม่เสียของ → part C (3/3) → **K + รีโหลด 1 (เก็บครบ ก่อนซ่อม)**: ตำแหน่ง (−19.02, 2.4, −8) เดิม, parts 3, objective ซ่อม → E (ขั้นยืนยัน ไม่เสียของ) → E ซ่อม (parts 3 → 0) → **K + รีโหลด 2 (ซ่อมแล้ว ยังไม่รับรางวัล)**: repaired, reward ยังไม่รับ, parts ไม่คืน, objective รับรางวัล → E รางวัล +2 cells +1 ration → E ซ้ำไม่ได้เพิ่ม → ลงทางลาด → shortcut_used → **K + รีโหลด 3 (หลังใช้ทางลัด)**: (−8.88, 0, 2.03) เดิม objective "Return to the ship" → ขึ้นยาน survey complete · 0 console errors

ภาพจาก build ที่ทดสอบจริง: `docs/screenshots/survey_web_01_ridge_entrance.jpg` (ทางเข้าจาก Lookout: parts, rest point, ทางลาดปิด BLOCKED), `survey_web_02_station_offline.jpg`, `survey_web_03_station_online.jpg` (สถานีหลังซ่อม), `survey_web_04_return_ramp.jpg` (ทางกลับเปิดแล้ว), `survey_web_05_home.jpg`

### เช็ก headless ในฉากจริง (`tests/integration/test_lookout_survey.gd`, 56 ข้อ)

 1. the original ladder is the E target
 2. climbed the original ladder to the deck
 3. survey chunks resident near the lookout
 4. survey not started on the deck
 5. a crafted ration in the bag already points north along the ridge
 6. walked north off the deck onto the ridge
 7. ridge starts the survey: find parts
 8. low food warns before the long ridge (needs unchanged)
 9. part A picked up (1/3)
10. E again at part A: nothing more
11. walked across the z = -2.5 seam on the ridge without dropping
12. part B picked up (2/3)
13. station prompt lists parts and unlocks before confirming
14. repair refused with 2 parts
15. part C: 3/3, objective -> repair
16. save before reload
17. reload 1 (parts, before repair): spot, parts, objective kept
18. reload 1: picked-up part points stay empty
19. first E asks to confirm (nothing used yet)
20. walking away cancels the confirmation
21. E, E: repaired with exactly 3 parts
22. station shows ONLINE
23. the ramp barrier is gone
24. repaired; the reward is a separate step
25. prompt offers the reward
26. bag full: reward waits, bag unchanged
27. pressing again with a full bag: still waiting
28. ramp still open with the reward waiting
29. save before reload
30. reload 2 (repaired, reward waiting): ramp open, objective
31. came back: +2 cells, +1 ration
32. E again: reward once
33. station prompt: ramp open
34. to the top of the return ramp
35. walked down the return ramp to the trail
36. objective -> return to the ship
37. save before reload
38. reload 3 (after the ramp): spot and objective kept
39. back aboard: survey complete
40. walked far east
41. all survey chunks freed
42. back to the ramp bottom
43. ramp chunk rebuilt open
44. walked up the rebuilt ramp onto the ridge
45. rebuilt chunks: no part to pick again, station still ONLINE
46. each survey interactable exists once
47. two parts in the bag
48. down on the ridge: parts in a Beacon; Beacon objective outranks the survey
49. Beacon lies on the ridge floor
50. Beacon recovered: parts back, survey resumes
51. checkpoint on the streamed ramp: nearest survey safe point, items kept
52. fixture: SaveV3 from the Lookout build (no survey block)
53. pre-survey save loads
54. survey area starts fresh
55. bag, camp, River Glade progress, Emberling + rebreather and Lumen kept
56. ramp barrier back in place for a fresh survey

## บั๊กที่เจอและแก้

1. **ดาดฟ้ายังบอกให้กิน ration ทั้งที่ผู้เล่นเตรียมเสบียงพกไว้แล้ว** — ทำซ้ำ (Web รอบแรกที่ `c63fb7f`): คราฟต์ ration ที่แคมป์แล้วไม่กิน → objective "River Glade: Eat the trail ration" ไม่ชี้ไปสัน · แก้ให้หัวข้อสำรวจขึ้นเมื่อมี ration ในกระเป๋าหรือกินแล้ว (`7c1a73b`) + เช็ก headless · รันทุกชุด Web ใหม่บน `7c1a73b`
2. ก่อน commit (จากภาพ Xvfb): ต้นไม้ที่ย้ายจากสันไปยืนหน้าทางลาดบังทางลาดจากมุมกล้อง → ย้ายไปด้านเหนือของ corridor · จานสถานีวาดทับป้าย → ย่อ
3. ไม่พบบั๊ก Beacon: ตายบนสันขณะถือ 2 parts → Beacon อยู่บนพื้นสัน (y 2.4), objective Beacon อยู่เหนือ survey, กู้แล้ว parts กลับมา ภารกิจเดินต่อได้ (headless)

## ยังตรวจไม่ได้ / ข้อจำกัด

- **GitHub Pages ออนไลน์**: host ถูก network policy ของ environment ปฏิเสธ (เพิ่ม `uiu82465231-ui.github.io` ใน Allowed domains ของ cloud environment ถ้าต้องการตรวจ) · ยังไม่ได้ deploy build ใหม่ตามคำสั่ง
- **Windows / GPU จริง**: ไม่มีในสภาพแวดล้อมนี้ Web ใช้ SwiftShader ภาพ renderer จาก Xvfb + Mesa
- **คลิกขวาบนสัน/ทางลาด**: ยังไม่ได้ทดสอบคำสั่งคลิกขวาบนพื้นที่ใหม่ (navmesh ของคลิกขวาสร้างจาก static collider ของฉาก ส่วนทางลาดอยู่ใน chunk) · เส้นทางทั้งหมดทดสอบด้วย WASD
- **Jolt warning**: ข้อความเดียวเป็นครั้งคราว ไม่มีผลต่อเทสต์ เกิดในชุดต้นแบบ F6 / ค่ายต้นแบบ ไม่เคยเกิดในชุด survey ยังไม่ได้หาสาเหตุ
- พักไว้ตามคำสั่ง: รถ โดรน ดำน้ำ บอสใหม่ ดาวใหม่
