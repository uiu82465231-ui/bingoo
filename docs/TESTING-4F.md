# STARLiT — Phase 4F Testing & Performance Benchmark (`docs/TESTING-4F.md`)

- **Engine**: Godot `4.7.2-stable`, `gl_compatibility`, Jolt physics
- **Working Tree**: `C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`
- **Branch / Base SHA**: `fix/starlit-night-rover-qa` @ `4fd0784` (+ local uncommitted Phase 4D/4E/4F changes)
- **Web Build**: `build/web/index.html` (kept out of Git with `build/.gdignore`)
- **Web Browser**: Microsoft Edge (`msedge.exe`, Playwright isolated context)

---

## 1. ระบบที่เพิ่มใน Phase 4F และพารามิเตอร์ปรับสมดุล (`tuning_1b.json → "underwater"`)

- **ปุ่มควบคุม**: เพิ่ม `"dive": [KEY_V]` ใน `scripts/core/input_setup.gd` (ไม่มี conflict กับ InputMap เดิม) — กด **`V`** ในสระ Bioluminescent Wetlands เพื่อดำน้ำเข้า **Shallow Glow Reef** และกด **`V`** อีกครั้งเพื่อขึ้นสู่ผิวน้ำ, กด **`Space`** ค้างใต้น้ำเพื่อเร่งความเร็ว (ใช้ออกซิเจน `×1.8`), กด **`E`** เก็บทรัพยากร/ตรวจสัญญาณ, กด **`F`** เปิดไฟฉาย
- **ออกซิเจนและแรงดัน**:
  - `base_oxygen = 100.0`, `oxygen_drain_per_s = 1.0`, `sprint_drain_mul = 1.8`, `surface_regen_per_s = 25.0`
  - `low_o2_fraction = 0.25` (เตือนสีแดงต่ำกว่า 25%), หมดออกซิเจนลด HP 1 ทุก `2.0s`
  - `base_safe_depth_m = 12.0m`, `rebreather_safe_depth_m = 26.0m`, `suit_safe_depth_m = 45.0m` (เกินความลึกปลอดภัยเตือน `PRESSURE!` และลด HP 1 ทุก `2.0s`)
- **อุปกรณ์ดำน้ำ 5 ประเภท** (คราฟต์ด้วย **`C`** ที่ **Ship Cargo Locker** และติดตั้งอัตโนมัติใน `state.uw.equipment`):
  1. `basic_rebreather` (`2 ore_cyan + 1 wetland_pollen`): O₂ `+50` (150), ความลึกปลอดภัย `26m`
  2. `advanced_oxygen_tank` (`2 aqua_crystal + 1 battery`): O₂ `+80` (สูงสุด 230)
  3. `pressure_suit` (`2 pressure_shell + 2 deepwater_fiber`): ความลึกปลอดภัย `45m` (ลง Crystal Abyss ได้ปลอดภัย)
  4. `underwater_mining_tool` (`2 aqua_crystal + 1 luminescent_pearl`): ปลดล็อกเก็บ `pressure_shell` และ `ancient_alloy`
  5. `aquatic_pet_gear` (`1 luminescent_pearl + 1 battery`): ให้ **Lumen** ตามลงใต้น้ำและช่วยส่องแสงได้ (ส่วน **Emberling** เป็นสัตว์ธาตุไฟจะรอบนยานอัตโนมัติ)
- **ทรัพยากรใต้น้ำ 5 ชนิด** (ฟื้นตัวทุก `25000 ms` ข้าม chunk บนดาวป่า, หยุดบนดาวอื่น):
  - `aqua_crystal` (Zone A), `deepwater_fiber` (Zone A), `luminescent_pearl` (Zone B), `pressure_shell` (Zone B, ต้องใช้ `underwater_mining_tool`), `ancient_alloy` (Zone C, ต้องใช้ `underwater_mining_tool`)
- **SaveV3 (`"underwater"` block)**: บันทึก `diving`, `oxygen`, `depth_m`, `equipment` (5 ช่อง), `nodes` (charges + whole-ms `recover_ms`), `discovered_zones`, `entrance_found`, `first_dive_done`, `signal_found`, `returned_with_loot` และโหลด SaveV3 เก่าจากก่อน Phase 4F ได้สะอาด

---

## 2. ผลการทดสอบอัตโนมัติ (Headless & Web QA)

