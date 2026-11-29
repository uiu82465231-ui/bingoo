# การทดสอบ Phase 1B

รันจริงใน Claude Code cloud container (Linux x86_64) วันที่ 28 พ.ย. 2026 · Godot 4.7.2-stable official + export templates 4.7.2 · branch `claude/starlit-phase-1b` ต่อจาก `ba0a5cf` (1A)

## Gate M1 / M2 / M3

| Gate | สิ่งที่ส่งมอบ | หลักฐานที่รันจริง |
|---|---|---|
| **M1** ฉากและเส้นทาง | `forest_landing.tscn` 42×34 m, ยานเดินเข้าได้ (พื้นยก 0.45 m + ทางลาด collider ต่อเนื่อง), หลังคาซ่อน/แสดงตามตำแหน่ง, ทางแยก (0,5), ทางลัดมืด x −8…−5 + ประตูเถาวัลย์ (−6.5, −1), ทางอ้อมรอบบึง x 16…19.5 + หนาม 3 กอ, ลานแร่ม่วง (0, −10), บึง+สันหินเป็นขอบชน, HUD 1280×720 และ 960×540 | integration: เปิดฉาก, เดินเข้าออกยาน 3 รอบ, teleport/respawn/load ใน-นอกยาน, ป้ายสถานีอยู่ในจอที่ spawn · ภาพ `docs/screenshots/1b_*` |
| **M2** ลูปสองเที่ยว | Follow/Work ที่ Pet pad บนยานเท่านั้น, ทางลัดเปิดด้วยแสง Lumen เฉพาะ Follow, Work ผลิตแบต 8 s/18 s/เพดาน 3 หยุดและต่อเวลา, ไฟฉายกินแบต, หนามแพ้ไฟฉาย, ขุด E hit 250 ms ครั้งเดียว, คราฟต์ 2 cyan → 1 cell, กระเป๋า/คลังแยก, เที่ยวสำเร็จเมื่อฝากแร่ม่วง | integration เดินจริงทั้งสองเที่ยว (Follow→shortcut, Work→detour) + Web playthrough ด้วยคีย์บอร์ด/เมาส์จริง |
| **M3** Standard + เซฟ | ตาย → Clone Bay + เครื่องมือ, Beacon ชั้นเดิม (จุดปลอดภัยล่าสุด), Pod สำหรับสัตว์ที่ Follow, Beacon เดียว/ตายซ้ำคงของ, กระเป๋าเต็มเก็บบางส่วน, SaveV1 atomic + ตรวจ version/ID/จำนวน/ข้ามฟิลด์, ไฟล์เสียไม่ถูกแก้ | unit + integration + Web reload หลังยืนยัน K บน origin เดิม |

## 1. Headless — ผ่าน 367/367

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd     # PASSED 367 FAILED 0, exit 0
```

| Suite | ผ่าน | ครอบคลุม |
|---|---|---|
| 1A: movement_math, dash_controller, sprite_manifest, visual_state, greybox_scene | **168/168** (เท่าเดิมก่อน 1B) | regression ของ 1A ทั้งหมด รวม boot framing |
| `test_1b_rules` | 82/82 | content ตาม Kit schema, inventory atomic/ไม่ติดลบ, สถานี 8 s/18 s/เพดาน 3/หยุด-ต่อ, MiningAction hit ครั้งเดียว/ยกเลิกก่อน hit, บทบาทเฉพาะยาน/ทีละบทบาท, Work ปิดทางลัด, สองเที่ยว, คราฟต์, ไฟฉาย/เซลล์, ตาย→Beacon/Pod, ตายซ้ำ, กระเป๋าเต็ม, Pod ครั้งเดียว, สัตว์ Work ไม่ถูกกระทบ, manifest 1B 42 PNG + reference-only 6 ไฟล์ |
| `test_save_v1` | 26/26 | round trip ไม่สูญ, atomic (.tmp หาย, .bak), โหลดซ้ำไม่เพิ่มของ, JSON เสีย → CORRUPT, save_version 2 → UNSUPPORTED, ID/จำนวนติดลบ/สถานะขัดกัน → INVALID, ไฟล์และ state ไม่เปลี่ยนเมื่อปฏิเสธ, fixture ใน `tests/fixtures/saves/` |
| `test_forest_landing` | 91/91 | เปิดฉาก, หลังคา, Pet pad สลับบทบาท, interaction ต้องหัน/ชั้นเดียว/คันโยกฝั่งออก, ขุดครั้งเดียว+ยกเลิก (ขยับ/โดนตี), คราฟต์, ผลิตแบต+LED, **เดินจริงสองเที่ยว** (Follow ผ่านทางลัด / Work ประตูปิด→ทางอ้อม หนามไม่ทำดาเมจเมื่อส่อง → คันโยกกลับ), ตาย→Clone Bay/Beacon/Pod, ตายซ้ำ, กระเป๋าเต็ม, Pod, เซฟ/โหลดในยานและสนาม, เปิดฉากด้วยไฟล์เสีย/รุ่นใหม่ → ล็อกเซฟ ไม่แก้ไฟล์ F9 ย้ายเป็น `.rejected` |

เทสต์ใช้ `user://test_saves/` เท่านั้น ไม่แตะเซฟผู้เล่น `user://starlit_1b_save.json`

