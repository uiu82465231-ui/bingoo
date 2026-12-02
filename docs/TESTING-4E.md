# STARLiT — Phase 4E Testing & Verification (`docs/TESTING-4E.md`)

- **Engine**: Godot `4.7.2-stable` (official), `gl_compatibility`, Jolt physics
- **Working Tree**: `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`
- **Branch / Base SHA**: `fix/starlit-night-rover-qa` @ `4fd0784` (+ local uncommitted Phase 4D/4E changes)
- **Web Build**: `build/web/index.html` (exported once from final working tree; kept out of Git with `build/.gdignore`)
- **Web QA Browser**: Microsoft Edge (`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`, Playwright isolated context, SwiftShader WebGL)

---

## 1. กติกาการฟื้นตัว เซฟ และพารามิเตอร์ปรับสมดุล

- **ไอเท็มใหม่ (1 ชนิด)**: `wetland_pollen` (`Wetland pollen`, `max_stack: 4`, อยู่ใน `data/definitions/content_1b.json`)
- **สูตรคราฟต์ใหม่ (1 สูตร)**: `craft_pollen_ration` ที่สถานี **Cargo Locker บนยาน** (กด **`C`**) — ใช้ `1 wetland_pollen` → ได้ `1 trail_ration` (กด **`R`** เพื่อกิน ฟื้น `Food +35.0` และ `H₂O +45.0` ตาม `tuning_1b.json`)
- **กติกาเวลาฟื้นตัว**:
  - ฝักเกสรบนฝั่งบึงมี 4 จุดถาวร: `wetland_pod_nw`, `wetland_pod_se`, `wetland_pod_sw`, `wetland_pod_ne`
  - ผีเสื้อกินน้ำหวานสำเร็จ → เปลี่ยนฝักคู่กันจาก `dormant` → `ready` (แวะซ้ำไม่สะสมรางวัล)
  - กด `E` เก็บเกสร → เปลี่ยนเป็น `recovering` ด้วยเวลา `18000 ms` (18 วินาที)
  - เวลาฟื้นตัวและนาฬิกาอากาศ (`weather_ms`, รอบ 24 วินาที = `calm` 14s + `spore_breeze` 10s) **เดินต่อระหว่างเล่นบน `forest_planet` แม้ข้าม chunk** และ **หยุดเมื่ออยู่ดาวอื่น (`spore_moon`) หรือเมื่อปิดเกม**
- **โครงสร้าง SaveV3 (`ecosystem` block)**:
  ```json
  "ecosystem": {
    "pods": {
      "wetland_pod_ne": { "status": "dormant", "recover_ms": 0 },
      "wetland_pod_nw": { "status": "recovering", "recover_ms": 17900 },
      "wetland_pod_se": { "status": "dormant", "recover_ms": 0 },
      "wetland_pod_sw": { "status": "dormant", "recover_ms": 0 }
    },
    "weather_ms": 233,
    "hint_seen": true
  }
  ```
  - ตัวเลขเวลาเป็นจำนวนเต็มมิลลิวินาทีเท่านั้น (loader ปฏิเสธทศนิยมและคีย์แปลกปลอม)
  - โหลด SaveV3 จากก่อน Phase 4E (เช่น `tests/fixtures/saves/save_v3_rover_quarry.json`) ได้ด้วยค่าเริ่มต้นสะอาด

- **พารามิเตอร์ที่ปรับได้ (`data/definitions/tuning_1b.json` → `"ecosystem"`)**:
  - `pod_recover_ms` (`18000`), `weather_calm_ms` (`14000`), `weather_breeze_ms` (`10000`)
  - `pollen_food` (`35.0`), `pollen_water` (`45.0`)
  - `guardian_warn_radius_m` (`4.8`), `guardian_release_radius_m` (`5.5`), `guardian_attack_radius_m` (`3.5`), `guardian_warn_s` (`0.9`), `guardian_cooldown_s` (`1.6`), `guardian_damage` (`1`)

---

## 2. คำสั่งทดสอบและผลที่รันจริง

