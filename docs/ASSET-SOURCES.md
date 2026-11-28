# แหล่งที่มาของ Asset · Phase 1A

## ที่มา

| ไฟล์ใน repo | ที่มา | ใช้ในเกม |
|---|---|---|
| `assets/frames/**/*.png` (32 ไฟล์) | `STARLiT-Phase-1A-Claude-Start-Pack.zip` → `assets/frames/` (ตัด/ปรับ alpha/จัดจุดยืนแล้วจาก source sheets ที่สร้างด้วย ImageGen) | ใช่ ทุกไฟล์ผ่าน manifest |
| `assets/asset_manifest.json` | แพ็กเดียวกัน → `asset_manifest.json` (ไม่แก้ไข) | ใช่ อ่าน runtime โดย `SpriteManifest` |
| `docs/phase-1a-pack/references/*.png` | แพ็กเดียวกัน → `references/` | ไม่ (ภาพอ้างอิงเลย์เอาต์/แสง/โลโก้) |
| `docs/phase-1a-pack/*.md` | README, ASSET-GUIDE-TH, CLAUDE-PROMPT-TH ของแพ็ก | เอกสาร |
| ฉาก พื้น ทางลาด กำแพง | สร้างจาก primitive ใน Godot (BoxMesh, PrismMesh, ConvexPolygonShape3D) | ใช่ |
| `icon.svg` | วาดใหม่ใน repo (ดาวมิ้นต์บนพื้นกรมท่า) placeholder | ไอคอนโปรเจกต์ |

ไม่ได้ commit `assets/source-sheets/` และ `previews/` จากแพ็ก เพราะเกมไม่ได้ใช้ (ยังอยู่ใน ZIP ต้นฉบับ)

## Import settings

PNG ทุกไฟล์ใน `assets/frames` ใช้ Lossless, **mipmaps เปิด**, `detect_3d/compress_to = disabled` (ไม่ให้ Godot แปลงเป็น VRAM compressed เมื่อใช้ใน 3D) เพื่อรักษา alpha ขอบตัวละคร ค่าอยู่ในไฟล์ `.import` ข้างภาพ

## ลำดับเฟรมที่ใช้ (ตาม manifest ไม่สลับ)

| Animation (SpriteFrames) | เฟรม | ms |
|---|---|---|
| player `idle` (loop) | idle_01 → idle_02 | 560, 560 |
| player `walk` (loop) | walk_01 → 02 → 03 → 04 | 110 ×4 |
| player `dash` | dash_01 → dash_02 → dash_03 | 45, 80, 55 (รวม 0.18 s = เวลา Dash) |
| player `shoot` | shoot_01 → 02 → 03 | 55, 60, 90 |
| player `hit` | hit_01 → 02 → 03 | 65, 75, 85 |
| enemy `idle`/`windup`/`lunge`/`hit`/`down` | ท่าเดียวค้างตามเวลา | 500 / 340 / 140 / 130 / 300 |
| enemy `walk` (loop) | walk_01 → 02 → 03 → 02 | 130 ×4 |
| fx `muzzle` / `impact` / `dash` | _01 → _02 | 40,50 / 45,70 / 45,75 |
| HUD reticle | reticle_clear / reticle_blocked | — |

`dash_alt` โหลดได้แต่ปิดไว้ (`PlayerVisual.use_dash_alt = false`) เปิดเพื่อแทนเฟรมกลางของ Dash ได้

## เฟรมที่ควรเกลา (ตรวจแล้ว ยังใช้ตามลำดับเดิม)

ตรวจทุกเฟรมแล้ว: ขนาด 256×256 RGBA, เท้าแตะเส้น y=232 ตรงกันทุกเฟรมของตัวละครและแมลง (alpha bbox ล่างสุด = 232) จึงไม่มีการกระโดดจาก pivot ผิด จุดที่พบ:

| เฟรม | สิ่งที่พบ | ผลในเกม | ข้อเสนอ |
|---|---|---|---|
| `player/hit_02`, `player/hit_03` | หมวก/ลำตัวหันไปทาง **ซ้ายจอ** ขณะที่ base facing ของชุดนี้คือขวาจอ (idle/walk/shoot/dash หันขวา) | ตอนโดนตี ตัวละครดูเหมือนหันกลับข้างชั่วครู่ 0.16 s | วาด hit_02/03 ให้หันขวาเหมือนชุดหลัก หรือใช้ hit_01 ค้างแทนชั่วคราว |
| `player/hit_01` | มือซ้ายกำหมัดชูขึ้น สแกนเนอร์ย้ายไปถือแนบอก | อ่านได้ว่าสะดุ้ง ไม่กระทบเกมเพลย์ | คงไว้ได้ |
| `player/shoot_*`, `dash_*`, `hit_*` เทียบกับ `idle/walk` | หมวกและลำตัวในเฟรมแอ็กชันวาดใหญ่กว่าชุด idle/walk ราว 15–25% (สูงรวมใกล้กัน 177–198 px แต่กว้าง 143–160 px เทียบ 106–110 px) | ตัวละครดู "พองขึ้น" ตอนยิง/Dash | ปรับสเกลชุดแอ็กชันให้หัวเท่ากับ idle ก่อนผลิตทิศหลัง/ทิศอื่น |
| ทุกเฟรมนักสำรวจ | มุม 3/4 ฝั่งเดียว | ใช้ flip ซ้าย-ขวาตามฝั่งเมาส์ + dead zone; เล็งขึ้น/ลงจอยังใช้ภาพหันข้าง | เพิ่มชุดหันหลัง/หันหน้าในรอบถัดไป |

### Phase 1B standalone cutouts

Replaced `set/canopy_tree`, `set/pond_edge`, `set/glow_mushrooms`, and
`forest/fern` with single-object ImageGen renders. Each is prepared as a
512×512 RGBA texture using the existing ground pivot at (256, 452); all
four borders have a transparent margin. Collision is defined by scene
geometry independently of the texture.
