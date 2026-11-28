# STARLiT · Phase 1A greybox

ห้องทดสอบการควบคุมและการต่อสู้เบื้องต้นของ STARLiT: เดิน WASD อิงกล้อง, Dash พร้อม cooldown, เล็ง 360° ด้วย ray จากกล้องที่ใช้ได้ทั้งพื้นล่าง ทางลาดและพื้นบน, ยิงแบบ hitscan ที่ถูกกำแพงบังได้จริง, ไฟฉาย SpotLight3D พร้อมเงา และเป้าฝึกแมลงที่มี state ครบ

| รายการ | ค่า |
|---|---|
| Engine | **Godot 4.7.2-stable (official)** · GDScript · ไม่มี dependency/addon เพิ่ม |
| Renderer | Compatibility (`gl_compatibility`) ทั้ง desktop และ mobile |
| Physics | Jolt Physics (built-in), 60 ticks/s, physics interpolation เปิด |
| ฉากหลัก | `res://scenes/prototype/greybox_1a.tscn` (กด F5 / Run Project) |
| หน่วย | แกน Y ขึ้น, พื้น XZ, 1 unit = 1 m |

## เปิดเกม

1. ติดตั้ง Godot 4.7.x (รุ่นที่ใช้ทดสอบ: 4.7.2-stable) แล้ว Import โฟลเดอร์นี้ (`project.godot`)
2. ครั้งแรกให้รอ import PNG ให้เสร็จ หรือรัน `godot --headless --path . --editor --import`
3. กด **F5** (Run Project)

### ปุ่ม

| ปุ่ม | ผล |
|---|---|
| W A S D / ลูกศร | เดินอิงทิศกล้อง (แนวทแยงเร็วเท่าแนวตรง) |
| Shift | Dash ไปทิศเดิน ถ้าไม่กดทิศใช้ทิศเล็งล่าสุด (0.18 s, cooldown 0.65 s นับจากจบ Dash) |
| เมาส์ | เล็ง 360° · reticle เขียว = ทางโล่ง, แดง = มีสิ่งบังก่อนถึงเป้า |
| คลิกซ้าย (กดค้างได้) | ยิง ห่างกันอย่างน้อย 0.24 s |
| F | เปิด/ปิดไฟฉาย |
| R | รีเซ็ตชุดทดสอบ คืน HP ผู้เล่นและแมลง ตำแหน่งกลับจุดเริ่ม |
| T / 1–4 | ย้ายเป้าฝึก: 1 `upper` พื้นบน · 2 `behind_wall` หลังผนัง · 3 `open` ลานโล่ง · 4 `ramp` เดินขึ้นลงลาด |
| P | หยุด/เดิน AI ของแมลง |

ปุ่มผูกด้วย physical key จึงใช้ได้แม้เปิดแป้นภาษาไทยอยู่ ตั้งไว้ใน `scripts/core/input_setup.gd` หากเพิ่ม action ชื่อเดียวกันใน Project Settings > Input Map ระบบจะใช้ค่าจาก Project Settings แทน

## เลย์เอาต์ฉาก

| องค์ประกอบ | ค่า |
|---|---|
| ลานล่าง | 24 × 18 m ที่ Y=0, กริด 1 m แบบ world-space shader |
| พื้นบน | 8 × 5 m สูง 2 m ติดผนังเหนือ (x −3…5, z −9…−4) |
| ทางลาด | กว้าง 4 m ระยะพื้น 6 m (z 2 → −4) ชนแบบ ConvexPolygonShape3D ผิวต่อเนื่อง (~18.4°) |
| กำแพงทดสอบ | 4 × 2.2 × 0.5 m ที่ (−5, −1) ซ้ายของทางลาด เดินอ้อมได้ทั้งสองฝั่ง |
| โซนมืด | x 6…12 ฝั่งขวา: แผ่นบังแดดแบบ shadow-only ทำให้เหลือแค่ ambient, ไฟฉายเห็นผลชัด |
| จุดเกิด | (−3, 0, 3) พื้นล่าง ห่างเชิงลาด 4.1 m เห็นทางขึ้นลาด และเห็นแมลงบนพื้นบนทั้งตัวตอนเปิดเกมที่ 1280×720 |

Collision layers: 1 `world`, 2 `player`, 3 `enemy` (mask ยิง/เล็ง = world + enemy, exclude ตัวผู้ยิง)

## โครงสร้าง

