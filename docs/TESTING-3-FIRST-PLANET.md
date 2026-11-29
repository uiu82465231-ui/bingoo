# การทดสอบ Phase 3 (ต้นแบบ) · ดาวแรก: ว่ายน้ำ ปีน และเสบียงบน chunk

รันจริงใน Claude Code cloud container วันที่ 29 พ.ย. 2026 · Godot 4.7.2-stable · branch `claude/starlit-phase-3-first-planet` แตกจาก `9ceb336` (commit ที่ปิด Web QA ของ 2C)

## SHA และวิธีเปิด

| SHA | เนื้อหา |
|---|---|
| `9ceb336` | ฐาน: 2C Web QA ปิดแล้ว (ดู `docs/TESTING-2C.md`) |
| **`1665ec5`** (`1665ec5654494b5ec9ee2ffe14d90d850dc36f52`) | ต้นแบบ Phase 3 + เทสต์ (ผลด้านล่างรันบน working tree ที่ตรงกับ SHA นี้) |

เปิด `experiments/phase_3_first_planet/first_planet_traverse.tscn` ใน editor แล้วกด **F6** · `project.godot` ไม่ได้แก้ **F5 ยังเปิดเกมหลัก** · ปุ่มและเลย์เอาต์ดู `experiments/phase_3_first_planet/README.md`

## ผล

| ชุด | คำสั่ง | ผล |
|---|---|---|
| Headless ทั้งหมด | `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **863/863** (= 813 เดิม + 50 ใหม่), ~11 วินาที |
| Traverse Lab เดิม | `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd` | **21/21** |
| เฉพาะ Phase 3 | `STARLIT_TEST_ONLY=test_phase3 godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **50/50** (รัน 3 รอบ ไม่มี warning) |
| ปิดแล้วเปิดใหม่ 2 process | `godot … --script res://experiments/phase_3_first_planet/reopen_check.gd -- write` แล้ว `-- read` | WRITE: (11.963, 0.035, 3.003) ว่ายอยู่บนรอยต่อ, fruit 1, gathered [fruit_west_a], saved true → READ (process ใหม่): ตำแหน่งเดียวกัน ยังลอยน้ำ, fruit 1, gathered [fruit_west_a], ผลไม้ที่เก็บแล้วไม่ถูกสร้างกลับ, "Loaded the traverse save." |
| ภาพจาก renderer | `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_phase3.gd` | 4 ภาพใน `docs/screenshots/p3_0*.jpg` |

ค่าที่วัดได้ขณะว่ายข้ามรอยต่อ x = 12 ทั้งสองทิศ: ต่ำกว่าผิวน้ำสูงสุด 0.000 m, สูงกว่าผิวน้ำ 0.000 m, ก้าวที่ช้าสุด 0.039 m/เฟรม (= ความเร็วว่ายเต็ม 2.35 m/s ไม่มีการติดขอบ) · ข้ามรอยต่อ: โหลด 3 chunk ถอด 3 chunk · ระหว่างปีนขึ้น: โหลด 3 / ถอด 3 · ระหว่างปีนลง: โหลด 3

### เช็กทั้ง 50 ข้อ (`tests/integration/test_phase3_first_planet.gd`)

 1. spawn on the west bank, 3 x 3 chunks resident
 2. nothing to gather at spawn
 3. walked to the fruit
 4. E gathers fruit
 5. the same fruit cannot be gathered twice
 6. walked to the west bank
 7. stepped off the bank into the river
 8. swimming at the surface
 9. swam east across the x = 12 seam
10. crossing the seam streamed chunks (loaded 3, freed 3)
11. eastward: no sinking or snag (max below surface 0.000 m, above -0.000 m, slowest step 0.039 m/frame)
12. climbed out on the east bank
13. standing on the east bank
14. filled a flask at the spring
15. the spring gives once
16. back into the river from the east bank
17. swam west across the seam
18. westward: no sinking or snag (max below surface 0.000 m, above -0.000 m, slowest step 0.039 m/frame)
19. climbed out on the west bank
20. standing on the west bank
21. and across once more to the east bank
22. walked to the ladder foot
23. ladder foot is in chunk (1, -1)
24. E starts the climb
25. no saving mid-climb
26. reached the deck in chunk (1, -2)
27. chunks loaded and freed during the climb (3 / 3)
28. both cliff chunks resident
29. no crafting away from the camp
30. crafted a ration at the lookout (fruit + water)
31. nothing left to craft
32. back to the ladder top
33. E starts the descent
34. down at the foot; chunks streamed back during the descent (3 loaded)
35. walked far east
36. the source chunks were freed
37. walked back
38. rebuilt chunks: spring and first fruit stay gathered
39. spring gives nothing again
40. first fruit gives nothing again
41. gathered the second fruit
42. swimming on the seam
43. K saved while swimming
44. reopened: same spot, still afloat
45. reopened: supplies and needs restored
46. reopened: gathered sources stay gathered
47. swam on to the east bank after reopening
48. ate the ration
49. invalid save: fresh start
50. invalid save file left untouched

## บั๊กที่เจอและแก้ก่อน commit (จากภาพ renderer)

- ตัวผู้เล่นถูกวาดเยื้องจากตัวชนจริง ~4–6 m: กล่องภาพสร้างหลังย้ายผู้เล่นไปจุดเกิดและตั้งด้วย global position → สร้างภาพก่อนย้าย
- เห็นขอบโลกที่ยังไม่โหลดด้านข้างจอ: กล้องสูง 19 m (กว้าง ~34 m) กว้างกว่า 3 × 3 chunk → ลดเป็น 13 m (ครึ่งความกว้าง ~11.6 m < 12 m)
- ป้าย FRUIT ค้างหลังเก็บ: ป้ายเป็นลูกของ chunk → ย้ายเป็นลูกของจุดทรัพยากร

## ข้อสังเกต / ยังไม่ได้ตรวจ

- `WARNING: Jolt Physics job system exceeded the maximum number of jobs` ขึ้นเป็นครั้งคราว (1 ใน 3 รอบของชุดเต็ม, 0 ใน 3 รอบของชุด Phase 3 เดี่ยว และเคยขึ้น 1 ครั้งที่ `571c16c` ก่อนมีโค้ด Phase 3 ขณะเบราว์เซอร์ทดสอบรันพร้อมกัน) ทุกรอบยังผ่านครบ ยังไม่ได้หาสาเหตุ
- ยังไม่ได้เปิด F6 ด้วยมือบนเครื่องที่มีจอ/GPU จริง (ภาพได้จาก Xvfb + Mesa) และยังไม่ได้ทดสอบ Web export ของฉากทดลอง
- ฉากทดลองยังไม่ต่อกับเกมหลัก (ไม่มี inventory/SaveV3 ร่วม) และใช้ placeholder ทั้งหมด
- พักไว้ตามคำสั่ง: รถ โดรน บอสเพิ่ม ดาวใหม่ การนำเข้าโมเดล
