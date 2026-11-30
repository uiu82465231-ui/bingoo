# การทดสอบ Phase 3 · เส้นทางป่าในเกมหลัก (F5)

รันจริงใน Claude Code cloud container (Linux x86_64, 4 คอร์, ไม่มี GPU, ไม่มี Windows) วันที่ 29 พ.ย. 2026 · Godot 4.7.2-stable + export templates 4.7.2 · Chromium 158.0.8127.36 (Playwright, SwiftShader) · branch `claude/starlit-phase-3-forest-route` แตกจาก `ebdbd71` (มี QA ค่าย 2C `9ceb336` ในประวัติ)

## SHA

| SHA | เนื้อหา |
|---|---|
| `ebdbd71` | ฐาน (ต้นแบบ Phase 3 ใน `experiments/`) |
| **`5313a1e`** (`5313a1ee0a570b3de222900450e4568679a69e70`) | โค้ดเส้นทางป่า — **Web release ทุกชุดด้านล่าง export จาก commit นี้** (`build/webroute/BUILD_SHA.txt`) |
| `682dd87`, `5c3593b`, `ed476c1` | แก้สคริปต์ทดสอบ Web เท่านั้น (ดู "รอบที่ล้ม") |
| `eb3516a`, `a905539` | README / AGENTS.md / ภาพ |

ระหว่าง `5313a1e` กับ HEAD ไม่มีไฟล์ใน `scripts/`, `tools/`, `scenes/`, `data/` เปลี่ยน (`git diff --stat 5313a1e HEAD -- scripts tools scenes data` ว่าง)

## ไปยังเส้นทาง

F5 → ออกจากยานลงทางลาด → เลี้ยวซ้าย (ตะวันตก) ผ่านแร่ไซแอนเข้า **RIVER GLADE** (x −20..−8, z 4.5..12.5) → E พุ่มผลไม้ → ว่ายข้ามแม่น้ำ (x −13.5..−11) → E SPRING → E โคนบันได ปีนขึ้น LOOKOUT CAMP → C คราฟต์ ration, R กิน → E หัวบันได ลง → ว่ายกลับ → เดินกลับยาน · ฉากทดลองเดิมยังเปิดด้วย F6 (`experiments/phase_3_first_planet/first_planet_traverse.tscn`, `experiments/phase_3_traverse/traverse.tscn`)

พื้นที่เลือกให้ไม่ทับเส้นทางเดิม: ค่าย 2C อยู่ฝั่งตะวันออก (x 9..19.5) Cargo อยู่ในยาน (2.3, 13.75) ลานลงจอดและแร่ cyan_landing_a (−5.6, 8.6) อยู่นอกลาน ทางเข้าลานคือขอบ x −8 ของลานลงจอด

## ค่าทดลองที่เลือก (`data/definitions/tuning_1b.json` → `route`)

| ค่า | ใช้ |
|---|---|
| อาหาร / น้ำเริ่มต้น | 80 / 70 (เต็ม 100) |
| ลดลง | อาหาร 0.2/s, น้ำ 0.35/s — **เริ่มลดหลังเก็บของครั้งแรกบนเส้นทางเท่านั้น** เฟสก่อนจึงไม่ถูกกระทบ |
| Trail ration | ผลไม้ 1 + น้ำสะอาด 1 จากกระเป๋า → +35 อาหาร, +45 น้ำ |
| หมด | อาหารหรือน้ำ 0 → เดิน/ว่ายช้าลงเหลือ 80% |
| ว่าย | 2.35 m/s, ลอยที่ y 0.035 (เท้าเสมอฝั่ง) |
| ปีน | 1.45 s ตามทางคงที่ (ขึ้นแนวตั้งข้างหน้าผาแล้วเข้าดาดฟ้า) |
| ไอเท็ม | `fruit_forest` (stack 3), `water_clean` (3), `trail_ration` (3) · station `route_camp` · recipe `craft_ration` |

## ผล

