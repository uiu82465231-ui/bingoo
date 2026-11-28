# การทดสอบ Phase 1A

รันจริงใน Claude Code cloud container (Linux x86_64) วันที่ 28 พ.ย. 2026 ด้วย **Godot 4.7.2-stable official** (`godot` = `Godot_v4.7.2-stable_linux.x86_64`) และ export templates 4.7.2

## 1. Headless (อัตโนมัติ) — ผ่าน 168/168

```bash
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd     # PASSED 168 FAILED 0, exit 0, ~27 s
```

Integration test โหลด `greybox_1a.tscn` จริงและรัน physics frame จริง (Jolt, 60 Hz) ไม่มี error/warning ใน log

| ชุด | สิ่งที่ตรวจ |
|---|---|
| `test_movement_math` | normalize แนวทแยง = 1, WASD อิงกล้อง (ทั้ง yaw 0 และกล้องหมุน), flip dead zone, basis ของ VFX |
| `test_dash_controller` | Dash 0.18 s, cooldown 0.65 s หลังจบ, กดรัวไม่ Dash ก่อนเวลา, buffer 0.1 s, ยิงค้าง 1 s = 4 นัด ห่าง ≥ 0.24 s |
| `test_sprite_manifest` | manifest valid, 32 PNG โหลดได้และเป็น 256×256, ลำดับเฟรมตรง manifest, 10 FPS + duration ms/100, offset จาก pivot, fixture manifest เสียถูกปฏิเสธ |
| `test_visual_state` | ลำดับ Hit > Dash > Shoot > Walk > Idle |
| `test_greybox_scene` | ดูตารางด้านล่าง |

| เกณฑ์ตรวจรับ | ผล headless (วัดจาก physics จริง) |
|---|---|
| ภาพเปิดเกม 1280×720 | ตัวแมลง (ขอบ art จริงจาก PNG ทุกท่า) อยู่ในจอทั้งตัวทุกจุด patrol บนพื้นบน ใต้แถบ toast (ขอบบน 72 px, toast ล่างสุด 56 px) ไม่ทับ panel HUD; ผู้เล่นและเชิงลาดอยู่ในจอ; จุดเกิดห่างเชิงลาดเกินระยะ Dash 1 ครั้ง |
| เดินตรงและทแยง | 4.5 m/s ทั้งคู่ อัตราส่วน 1.00 ±0.02, W ไปทางบนจอ |
| ขึ้นลงลาดด้วยการเดิน | ถึงพื้นบน y=2.0 และกลับพื้นล่าง y=0.0, ไม่จมใต้ผิว (>-0.05 m), on-floor >97%, ไม่ลอยตอนลง (<0.3 m) |
| ขึ้นลงลาดด้วย Dash ซ้ำ 3 รอบ | ครบ 3/3 รอบ ไม่ตกทะลุ ไม่ค้างที่รอยต่อ ไม่หลุดพื้นตอน Dash ลง |
| Dash ชนกำแพง | collider บัง (z ไม่ข้ามผิวกำแพง−รัศมี) |
| กด Shift รัว | 0.6 s แรก Dash ได้ 1 ครั้ง, หลัง 0.83 s ได้อีกครั้ง |
| ray จากกล้อง | หาพื้นล่าง พื้นบน กลางลาด เชิงลาด ได้ตรงผิวจริง (<0.1 m) และชี้แมลงได้ |
| เล็ง 360° พื้นบน/พื้นล่าง | 16 ทิศ: AimPivot, ทิศยิง, ไฟฉาย ตามจุดเล็งครบ, flip ตามฝั่งจอ, dead zone คงค่าเมื่อเล็งขึ้นจอ |
| ยิงศัตรูโล่ง / มีผนัง | หลังผนัง: โดนกำแพง HP แมลงไม่ลด, impact z = ผิวกำแพง, reticle = blocked · ทางโล่ง: HP −1, impact อยู่บน collider แมลง |
| ยิงต่างระดับ | พื้นบน→พื้นบนโดน, พื้นล่างไกล→พื้นบนข้ามขอบได้, ใต้ขอบพื้นบน→โดนแพลตฟอร์มบัง |
| ไฟฉาย | SpotLight3D + beam บน FlashlightSocket, shadow_enabled, action F (ปุ่ม physical F) เปิด/ปิดได้ |
| แอนิเมชัน | idle/walk/shoot(+muzzle)/dash(+streak)/hit/idle ตาม state; offset เท้า (0,104) |
| ศัตรู | Windup ก่อน Lunge, โดนผู้เล่น ≤1 ครั้งต่อการพุ่ง, damage events = จำนวนครั้งที่โดน, Hit → Down เมื่อ HP 0, ศพไม่กันกระสุน |
| รีเซ็ต | R คืน HP/ตำแหน่ง/collider แมลง, ฟื้นผู้เล่นที่ล้ม, ปุ่ม 2 และ T เปลี่ยน fixture |