```text
project.godot, export_presets.cfg (Web single-thread, Windows Desktop)
scenes/prototype/greybox_1a.tscn   ฉากหลัก (Level, Markers/EnemyFixtures, Player, Enemy, CameraRig, HUD)
scenes/actors/player.tscn          CharacterBody3D + CollisionShape3D + AimPivot/{MuzzleSocket, FlashlightSocket/{Flashlight, Beam}} + Visual
scenes/actors/prototype_enemy.tscn CharacterBody3D + Cylinder collider + Visual
scenes/ui/hud.tscn                 CanvasLayer: HP, Dash, ไฟฉาย, fixture, ผลยิง, reticle
scripts/player/   player_controller, player_visual, movement_math, dash_controller, aim_resolver, shot_resolver
scripts/enemy/    prototype_enemy (Idle/Walk/Windup/Lunge/Hit/Down)
scripts/world/    greybox_1a (fixtures, reset, dark zone), camera_rig (ortho 45°)
scripts/data/     sprite_manifest (อ่าน asset_manifest.json → SpriteFrames)
assets/frames/    PNG 32 ไฟล์จาก Start Pack · assets/asset_manifest.json
assets/materials/ greybox_grid.gdshader, flashlight_beam.gdshader
tests/            run_tests.gd (headless), unit/, integration/, fixtures/, visual/capture.gd, web/web_smoke.mjs
docs/             แพ็กต้นฉบับ 1A, Claude Code Kit, TESTING-1A.md, ASSET-SOURCES.md
```

หลักการที่ใช้

- **เกมเพลย์ตัดสินจาก state จริง** ไม่ใช่จากเฟรมภาพ: Dash/ยิง/hit stun ใช้ physics delta; การโดนคำนวณจาก ray/ระยะกับ collider 3D
- **เล็ง**: ray จากกล้องผ่านเมาส์ชนพื้นจริง (พื้นล่าง/ลาด/พื้นบน/กำแพง/ศัตรู) ถ้าชนพื้น จุดเล็งยกขึ้น 0.9 m เหนือผิว (ระดับอก) ถ้าไม่ชนอะไรใช้ระนาบที่ความสูงผู้เล่น ถ้ายังไม่ได้ให้คงทิศเดิม
- **ยิง**: ray จาก `MuzzleSocket` ผ่านจุดเล็งยาว 30 m, collider แรกคือผลจริง มี guard ray จากกลางตัวถึงปากกระบอกกันยิงทะลุกำแพงตอนยืนชิด
- **กล้อง** (`CameraRig`) กับ **การเล็ง** (`AimResolver`) แยกกัน: กล้องตามตำแหน่ง interpolated รวมความสูงแบบ smooth; การเล็งใช้ transform กล้องปัจจุบันเท่านั้น
- **ภาพ**: AnimatedSprite3D แบบ Y-billboard (ยืนตรง ไม่จมกำแพงด้านหลัง) ยืดแกนตั้ง 1/cos(45°) ให้สัดส่วนตรงภายใต้กล้อง ortho, pixel_size 0.009 (ตัวสูง ~1.7 m), offset จาก pivot ใน manifest ([128,232] → (0,104)), flip ตามฝั่งเมาส์บนจอมี dead zone 0.12, ลำดับ Hit > Dash > Shoot > Walk > Idle ผ่าน `PlayerVisual` ตัวเดียว
- **เวลาเฟรม**: ทุกแอนิเมชัน 10 FPS, duration ต่อเฟรม = `duration_ms / 100` ตาม manifest

## ทดสอบ

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd        # exit 0 = ผ่านทั้งหมด
```

Export (ต้องติดตั้ง export templates 4.7.2 ก่อน)

```bash
mkdir -p build/web build/windows && touch build/.gdignore   # กัน Godot import ไฟล์ใน build/
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server --directory build/web 8000                   # เปิด http://localhost:8000
godot --headless --path . --export-release "Windows Desktop" build/windows/STARLiT-1A.exe
```

ภาพจริงจาก renderer (ต้องมีจอหรือ Xvfb): `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture.gd`

ผลทดสอบล่าสุด รายการทดสอบด้วยมือ และสิ่งที่ยังต้องตรวจบน Windows/GPU จริง อยู่ใน [docs/TESTING-1A.md](docs/TESTING-1A.md) ส่วนแหล่งที่มาของภาพและเฟรมที่ควรเกลาอยู่ใน [docs/ASSET-SOURCES.md](docs/ASSET-SOURCES.md)

## ขอบเขต

เฟส 1A คือห้องฝึก ตัวละคร เป้าฝึก และการต่อสู้ขั้นต้นเท่านั้น ยาน สัตว์ Follow/Work คลังแร่ Beacon และ SaveV1 อยู่ในเฟส 1B ตาม [docs/STARLiT-Claude-Code-Kit-TH.md](docs/STARLiT-Claude-Code-Kit-TH.md)