| ชุดทดสอบ | คำสั่งรัน | ผลลัพธ์ |
|---|---|---|
| **Headless Main Suite** | `godot --headless --path . -s res://tests/run_tests.gd` | **1393 / 1393 PASS** (0 FAIL) |
| **Phase 4E Living Ecosystem QA** | `godot --headless --path . -s res://tests/qa/test_phase4e_qa.gd` | **35 / 35 PASS** (0 FAIL) |
| **Wetland Ecology Baseline** | `godot --headless --path . -s res://tests/qa/test_wetland_ecology.gd` | **6 / 6 PASS** (0 FAIL) |
| **Phase 4D QA** | `godot --headless --path . -s res://tests/qa/test_phase4d_qa.gd` | **44 / 44 PASS** (0 FAIL) |
| **Visual Overhaul QA** | `godot --headless --path . -s res://tests/qa/test_overhaul_qa.gd` | **31 / 31 PASS** (0 FAIL) |
| **Feedback Ridge QA** | `godot --headless --path . -s res://tests/qa/feedback_ridge.gd` | **11 / 11 PASS** (0 FAIL) |
| **Traverse Lab** | `godot --headless --path . -s res://experiments/phase_3_traverse/test_traverse.gd` | **21 / 21 PASS** (0 FAIL) |
| **Web Boot** | `node tests/web/web_boot.mjs http://127.0.0.1:8767/index.html?noenemy out` | **4 / 4 PASS** (0 console errors) |
| **Web Save QA 1B** | `node tests/web/save_qa_1b.mjs http://127.0.0.1:8767/index.html?noenemy out` | **4 / 4 PASS** |
| **Web Phase 4E Loop & SaveV3** | `node tests/web/web_playthrough_4e.mjs http://127.0.0.1:8767/index.html?noenemy out` | **6 / 6 PASS** (0 console errors) |

- ค่า Food / H₂O ที่ตรวจจริงในลูปเกมเพลย์ (`test_phase4e_qa.gd`):
  - เก็บเกสร (`wetland_pollen` 0 → 1) → คราฟต์ที่ Cargo Locker `[C]` (`wetland_pollen` 1 → 0, `trail_ration` 0 → 1) → กินเสบียง (`Food 50.0 → 85.0`, `H₂O 40.0 → 85.0`) → กด `K` เซฟและ `L` โหลด คงยอดครบถ้วน

---

## 3. ผลวัดประสิทธิภาพบน GPU จริง

- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU`
- **Renderer**: OpenGL 3.3.0 (`gl_compatibility`), `VSYNC_MODE = 1` (144 Hz)

| ความละเอียด | ฐาน Phase 4D (เฉลี่ย 5 โซน) | Phase 4E บึงขณะฝูงทำงาน (`spore_breeze`) | Phase 4E ข้ามรอยต่อ 3 โซน (`RootForest → Wetlands → CrystalHighlands`) |
|---|---|---|---|
| **1280×720** | 144.0 FPS (`6.94 ms`) | **144.1 FPS** (`avg 6.94 ms`, `max slow 8.56 ms`) | `avg 6.92 ms`, `max slow 8.23 ms` |
| **1920×1080** | 143.9 FPS (`6.95 ms`) | **144.1 FPS** (`avg 6.94 ms`, `max slow 8.56 ms`) | `avg 6.94 ms`, `max slow 8.04 ms` |

---

## 4. หลักฐานภาพจากกล้อง F5 จริง

บันทึกอยู่ใน `C:\Users\uiu82\.gemini\antigravity\brain\be953ed3-3c5d-4067-8914-2491b26ff3ed\phase4e_media\`:
- **คู่ที่ 1 (ฝักปิด vs ฝักเปิดเรืองแสง ปิดไฟฉาย)**: `pair1_pod_closed.png` / `pair1_pod_ready.png`
- **คู่ที่ 2 (บึงช่วงสงบ vs ช่วงลมพัดสปอร์)**: `pair2_wetland_calm.png` / `pair2_wetland_breeze.png`
- **คู่ที่ 3 (Crystal Guardian สงบ vs เตือนถิ่น)**: `pair3_guardian_calm.png` / `pair3_guardian_warn.png`
- **ลำดับเฟรมลูปเก็บเกสร (มีเวลาจริง)**: `seq01_moth_at_lily.png` (`3.27s`) → `seq02_pod_pollinated.png` (`3.54s`) → `seq03_prompt_harvest_e.png` (`3.73s`) → `seq04_harvested_bag_plus1.png` (`3.93s`)