| ชุด | คำสั่ง | ผล |
|---|---|---|
| Headless ทั้งหมด | `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **950/950** exit 0, ~12 วินาที, ไม่มี error/warning (863 เดิม + `test_route_rules` 27 + `test_forest_route` 60) |
| Traverse Lab เดิม | `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd` | **21/21** |
| Web เส้นทางป่า | `node tests/web/web_playthrough_route.mjs "http://localhost:8021/index.html?noenemy" out` | **29/29**, no console errors, 2208 วินาที |
| Web ค่าย 2C เส้นทาง A | `node tests/web/web_playthrough_2c.mjs A "http://localhost:8022/index.html?noenemy" out` | **18/18**, no console errors |
| Web ค่าย 2C เส้นทาง B | `node tests/web/web_playthrough_2c.mjs B "http://localhost:8023/index.html?noenemy" out` | **13/13**, no console errors |
| Web Save QA | `node tests/web/save_qa_1b.mjs "http://localhost:8023/index.html?noenemy"` | **4/4** (8 นาที 7 วินาที) |
| Web playthrough 2B (ข้ามดาว, Star Map, rebreather, สถานะสัตว์) | `node tests/web/web_playthrough_2b.mjs "http://localhost:8024/index.html?noenemy" out` | **23/23**, no console errors |
| ภาพจาก renderer | `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_route.gd` | `docs/screenshots/route_0*.jpg` |

### Web เส้นทางป่า (คีย์บอร์ด + เมาส์ เกมใหม่)

| ขั้น | ผลจริง |
|---|---|
| เริ่ม | traverse walk, เส้นทางยังไม่เริ่ม, แม่น้ำลงทะเบียน |
| ยาน → ลาน → E พุ่มผลไม้ | Forest fruit 1, HUD "WALK Food 80 Water 70 Fruit 1…" · E ซ้ำไม่ได้เพิ่ม |
| ลงแม่น้ำ | SWIM ที่ y 0.03 |
| ขึ้นฝั่งตะวันตก | WALK y 0 · **Shift dash** 4.1 m · **คลิกขวา** เดิน 1.9 m · E ที่ SPRING ได้น้ำ 1 |
| E โคนบันได | CLIMB → ถึงดาดฟ้า (−17.25, 2.4, 6.3) |
| C ที่แคมป์ / C ซ้ำ | ration 1 (ผลไม้และน้ำหาย) / ไม่มีอะไรเกิด |
| R | อาหาร 72.5 → 99.8, น้ำ 56.9 → 99.6 |
| **K + รีโหลดบนดาดฟ้า** | ตำแหน่งเดิม (−17.85, 2.4, 6.3) จุดที่เก็บแล้วและค่าอาหาร/น้ำอยู่ครบ |
| E หัวบันได | ลงถึงโคน (−15.95, 0, 6.3) |
| ลงแม่น้ำอีกครั้ง → **K + รีโหลดในน้ำ** | กลับมาบนฝั่ง (−14.9, 0, 9.4) WALK, ของและความคืบหน้าครบ |
| เดินกลับยาน | location ship |

### เช็ก headless ในฉากจริง (`tests/integration/test_forest_route.gd`, 60 ข้อ)

 1. route glade and controller in the main scene
 2. river registered as a water area on the forest
 3. river trench is open to its bed (floor at -1.20)
 4. ground tiles split around the river
 5. food/water HUD hidden at the ship before the route
 6. walked from the ship into the glade
 7. fruit bush is the E target
 8. E picks a fruit; route started, HUD shows food/water
 9. pressing E again gives nothing
10. to the east bank
11. into the river: swimming at the surface
12. HUD shows SWIM
13. no E target while swimming
14. dash does nothing in water (0.47 m in 12 frames)
15. right-click orders are ignored while swimming (moved 0.000 m)
16. swims at swim speed without sinking (max off surface 0.034 m)
17. swam to the west bank
18. climbed out on the west bank: walking
19. dash works again on the bank (3.19 m)
20. right-click order works again on the bank (moved 2.48 m)
21. E works again after swimming: spring is the target
22. filled a flask of clean water
23. to the ladder foot
24. ladder foot is the E target
25. E starts the climb
26. climbing: no dash, no E target, input ignored
27. reached the lookout deck
28. dash on the deck stays on the deck (rails)
29. lookout camp prompt
30. not enough (no water): nothing crafted, fruit kept
31. bag restored for the real craft
32. C crafts one ration: inputs and output in one step
33. pressing C again crafts nothing
34. R eats the ration: food 40 -> 74.99, water 30 -> 74.99
35. back to the ladder top
36. ladder top is the E target
37. climbed down to the ladder foot
38. right-click works after climbing (moved 2.25 m)
39. back into the river from the west bank
40. swam to the east bank
41. out on the east bank: walking
42. walked back aboard the ship
43. swimming again mid-route
44. save before reload
45. reload after K in the river: back on the east bank (last safe spot)
46. reload keeps gathered points and needs
47. gathered bush stays empty, the other still has fruit
48. checkpoint in the river: loads at the nearest safe point
49. checkpoint in the river: progress kept
50. checkpoint mid-ladder: loads at the nearest safe point
51. checkpoint mid-ladder: progress kept
52. a checkpoint on the deck is kept
53. save_v1_from_1b.json loads with a fresh route
54. save_v2_from_2a.json loads with a fresh route
55. save_v3_from_2b.json loads with a fresh route
56. 2B save: Emberling and its gear intact
57. fresh route: fruit back on the bush
58. on the Spore moon: no river, route nodes disabled
59. moon floor covers the forest river trench (0.00)
60. home again: river back

`tests/unit/test_route_rules.gd` (27 ข้อ): ข้อมูล content, เก็บครั้งเดียว, กระเป๋าเต็ม (จุดยังไม่ถูกเก็บ), ของไม่พอไม่หักอะไร, คราฟต์ใช้ช่องที่วัตถุดิบเพิ่งว่าง, คราฟต์จากกระเป๋าเท่านั้น, กิน/อิ่ม, อัตราลดและค่าหมด, บล็อกเซฟ `forest_route` (round trip, เซฟไม่มีบล็อก → เริ่มใหม่, ปฏิเสธ 5 แบบโดย state ไม่เปลี่ยน)

## บั๊กที่เจอและแก้ (ก่อน `5313a1e`)

1. **Dash ที่สั่งระหว่างปีนถูกเก็บไว้แล้วออกตัวทันทีที่ปีนเสร็จ** จนหลุดจากดาดฟ้าทางช่องบันได — ทำซ้ำ: เริ่มปีน กด Dash ระหว่างปีน · `PlayerController` ทิ้งคำขอ dash/คลิกที่เกิดระหว่างปีน และปิดราวด้านบันได (การปีนเคลื่อนตามทางโดยไม่ชน)
2. **ผู้เล่นหายเมื่ออยู่ในน้ำ** (shader บ่อเดิมไม่เขียน depth จึงวาดทับสไปรต์) → ใช้วัสดุแม่น้ำโปร่งแสง `render_priority -1`
3. **ลานมืดและหน้าตัดป่าโล่ง** → ต้นไม้ (เฉพาะด้านเหนือ ไม่บังกล้อง) เฟิร์น โคม และแสงจาก asset เดิม

## รอบที่ล้ม (สคริปต์ทดสอบ ไม่ใช่บั๊กเกม) — แก้แล้วรันใหม่บน build เดิม

- Web เส้นทางป่ารอบ 1: 28/29 — Shift+S พาไปชนขอบใต้ แล้วคลิกขวาลงในบล็อกป่า (ไม่มีทาง) · รอบ 2 ถูกหยุดหลังจุดคลิกชิดขอบเหนือ (เดิน 0.6 m) · แก้ให้เดินกลับกลางฝั่งก่อนคลิก (`5c3593b`) → รอบ 3 ผ่าน 29/29
- Web ค่าย A รอบ 1: ขุดได้ 2/3 ขณะเบราว์เซอร์ 4 ตัวรันพร้อมกัน (headless ขุดจุดเดียวกันได้ปกติ) · เพิ่มการกด E ซ้ำเมื่อของไม่เพิ่ม (`682dd87`) · รอบ 2 ติดกล่อง Generator หลังบินกลับ (เดินตรงชนกล่อง) · เพิ่มทางอ้อม (`ed476c1`) → รอบ 3 ผ่าน 18/18
- เซิร์ฟเวอร์ทดสอบ 4 ตัวถูกหยุดอัตโนมัติเมื่อครบเวลา 2 ชั่วโมงหลังทุกชุดจบแล้ว

## คำเตือน Jolt

ในรอบนี้ (ชุดเต็ม 3 รอบบน branch นี้) **ไม่พบ** `WARNING: Jolt Physics job system exceeded the maximum number of jobs` · ที่เคยพบอยู่ใน log ของ branch ต้นแบบ (`docs/TESTING-3-FIRST-PLANET.md`): ขึ้น 1 บรรทัดระหว่างชุดเต็ม ตำแหน่งใน log อยู่หลังเช็ก "walked back" ของ `test_phase3_first_planet` (ช่วงที่ chunk ถูกสร้าง/ถอดต่อเนื่อง) และอีกครั้งที่ `571c16c` ขณะเบราว์เซอร์ 3 ตัวรันพร้อมกัน · อาการที่เห็น: ข้อความเดียว ไม่มีผลต่อเทสต์ (ผ่านครบทุกครั้ง) ไม่มีการค้าง · สภาพแวดล้อม: 4 คอร์, headless, `--fixed-fps 60` · ยังไม่ได้หาสาเหตุลึก

## ยังไม่ได้ทำ / ข้อจำกัด

- **chunk:** เกมหลักไม่ได้ใช้ chunk (ลานเป็นส่วนของฉาก forest_landing ที่สร้างจาก generator) จึงไม่มีรอยต่อในน้ำหรือทางปีนให้ทดสอบในเกมหลัก การข้ามรอยต่อทดสอบเฉพาะในฉากต้นแบบ F6 (`docs/TESTING-3-FIRST-PLANET.md`)
- **Windows / GPU จริง:** ไม่มีในสภาพแวดล้อมนี้ Web ใช้ SwiftShader (~1 FPS) ภาพ renderer จาก Xvfb + Mesa · ยังไม่ได้กด F5 ด้วยมือบนเครื่องจริง · ยังไม่ทดสอบ GitHub Pages
- objective ด้านบนจอยังเป็นข้อความเดิมของ 1B/2A ขณะเดินเส้นทาง (HUD บรรทัดเส้นทางบอกสถานะแทน)
- อาหาร/น้ำหมดมีผลแค่ความเร็ว 80% ไม่มีความเสียหายหรือความตาย
- ใช้ภาพเดิม + primitive · พักไว้ตามคำสั่ง: รถ โดรน ดำน้ำ บอสเพิ่ม โลกขนาดใหญ่ โมเดล

## River Glade objective QA — 1e9316548002a7fe3e58c0daf653da73b1c21473

Local Web release, Godot 4.7.2, Chromium 156 / SwiftShader, fresh browser profile. The official 4.7.2-stable export templates archive matched the published SHA-256 f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011.

```sh
godot --headless --editor --import
godot --headless --export-release Web build/rg-qa/index.html
python3 -m http.server 4193 --bind 127.0.0.1 --directory build/rg-qa
node tests/web/web_playthrough_route.mjs 'http://127.0.0.1:4193/index.html?noenemy' /tmp/rgshots
godot --headless --fixed-fps 60 --script res://tests/run_tests.gd
godot --headless --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd
```

Web 39/39, zero console errors. Fruit → swim west → fill flask → climb → craft → eat → descend → ship. Reload immediately after Game saved restored the deck checkpoint (-17.85, 2.4, 6.3), bag, gathered sources, needs and descent objective. Boarding restored the main objective. A pre-route 2B SaveV3 fixture placed in the glade with a Beacon displayed the recovery objective. Headless 965/965 and Traverse Lab 21/21.

## River chunk regression

Open the main scene with F5 and walk west from the ship to River Glade.
The river streams across one east–west seam. The ladder and deck stay in the main scene.
The headless forest route suite walks away until both halves unload, returns,
checks the bed at the seam, swims across in both directions and verifies that
harvested fruit stays gone after re-instancing and reloading.

On the chunk build, the main headless suite passed 977/977 and Traverse Lab
passed 21/21. On the local Web release, River Glade passed 39/39, camp A
18/18, camp B 13/13 and interplanetary travel 23/23, each with zero console
errors. All four Web save QA groups reached their PASS markers.

## Lookout Camp ladder across streamed chunks

Base `8e06fd932c5ca40585dcfea07b56d44e71fe759c`. The baseline counts were
977 main headless, 21 Traverse Lab and 39 Web route checks. The local Web
release for this change was exported from `306e5831a4563117620658b083d615d9e801f4e9`
using Godot 4.7.2-stable and the matching Web release template.

The path follows the original markers from the foot (-15.95, 0, 6.3) up to
the lip (-15.95, 2.42, 6.3), then across the cliff edge at x = -16.5 to the
deck (-17.25, 2.4, 6.3). The bank chunk owns the ladder and its lower E
target. The deck chunk owns the upper E target, camp and four rail colliders.
The terrain underneath stays available to the checkpoint support ray during a
cold boot. Both chunks use the river's 15 m load and 17 m unload distances.
CLIMB keeps both resident until the player finishes or resets.

### Replay

1. Press F5, leave the ship, walk west to River Glade and pick a fruit with E.
   Swim across the river, take water at the spring and walk to the ladder.
2. Press E at the foot. During ascent, press K and reload immediately after
   “Game saved”. Check the last safe ground position, fruit and water, consumed
   sources and climb objective. Ascend again.
3. At camp press C then R. Save and reload on the deck. Check the position
   and descent objective. Press E to descend. Try Dash, right-click and E
   during transit in either direction and resume walking on arrival.
4. Walk east past (8, 0, 10.2), return and use both ends again. The integration
   test checks that the former instances were freed, the two E targets are
   unique, the rails only exist once and the player lands on walkable ground.

### Commands

Run from the project root. Web QA uses a fresh Chromium context and its own
loopback origin. Headless route tests use `user://test_saves/forest_route_it.json`.