## 2. ภาพจาก renderer (Xvfb + Mesa llvmpipe, OpenGL Compatibility)

`xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_1b.gd` → `docs/screenshots/1b_01…07` (ในยานหลังคาซ่อน, ลานลงจอดหลังคาแสดง, ทางแยก, ทางลัด+Lumen, หนามโดนไฟฉาย, ลานแร่ม่วง, สถานี Work)

## 3. Web release (single-thread) — ผ่าน 31/31

รัน `tests/web/web_playthrough_1b.mjs` ที่ commit `4e74e0a` บน Chromium 156 (SwiftShader, device scale factor 0.375) ด้วยคีย์บอร์ดและเมาส์ หลังฝากแร่แต่ละเที่ยว เดินไปจุดอื่นในยานแล้วกด K เมื่อเกมแสดง “Game saved” เทสต์ reload หน้าเดิมทันที

| เซฟ | เที่ยวที่โหลด | แร่ม่วงในคลัง | Lumen | จุดที่โหลด (x, y, z) |
|---|---|---:|---|---|
| A | 1 · Follow ผ่านทางลัด | 1 | following | (0.40, 0.45, 15.43) |
| B | 2 · เพิ่ม Work ผ่านทางอ้อม | 2 | working | (-0.88, 0.45, 14.90) |

หลัง reload เที่ยว B เล่นต่อจนตาย กลับ Clone Bay กู้ของจาก Beacon และรับ Lumen คืนจาก Pod ได้ครบ ไม่มี console error

## 4. Windows

`godot --headless --path . --export-release "Windows Desktop" build/windows/STARLiT-1B.exe` สำเร็จ ได้ PE32+ x86-64 (embed pck) ~113 MB · **ยังไม่ได้เปิดเล่นบน Windows** (container ไม่มี Windows/Wine) ผล export แยกจากผลเล่นจริง

## 5. เวลา

เป้าหมายออกแบบ 15–20 นาทีต่อเดโม **ยังไม่ได้วัดกับผู้เล่นจริง** เวลาที่วัดได้คือเวลาเกมของบอท/เทสต์ที่เดินเส้นทางตรงไม่หลง (ดูตารางด้านบน) ซึ่งเป็นขอบล่าง ไม่ใช่เวลาผู้เล่น ใช้ `docs/phase-1b-pack/PLAYTEST-TH.md` กับผู้เล่น 5 คนเพื่อวัดจริง

## 6. ทดสอบด้วยมือที่ยังต้องทำ (Windows/GPU/ผู้เล่นจริง)

| # | กรณี | คาดหวัง | ผล |
|---|---|---|---|
| P1 | เปิด F5 บน Windows + GPU | เข้าดาวป่าในยาน ≥ 60 FPS ไม่มี error | ☐ |
| P2 | เดินเข้าออกยาน 10 รอบ, กด K ในยานแล้ว L | หลังคาไม่ค้าง | ☐ |
| P3 | Follow → ทางลัด | Lumen ส่องแสง mint ประตูเปิด อ่านเครื่องหมายได้ | ☐ |
| P4 | Work → ทางอ้อม เปิดไฟตลอด | หนามหดเมื่อส่อง เห็นผลต่างจาก Follow | ☐ |
| P5 | ตายหลังเก็บแร่, ตายซ้ำ, กระเป๋าเต็ม | ข้อความชัด ของไม่เพิ่ม/หาย | ☐ |
| P6 | ปิดเกมกลางสนามแล้วเปิด (Windows) | สถานะเดิม ไม่มีสัตว์ซ้ำ | ☐ |
| P7 | Web บนเบราว์เซอร์ที่มี GPU + reload | ความลื่น เมาส์ เงา และเซฟถาวร | ☐ |
| P8 | แมลง AI เปิด (ไม่ใส่ `?noenemy`) บนทางอ้อม | เตือนก่อนพุ่ง เล่นผ่านได้ | ☐ |
| P9 | Playtest 5 คน (PLAYTEST-TH.md) | 4/5 กลับยานเอง, 3/5 อธิบาย Follow/Work ได้ | ☐ |