| ชุดทดสอบ | คำสั่งรัน | ผลลัพธ์ |
|---|---|---|
| **Headless Main Suite** | `godot --headless --path . -s res://tests/run_tests.gd` | **1393 / 1393 PASS** |
| **Phase 4F Underwater QA** | `godot --headless --path . -s res://tests/qa/test_phase4f_qa.gd` | **37 / 37 PASS** |
| **Phase 4E Living Ecosystem QA** | `godot --headless --path . -s res://tests/qa/test_phase4e_qa.gd` | **35 / 35 PASS** |
| **Wetland Ecology Baseline** | `godot --headless --path . -s res://tests/qa/test_wetland_ecology.gd` | **6 / 6 PASS** |
| **Phase 4D QA** | `godot --headless --path . -s res://tests/qa/test_phase4d_qa.gd` | **44 / 44 PASS** |
| **Visual Overhaul QA** | `godot --headless --path . -s res://tests/qa/test_overhaul_qa.gd` | **31 / 31 PASS** |
| **Feedback Ridge QA** | `godot --headless --path . -s res://tests/qa/feedback_ridge.gd` | **11 / 11 PASS** |
| **Traverse Lab** | `godot --headless --path . -s res://experiments/phase_3_traverse/test_traverse.gd` | **21 / 21 PASS** |
| **Web Boot** | `node tests/web/web_boot.mjs http://127.0.0.1:8768/index.html?noenemy out` | **4 / 4 PASS** (0 console errors) |
| **Web Save QA 1B** | `node tests/web/save_qa_1b.mjs http://127.0.0.1:8768/index.html?noenemy out` | **4 / 4 PASS** |
| **Web Phase 4E** | `node tests/web/web_playthrough_4e.mjs http://127.0.0.1:8768/index.html?noenemy out` | **6 / 6 PASS** (0 console errors) |
| **Web Phase 4F** | `node tests/web/web_playthrough_4f.mjs http://127.0.0.1:8768/index.html?noenemy out` | **6 / 6 PASS** (0 console errors) |

---

## 3. ผลวัดประสิทธิภาพบน GPU จริง (RTX 3050 — VSync ON & VSync OFF)

- **GPU**: `NVIDIA GeForce RTX 3050 6GB Laptop GPU` (`OpenGL 3.3.0 Compatibility`), เปิดไฟฉายใต้น้ำ + สัตว์น้ำทำงานพร้อมกัน 8 ตัว + โหลด 4 chunks พร้อมกัน

| โหมด / ความละเอียด | FPS เฉลี่ย | Frame Time เฉลี่ย | 1% Low FPS | Frame Time สูงสุด | Active Creatures | Loaded Chunks | Static RAM |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Phase 4E Baseline (VSync ON 720p)** | 144.1 | 6.94 ms | — | 8.56 ms | 3 | 3 | — |
| **Phase 4F VSync ON — 1280×720** | **145.5** | **6.87 ms** | **81.5** | 12.33 ms | 8 | 4 | 99.4 MB |
| **Phase 4F VSync ON — 1920×1080** | **144.5** | **6.92 ms** | **85.6** | 11.77 ms | 8 | 4 | 101.2 MB |
| **Phase 4F VSync OFF — 1280×720** | **267.0** | **3.75 ms** | **128.4** | 8.71 ms | 8 | 4 | 99.3 MB |
| **Phase 4F VSync OFF — 1920×1080** | **205.1** | **4.88 ms** | **106.5** | 10.18 ms | 8 | 4 | 101.0 MB |

---

## 4. บั๊กที่พบและแก้ไขระหว่างพัฒนา Phase 4F
1. **`RouteLine` ซ้อนทับ `DivePanel` ขณะดำน้ำ**: ตรวจพบจากการดูภาพสกรีนช็อตจริง (`02_shallow_glow_reef.png`) จึงแก้ใน `scripts/world/forest_route_controller.gd` (`hud_line.visible = show and on_forest() and not host.state.uw.diving`) เพื่อซ่อนข้อความซ้ำขณะดำน้ำโดยไม่กระทบชุดทดสอบ River Glade
2. **Global class cache สำหรับ `UnderwaterState`**: รัน `--editor --import` ก่อน `build_forest_landing.gd` เพื่อลงทะเบียน `class_name UnderwaterState` ให้ครบทุกสคริปต์และ `SaveService`
