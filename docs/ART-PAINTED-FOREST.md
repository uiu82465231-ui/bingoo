# STARLiT · งานภาพป่าวาดมือ 2.5D (รอบที่ 1)

## SHA

| รายการ | ค่า |
|---|---|
| ฐาน | `290e52cc798261cfef5a70fdfb6ec2431661942f` (`fix/starlit-rover-pond-passage`) ตรงกับ HEAD บน GitHub ตอนเริ่มงาน ไม่มี commit ใหม่กว่า |
| branch | `art/starlit-painted-forest` (สร้างใหม่ ไม่มีบน origin มาก่อน) |
| Engine | Godot 4.7.2-stable official, Compatibility renderer (opengl3 บน Xvfb/llvmpipe ตอนจับภาพ), Jolt |
| commit งานภาพเก่า `3345ce3` | ไม่อยู่บน GitHub จึงไม่ได้ใช้ ภาพทั้งหมดในรอบนี้มาจากภาพแนบชุดใหม่ |

## ทำอะไรไปแล้ว

ขอบเขตรอบนี้คือ River Glade, Lookout Camp, ลานยาน, ทางไป Rover Bay และทางผ่านข้างบึงที่ Rover ใช้ ตัวละคร ยาน Rover โดรน ประตูเถาวัลย์ (shortcut) และพุ่มหนาม (detour) ยังเป็นภาพเดิม เก็บไว้ทำในรอบถัดไป

- **แสง** (`_environment`): เปลี่ยนจากกลางคืนเป็นแดดอุ่นนุ่ม (`Moon` สี 1.0/0.9/0.76, energy 0.66, เงาจาง 0.55) ambient เขียวหม่น ทำให้เงาเป็นเขียวเทาแทนดำ ชื่อโหนด `Moon` ยังเหมือนเดิม เพราะ `Phase2BController` สลับค่าแสงตามดาว ส่วน omni light ทุกดวงที่ generator สร้างคูณด้วย `DAY_GLOW` 0.45
- **พื้น** `shaders/painted_ground.gdshader`: หญ้าสีมะกอกสลับเหลืองหม่นเป็นปื้นแบบสีฝุ่น มีแอ่งเงาเขียวหม่นและรอยแปรงสั้น ทุกลายคำนวณจากพิกัดโลก ไทล์ แผ่นปิดหัวกำแพง และ chunk ที่ใช้วัสดุนี้จึงต่อกันโดยไม่มีรอย
- **ทางดิน** `forest_path_blend.gdshader`: เพิ่ม `edge_wobble`, `bite`, `edge_tint` ทำให้ขอบทางเป็นหยักเหมือนหญ้ากินเข้ามาแทนเส้นตัดตรง ค่า default ยังให้ผลแบบเดิม สีเปลี่ยนเป็นดินแดงอมน้ำตาล
- **น้ำ** `shaders/river_water.gdshader`: แม่น้ำสีหยก น้ำตื้นสีอ่อนกว่าตามตลิ่ง มีเงากรวดใต้น้ำ ระลอกไหลตามแกน z และฟองตามตลิ่ง คำนวณจากพิกัดโลกทั้งหมด แม่น้ำสองครึ่ง (`river_west`/`river_east` แยกที่ x −12.25) จึงต่อกันพอดี ส่วนบึงและน้ำพุใช้ `pond_water` เดิมแต่ตั้งสีหยก ตลิ่งทราย (`_bank_material`) ใช้แทนแถบขอบเรืองแสงเดิม
- **หน้าผา** `shaders/sandstone.gdshader`: หินทรายเป็นชั้น มีรอยแตก มีแถบมอสห้อยใต้ขอบบน และฐานเข้มเหมือนชื้น ใช้กับ Lookout cliff, survey ridge, Ridge กลาง และหินเหมือง ส่วนท้องแม่น้ำใช้หินเขียวเข้ม
- **ไม้**: บันไดเป็นไม้สีส้มน้ำตาล มีขอเหล็กตรงขอบหน้าผา เพิ่มรั้วไม้บนดาดฟ้า Lookout (`DeckFence` ไปอยู่ใน chunk `lookout_deck` ส่วน `DeckRails` ยังมี 3 ลูกตามเทสต์) และทางลาดกลับเปลี่ยนเป็นสะพานไม้กระดาน (`planks.png`)
- **พร็อพวาดมือ** 12 ชิ้นใน `assets/sprites/painted_forest/` วางด้วย `_painted()` ซึ่งรับความสูงจริงเป็นเมตร และใช้ pivot ที่วัดจากจุดสัมผัสพื้น
  - River Glade และ Lookout ใช้ `_painted_glade()` (33 ชิ้น + ตลิ่งทรายสองฝั่ง) พุ่มผลไม้เปลี่ยนเป็น `bush_round` ส่วนผลส้มและจุด E ยังอยู่ที่เดิม หินน้ำพุเปลี่ยนเป็น `boulder_pair`
  - ลานยาน, Rover Bay, Ridge และบึง ใช้ `_paint_zone()` เปลี่ยนสไปรต์ decor ต่างดาวในกรอบ `PAINT_ZONE` (x −21..21.5, z −6..19 คือครึ่งใต้ของแผนที่) ให้เป็นชุดวาดมือในที่เดิม ได้ 183 ชิ้น ชื่อโหนด motion wrapper และเงาสัมผัสพื้นยังเหมือนเดิม ครึ่งเหนือ (ลานม่วง รังอสูร) ยังเป็นป่าต่างดาวตามเดิม
  - แร่ไซแอนทุกจุดบนดาวป่า (ลานยาน detour quarry hollow) เปลี่ยนเป็น `crystal_outcrop` และกว้างเท่าภาพเดิม โหนดยังชื่อ `Prop` เพราะ `OreNode` ใช้ tint นี้แสดงตอนขุดหมด ส่วนสปอร์บน Spore moon ยังใช้ภาพเดิม