## 2. ภาพจาก renderer จริง (Xvfb + Mesa llvmpipe, OpenGL 4.5 Compatibility)

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture.gd
```

ภาพผลอยู่ใน `docs/screenshots/` ตรวจด้วยตาแล้ว: เท้าตัวละครอยู่บนพื้นและบนลาด, เงา sun และ spot แสดง, โซนมืดเหลือแค่ ambient และไฟฉายส่องให้เห็นพื้น, muzzle flash ที่ปากกระบอก, impact บนผิวกำแพง/แมลง, reticle แดงเมื่อถูกบัง

พบและแก้ระหว่างทดสอบ: ใน Compatibility renderer วัสดุ `blend_add` ที่อยู่ในรัศมี SpotLight3D ที่เปิดอยู่ แสดงเป็นสีขาวทึบ (แม้ intensity = 0) จึงเปลี่ยนลำแสงเป็น `blend_mix` (ดูคอมเมนต์ใน `flashlight_beam.gdshader`) ควรยืนยันอีกครั้งบน GPU จริง

## 3. Web export — export ได้ และเล่นผ่าน HTTP ใน Chromium ได้ 13/13

```bash
mkdir -p build/web && touch build/.gdignore
godot --headless --path . --export-release "Web" build/web/index.html    # single-thread, Compatibility
python3 -m http.server --directory build/web 8000
node tests/web/web_smoke.mjs http://localhost:8000/index.html            # ต้องมีแพ็กเกจ playwright
```

ผลจริง (Chromium headless + SwiftShader WebGL2, ไม่มี GPU): บูตได้ไม่มี console error, viewport 1280×720 และเห็นแมลงทั้งตัวตอนเปิดเกม (ขอบบน y 72, เท้า y 131), กด W เดินขึ้นจอ, S+D เดินทแยง, F เปิดปิดไฟ, Shift Dash, เมาส์ ray ชนพื้น, ปุ่ม 3 เปลี่ยน fixture, P หยุด AI, คลิกซ้ายยิงโดนแมลง HP 5→4, R รีเซ็ต HP — **WEB PASSED 13 FAILED 0** (ภาพ `docs/screenshots/09_web_chromium_boot.png`, `08_web_chromium_after_shot.png`, ก่อน–หลัง `before_after_web_boot.png`)

### กรอบภาพตอนเปิดเกม (แก้ใน PR #1)

เดิมจุดเกิด (−3, 0, 6) ทำให้แมลงบนพื้นบนอยู่เหนือขอบจอ (ขอบบน art y = −23 px เห็นแค่ขา) วัดทางเลือกที่ 1280×720 แล้ว:

| ทางเลือก | ขอบบนแมลง | ผลข้างเคียง |
|---|---|---|
| กล้อง look_offset z −4 → −7 | 72 px | ผู้เล่นลงไปอยู่ y 520–602 ตลอดเกม เห็นด้านใต้น้อยลง |
| กล้อง ortho size 16 → 20 | 53 px | สไปรต์เล็กลง ~20% และยังชนแถว toast |
| **จุดเกิด z 6 → 3** (เลือก) | **72 px** | กรอบกล้องระหว่างเล่นเหมือนเดิม เชิงลาดยังอยู่ในจอ ห่างลาด 4.1 m |

แก้เพิ่ม: `CameraRig.snap_to_target()` ใช้ตำแหน่งจริงแทนตำแหน่ง interpolated ที่ยังค้างค่าเก่า 1 tick หลัง teleport

ข้อจำกัด: FPS บน software WebGL อยู่ราว 2–6 จึงยังไม่ได้วัดความลื่น การตอบสนองเมาส์ หรือคุณภาพเงาบนเบราว์เซอร์ที่มี GPU จริง

## 4. Windows — export ได้ ยังไม่ได้รัน

`godot --headless --path . --export-release "Windows Desktop" build/windows/STARLiT-1A.exe` สำเร็จ ได้ PE32+ x86-64 (embed pck) ~110 MB แต่ container ไม่มี Windows/Wine จึง **ยังไม่ได้เปิดเกมบน Windows** ผล export จึงแยกจากผลทดสอบบน Windows

## 5. ทดสอบด้วยมือที่ยังต้องทำ (Windows + GPU จริง / เบราว์เซอร์จริง)

| # | กรณี | วิธี | คาดหวัง | ผล |
|---|---|---|---|---|
| M1 | เปิดโปรเจกต์ | เปิด `project.godot` ใน Godot 4.7.x บน Windows กด F5 | เข้าเกมไม่มี error ใน Output | ☐ |
| M2 | เดิน/ทแยง | กด W, W+D ค้าง ดูตัวเลข pos มุมขวาบน | ความเร็วเท่ากันด้วยตา, ทิศอิงจอ | ☐ |
| M3 | ข้ามลาด | เดินและ Dash ขึ้นลงลาด 10 รอบ ทั้งตรงกลางและชิดขอบลาด | ไม่ตก ไม่ค้าง กล้องเลื่อนตามความสูงต่อเนื่อง reticle ไม่กระตุก | ☐ |
| M4 | เมาส์ 360° | หมุนเมาส์รอบตัวช้าๆ บนพื้นล่างและพื้นบน | ไฟฉาย/ทิศยิงตามเมาส์ ภาพไม่สั่นตอนผ่านแนวตั้งของจอ | ☐ |
| M5 | ยิงผ่านผนัง | ปุ่ม 2 แล้วยิงแมลงจากหน้ากำแพง จากนั้นอ้อมไปยิงด้านข้าง | หน้ากำแพง: reticle แดง, spark บนกำแพง, HP ไม่ลด · ด้านข้าง: HP ลด | ☐ |
| M6 | ไฟฉายในที่มืด | เดินเข้าโซนมืดขวา กด F | เห็นวงแสงอุ่นบนพื้น, เงาของกำแพง/แมลง/ตัวละครจาก spot บน GPU จริง | ☐ |
| M7 | Shift ค้าง/รัว | กดค้างและรัว | แถบ Dash ว่างแล้วเต็ม, Dash ไม่เกินรอบ cooldown | ☐ |
| M8 | แอนิเมชัน | เดิน ยิง Dash และให้แมลงพุ่งโดน | ท่าครบตาม state เท้าไม่กระโดด (ดู hit_02/03 หันซ้ายตาม docs/ASSET-SOURCES.md) | ☐ |
| M9 | รีเซ็ต | ให้ HP เหลือ 0 แล้วกด R | ฟื้นครบ ไม่มี error | ☐ |
| M10 | Windows exe | รัน `build/windows/STARLiT-1A.exe` | เปิดได้, ประสิทธิภาพ ≥ 60 FPS, เมาส์/คีย์บอร์ดปกติ | ☐ |
| M11 | Web บน GPU | เปิด build/web ผ่าน HTTP ใน Chrome/Edge/Firefox | เมาส์ตอบสนองดี, เงาและไฟฉายแสดง, แป้นภาษาไทยยังเดินได้ | ☐ |
| M12 | อัตราส่วนจออื่น | ย่อ/ขยายหน้าต่าง, จอ 1080p/ultrawide | HUD ไม่บังพื้นที่เล่น, reticle ตรงเมาส์ | ☐ |