```sh
godot --headless --editor --import
godot --headless --fixed-fps 60 --script res://tests/run_tests.gd
godot --headless --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd
mkdir -p build/climb /tmp/lookshots
godot --headless --export-release Web build/climb/index.html
python3 -m http.server 4196 --bind 127.0.0.1 --directory build/climb
# In another terminal, with Playwright and Chromium installed
node tests/web/web_playthrough_route.mjs 'http://127.0.0.1:4196/index.html?noenemy' /tmp/lookshots
```

The runner used the system Chromium with SwiftShader, a 1280×720 viewport
and a 0.375 device scale factor (480 physical pixels wide).

The headless run on the final tests passed **992/992**, and Traverse Lab
passed **21/21**. Moving the streaming probe outside the unload radius
during CLIMB kept both chunks alive; cancelling at that location removed
both. Repeating the focused route suite with the base revision's player
controller reproduced queued right-click orders after both ascent and descent.
The updated controller passed both checks.

Two intermediate full runs failed only the existing moon navmesh check
(989 passed, 1 failed each). The test queried the replacement mesh after
three physics ticks. It now waits up to 120 ticks for the navigation server's
iteration to advance before asserting the same walkable position. The final
suite includes this test and the two additional pin/cancel assertions.

Chromium 156.0.8078.79 completed the local release playthrough in 647 s:
**41/41 passed, 0 failed, 0 console or page errors**. After “Game saved”,
immediate reload during ascent restored (-15.80, 0, 6.23), one fruit, one
water, both harvested IDs and the climb objective. Reload on the deck
restored (-17.85, 2.4, 6.3), the empty post-ration bag and the descent
objective. Reload in the river returned the explorer to (-14.9, 0, 9.4).
Walking back aboard restored the main objective, and Beacon recovery took
priority when opening the pre-route SaveV3 fixture. Changes following the
export commit affect headless tests and this report only.
