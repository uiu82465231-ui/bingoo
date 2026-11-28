# แหล่งที่มาของ Asset · Phase 1B

## ที่มาและที่วาง

| ไฟล์ใน repo | ที่มา | ใช้ในเกม |
|---|---|---|
| `assets/phase_1b/asset_manifest_1b.json` | `STARLiT-Phase-1B-Claude-Start-Pack.zip` → `asset_manifest_1b.json` (ไม่แก้ไข) | ใช่ อ่านด้วย `SpriteManifest.load_phase_1b()` |
| `assets/phase_1b/assets/frames/**` (42 PNG) | แพ็กเดียวกัน → `assets/frames/` | ใช่ ทุกไฟล์ (ตารางด้านล่าง) |
| `docs/phase-1b-pack/reference-frames/*.png` (6 ไฟล์) | `ship/hull`, `ship/roof`, `ship/deck`, `ship/ramp`, `forest/forest_soil`, `set/pond_water` | ไม่ ใช้อ้างอิงทรง/วัสดุเท่านั้น ตามคู่มือแพ็ก (พื้น หลังคา ทางลาด และน้ำ สร้างเป็น mesh/shader ใน Godot) |
| `docs/phase-1b-pack/*.md`, `references/*.png` | README, CLAUDE-PROMPT-TH, ASSET-GUIDE-TH, PLAYTEST-TH, ภาพคอนเซปต์ป่าและโลโก้ | เอกสาร |
| `data/definitions/content_1b.json` | เขียนใหม่ตาม `content.schema.json` ของ Claude Code Kit | ใช่ |
| `data/schemas/content.schema.json` | คัดจาก `docs/STARLiT-Claude-Code-Kit-TH.md` | ตรวจ content ภายนอกเกม |

Manifest ใช้ path แบบ `assets/frames/...` จึงวางไฟล์ที่ `assets/phase_1b/assets/frames/...` และ loader ต่อ root `res://assets/phase_1b/` ให้ path ตรงกับ manifest เดิมโดยไม่ต้องแก้ไฟล์

## PNG ที่ runtime ใช้จริง (42)

| กลุ่ม | ไฟล์ | ใช้ที่ | pixel_size (≈สูงที่เห็น) |
|---|---|---|---|
| player | mine_01–04, recover_01–02, down_01, revive_01 | ต่อเข้า SpriteFrames ของผู้เล่น 1A (`PlayerVisual.add_animations`) | 0.009 เท่า 1A |
| pet | hover_01–02, follow_01–02, light_01–02, work_01, rest_01 | Lumen (`PetController`) | 0.0055 (~0.8 ม.) |
| ship | battery_station, cargo_locker, clone_bay | สถานีบนยาน | 0.0045 / 0.0037 / 0.0054 |
| ship | stasis_pod | Pod ในสนาม | 0.006 |
| forest | ore_cyan, ore_violet | จุดแร่ | 0.004 |
| forest | beacon | Beacon ในสนาม | 0.0055 |
| forest | fern, fungal_stump, rock, drop_crate | ตกแต่งและ landmark | 0.0031–0.0045 |
| set | canopy_tree, glow_mushrooms, route_lantern, trail_marker, pond_edge | ตกแต่ง/landmark/ขอบบึง | 0.006–0.012 |
| set | shortcut_closed, shortcut_open | ภาพประตูเถาวัลย์ สลับตาม state เดียวกับ collider | 0.0096 (~3 ม.) |
| fx | mining_spark_01–02 | ประกายที่จุดแร่ ณ จังหวะ hit 250 ms | 0.006 |
| fx | recover_ring_01–02 | วงกู้ของที่ Beacon/Pod | 0.008 |
| fx | icon_ore_cyan, icon_ore_violet, icon_battery, icon_beacon | HUD (ตาม item ID ผ่าน `icons` ใน manifest) | — |

ทุก PNG import แบบ Lossless + mipmaps และปิดการแปลง VRAM ใน 3D เหมือน 1A ลำดับเฟรมและ ms ใช้ตาม manifest (10 FPS, duration = ms ÷ 100) collider ทุกชิ้นสร้างจาก shape ใน Godot ไม่ได้มาจากขนาด PNG

## สิ่งที่ตรวจพบในภาพ (ยังใช้ตาม manifest)

| เฟรม | สิ่งที่พบ | ผลในเกม | ข้อเสนอ |
|---|---|---|---|
| `player/mine_*`, `recover_*`, `down_01`, `revive_01` เทียบ 1A idle/walk | หมวกเล็กกว่าราว 20% ชุดสีเทาเข้มกว่า รองเท้าครีม (1A เทา) ขอบหมวกสีส้ม ไม่มีสแกนเนอร์ (ถือพลั่ว) | ตอนขุด/กู้ของ ตัวละครเปลี่ยนสไตล์ชั่วขณะ เท้ายังอยู่แถว 232 ตรงกัน ไม่กระโดด | วาดชุด 1B ใหม่ให้หัวและสีตรง 1A ก่อนเดโมสาธารณะ |
| `player/down_01` | ความสูงภาพ 97 px (นอนราบ) | ถูกต้องตามท่า | — |
| `pet/*` | pivot กลาง [128,128] ทุกเฟรม ขนาดใกล้กัน | ไม่มี jitter เมื่อสลับท่า | — |
| `set/shortcut_closed` / `shortcut_open` | สัดส่วนใกล้กัน (กว้าง 348 / 343 px) | สลับภาพได้ตรงตำแหน่งเดิม | — |