- **บั๊กเดิมที่แก้ระหว่างทาง**: แผ่นทางดินโปร่งแสงไม่เขียน depth และอยู่ priority 0 เหมือนสไปรต์ บางมุมจึงถูกวาดทับนักสำรวจจนจางหรือหายไป (ภาพ before ตลิ่งแม่น้ำและ Rover Bay ไม่เห็นตัวละคร) ตอนนี้ชั้นพื้นโปร่งแสงวาดก่อนสไปรต์ทุกตัวตามลำดับ `FLOOR_PRIORITY` −3 (ทาง ตลิ่ง) → `WATER_PRIORITY` −2 → `DECAL_PRIORITY` −1 (ระลอก หินก้าว)

collider, จุด `Interactable`, รหัสทรัพยากร, SaveV3 และกติกาไม่ได้แก้ ไฟล์ที่แก้คือ generator, shader และภาพ ส่วน `.tscn` ทั้งหมดสร้างใหม่จาก generator

## กฎวางของ (กล้องก้ม 45°)

ของที่สูง h เมตร ยืนอยู่ที่ความลึก z จะบังพื้นด้านหลังได้ถึง z − h ดังนั้น
- ต้นไม้สูงวางได้เฉพาะจุดที่แถบที่มันบังถูกบังอยู่แล้ว ได้แก่ หลัง corridor ทางลาด (บน WestForestSouth) และลึกเข้าไปบน block ใต้ glade ซึ่งต้องผ่านเงื่อนไข z − 1.4 − h ≥ 11.1 (เส้นที่กำแพงสูง 1.4 m บังอยู่แล้ว)
- ต้นไม้ที่ยืนบนพื้นโล่งในโซน `_paint_zone` สูงไม่เกิน `MAX_OPEN_TREE_M` 3 m
- แถบระหว่าง corridor กับ glade, ตลิ่ง, ดาดฟ้า Lookout และกำแพงตะวันตกของ glade วางได้แค่หญ้าหรือพุ่มเตี้ย เพราะต้นไม้บนกำแพงตะวันตกจะบัง camp
- ห้ามวางของรอบจุดบันได (x −17.3..−15.9, z 5.5..7.1), น้ำพุ, พุ่มผลไม้ และป้าย

## ภาพแหล่งที่มาและการตัด

| ไฟล์ | ที่มา |
|---|---|
| `docs/painted-forest/atlas_props.webp` | ภาพแนบชุด 3×2: คริสตัล, ต้นโคมไฟ, หิน, เฟิร์น, หญ้า, โคลเวอร์ (RGBA) |
| `docs/painted-forest/atlas_trees.webp` | ภาพแนบชุด 3×2: สนสูง, โอ๊กอำพัน, สนเล็ก, พุ่มกลม, หญ้าสูง, หินมอส (RGBA) |
| `docs/painted-forest/concept_river_glade.webp` | ภาพคอนเซปต์ฉากแม่น้ำ ใช้อ้างอิงอารมณ์และสีเท่านั้น |
| `assets/sprites/painted_forest/*.png` + `pivots.json` | สร้างด้วย `python3 -I tools/art/slice_painted_atlas.py docs/painted-forest/atlas_props.webp docs/painted-forest/atlas_trees.webp assets/sprites/painted_forest` |

ตัวตัดจะล้างหมอก alpha ≤ 40 ที่อยู่รอบแต่ละชิ้น (~120k พิกเซลต่อ atlas) แล้วไล่สีขอบจากเนื้อในออกไป เพื่อไม่ให้มีขอบขาว จากนั้นครอปและวัด pivot สำหรับต้นไม้กับต้นโคมไฟ pivot คือกึ่งกลางโคนลำต้น ส่วนของเตี้ยใช้กึ่งกลางกล่องที่แถวทึบล่างสุด สไปรต์ตั้งตรง ถ้า pivot สูงกว่าขอบล่าง ฐานจะจมลงพื้น ไฟล์ `planks.png` (64×64) สร้างจากสคริปต์สั้นในรอบนี้

## ผลทดสอบ

| ชุด | คำสั่ง | ผล |
|---|---|---|
| Headless ฐาน `290e52c` (ก่อนแก้) | `godot --headless --path . --script res://tests/run_tests.gd` | **1327/1327** |
| Headless หลังแก้ | `godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd` | **1327/1327** |
| Traverse Lab หลังแก้ | `godot --headless --path . --fixed-fps 60 --script res://experiments/phase_3_traverse/test_traverse.gd` | **21/21** |
| เล่นจริงแบบเรนเดอร์ (ใหม่) | `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/visual/playthrough_painted.gd` | **17/17** |
| Web | ดูหัวข้อ Web ด้านล่าง | |

`playthrough_painted.gd` เริ่มเกมใหม่บนยานและใช้ปุ่มจำลอง (sim_move กับ `scene.interact()` ซึ่งเป็นทางเดียวกับปุ่ม E) เส้นทางคือ ลงทางลาดยาน → ตลิ่งตะวันออก → ว่ายข้าม → ขึ้นฝั่งตะวันตก → E ปีนขึ้น → เดินบนดาดฟ้า → E ปีนลง → ว่ายกลับ → ขึ้น Rover → ขับไปตะวันออกผ่านบึง → ขับกลับตะวันตกผ่านบึง ทุกช่วงถึงเป้าและไม่ติด ภาพแต่ละช่วงไม่มีเงา พืช หรือผิวน้ำบังตัวละคร ป้าย หรือจุด E ส่วน Rover ใช้ทางลัดในกติกา (ซ่อมผ่าน state) เหมือน `capture_rover.gd`

## ภาพก่อน–หลัง (กล้องและตำแหน่งเดียวกัน, `tests/visual/capture_painted.gd`)

| จุด | ไฟล์ |
|---|---|
| ตลิ่งแม่น้ำ | `docs/screenshots/painted_01_river_bank.jpg` |
| บันได Lookout | `docs/screenshots/painted_02_lookout_ladder.jpg` |
| Lookout Camp | `docs/screenshots/painted_03_lookout_camp.jpg` |
| ลานยาน | `docs/screenshots/painted_04_landing_pad.jpg` |
| Rover Bay | `docs/screenshots/painted_05_rover_bay.jpg` |

ถ้าจะจับภาพใหม่ ใช้ `STARLIT_CAPTURE_DIR=<dir> STARLIT_CAPTURE_TAG=after xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/visual/capture_painted.gd`

## Web

(เติมหลัง export: ดูหัวข้อ "Web" ในรอบอัปเดตถัดไปของไฟล์นี้)

## ยังไม่ได้ทำหรือยังตรวจไม่ได้

- ตัวละคร, ยาน (หลังคายังเป็นสีเทาอ่อนแบบเดิม และกลางวันดูจ้า), Rover, โดรน, ประตูเถาวัลย์, พุ่มหนาม, เห็ดมิ้นต์ (landmark ทาง shortcut), ของในแคมป์ 2C และลานม่วงกับรังอสูรทางเหนือ ยังเป็นภาพเดิม
- บันไดอยู่บนหน้าผาด้านตะวันออก ซึ่งกล้องมองเห็นแค่ด้านข้าง ต้องอาศัยเสา ขอเหล็ก และป้าย LADDER ช่วยให้อ่านออก ถ้าย้ายบันไดไปด้านใต้จะอ่านง่ายกว่า แต่เท่ากับแก้ gameplay จึงไม่ได้ทำ
- ป่าทางใต้ที่ "มืด" (dark shortcut) ในกติกาไม่ได้ผูกกับความมืดจริงของแสง แต่ใต้แสงกลางวันจะดูไม่มืดแล้ว ถ้าต้องการให้เห็นว่ามืด ต้องมีเงาเฉพาะจุดในรอบหน้า
- Spore moon ใช้ `Moon` ตัวเดียวกัน จึงได้ค่าเงาจาง 0.55 ไปด้วย สีและพลังงานยังสลับตาม `MOON_ENV` เหมือนเดิม
- ยังไม่ได้ทดสอบบนเครื่องที่มี GPU จริง ภาพทั้งหมดเรนเดอร์ด้วย llvmpipe และยังไม่ได้วัดเฟรมเรตบนมือถือ
