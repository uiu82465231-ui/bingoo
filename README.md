# STARLiT · Phase 4B Survey drone (บนฐาน 4A/3/2B/2A/1B + 1A greybox)

**Phase 2B** (ต่อจาก 2A): คอนโซล **STAR MAP** ในยาน บินไป **Spore moon** (โซนชั่วคราวหนึ่งโซน) แล้วบินกลับดาวป่า กฎบรรยากาศ **spore haze** (Emberling ลงไม่ได้ถ้าไม่มีอุปกรณ์ แต่ผู้เล่นลงสำรวจคนเดียวได้ และ Lumen แบบ Work ผลิตเซลล์ต่อ) ทรัพยากรท้องถิ่น **Spore crystal** สูตร **Spore rebreather** ที่ Pet pad และ **SaveV3** ที่เปิด SaveV1/SaveV2 ได้ ดูส่วน [Phase 2B](#phase-2b)

**Phase 2A** (ต่อจาก 1B ในฉากเดิม): รังตัวแม่ทางตะวันตกของลานแร่ม่วง บอส Brood Mother ไข่ Ember ตู้ฟักบนยาน สัตว์ใหม่ **Emberling** ที่ใช้สกิล **Ember burn (X)** เผากอหนามถาวร XP/อัปสกิล ไข่สุ่มพร้อม Pity/Shard, Critical 25 วินาที (Standard ฟื้นบนยาน · Hardcore ตายถาวร) และ **SaveV2** ที่เปิดเซฟ SaveV1 ของ 1B ได้ ดูส่วน [Phase 2A](#phase-2a) · แผน 2B/2C: [docs/PLAN-2B-2C.md](docs/PLAN-2B-2C.md)

**Phase 1B** (ฉากหลัก): ดาวป่าหนึ่งโซน ยานที่เดินเข้าได้ สัตว์เรืองแสง Lumen หนึ่งตัวที่ตั้งเป็น **Follow** (ส่องเปิดทางลัดมืด) หรือ **Work** (ผลิตแบตเตอรี่ให้ไฟฉาย) แร่ฟ้า/ม่วง คราฟต์ ไฟฉายใช้แบต หนามกลัวแสงบนทางอ้อม Standard recovery (Clone Bay, Beacon, Pod) และเซฟ SaveV1 ดูส่วน [Phase 1B](#phase-1b) ด้านล่าง

**Phase 1A** (ฉากทดสอบ, ยังอยู่ครบ): ห้องทดสอบการควบคุมและการต่อสู้เบื้องต้นของ STARLiT: เดิน WASD อิงกล้อง, Dash พร้อม cooldown, เล็ง 360° ด้วย ray จากกล้องที่ใช้ได้ทั้งพื้นล่าง ทางลาดและพื้นบน, ยิงแบบ hitscan ที่ถูกกำแพงบังได้จริง, ไฟฉาย SpotLight3D พร้อมเงา และเป้าฝึกแมลงที่มี state ครบ

| รายการ | ค่า |
|---|---|
| Engine | **Godot 4.7.2-stable (official)** · GDScript · ไม่มี dependency/addon เพิ่ม |
| Renderer | Compatibility (`gl_compatibility`) ทั้ง desktop และ mobile |
| Physics | Jolt Physics (built-in), 60 ticks/s, physics interpolation เปิด |
| ฉากหลัก (F5) | `res://scenes/world/forest_landing.tscn` (1B) |
| ฉากทดสอบ 1A | `res://scenes/prototype/greybox_1a.tscn` (เปิดแล้วกด F6 Run Current Scene) |
| หน่วย | แกน Y ขึ้น, พื้น XZ, 1 unit = 1 m |

## Phase 4B · โดรนสำรวจ (ในเกมหลัก)

ต่อจาก Rover: เมื่อซ่อม Rover แล้ว **DRONE CRADLE** จะปรากฏข้าง ROVER BAY

1. ที่ cradle กด **E** เพื่อติดตั้งโดรน ใช้ **battery cell 2 ก้อน** จาก Battery station (Lumen ทำ Work), คราฟต์ C (ไซแอน 2) หรือแลกที่แคมป์ ไม่ต้องใช้รางวัลสำรวจ
2. ยืนบนพื้นโล่งนอกยาน แล้วกด **G** เพื่อปล่อยโดรน HUD จะขึ้น `[G] Launch drone` เฉพาะตอนที่ปล่อยได้ ระหว่างบินผู้เล่นยืนรอที่จุดปล่อย
3. **WASD** บิน · **E** สแกน (ขึ้น `[E] Scan` เฉพาะเมื่ออยู่ในระยะ) · **G** เรียกกลับ · HUD แสดงพลังงาน ระยะ และ `Scanner signal` · บินไปทางตะวันออก ผ่านลานแร่ ไปยัง **hollow** ทางเหนือของบ่อ แล้วสแกนจนพบ **Hollow cyan vein** และปักหมุด
4. โดรนกลับเองเมื่อพลังงานต่ำ เมื่อถึงขอบระยะ หรือทันทีเมื่อผู้เล่นโดนตี เมื่อกลับแล้ว ปุ่มที่กดค้างไว้จะไม่พาตัวละครเดินหรือยิงจนกว่าจะปล่อยปุ่ม
5. หมุดแสดงเป็นลำแสงในโลก และบรรทัด `PIN · ชื่อ · ระยะ ทิศ` บน HUD (แยกจาก prompt ใช้ได้ทั้งเดินและขับ) · ขับ Rover ตามถนน quarry ผ่านบ่อ (ทางตะวันออกของหิน) เข้าช่องไป hollow แล้วขุดสายแร่ (4 ไซแอน) ขนขึ้นรถ ขับกลับ bay เทลงตู้ยาน และคราฟต์ cell ที่ station (C)

**SaveV3 บล็อก `drone`:** `unlocked`, `found`, `pin`, `hauled`, `crafted` · เซฟเก่าที่ไม่มีบล็อกนี้เริ่มด้วยโดรนยังไม่ติดตั้งและไม่มีหมุด · **การบินไม่ถูกเซฟ:** เซฟกลางบินแล้วโหลด จะได้ผู้เล่นเดินอยู่ที่จุดปล่อย โดรนเก็บพร้อมใช้ และหมุดที่สแกนแล้วยังอยู่ · มีโดรนตัวเดียวเสมอ · โหลด ตาย หรือเปลี่ยนดาว โดรนถูกเก็บทันที · บน Spore moon ใช้โดรนไม่ได้และหมุดถูกซ่อน · ผลทดสอบ: [docs/TESTING-DRONE.md](docs/TESTING-DRONE.md)

## Phase 4A · Rover และเส้นทางขนแร่ (ในเกมหลัก)

ต่อจากเส้นทางสำรวจ: **ROVER BAY** อยู่ทางซ้าย (ตะวันตก) ของลานลงจอด มองเห็นได้จากปลาย RETURN RAMP

1. ที่ฝั่งคนขับของรถ (ด้านซ้าย) กด **E** เพื่อซ่อม ต้องให้ SURVEY STATION ออนไลน์ก่อน และต้องมี **battery cell 2 ก้อน** ในกระเป๋า ถ้าใช้รางวัลสำรวจไปแล้ว หาเซลล์ได้จาก Battery station (Lumen ทำ Work), คราฟต์ C (ไซแอน 2), หรือแลกที่แคมป์
2. **E** ขึ้นรถ · **W** เร่ง · **S** เบรก แล้วถอยเมื่อหยุด · **A/D** เลี้ยว · **Shift** เบรกมือ · **E** ลงรถ (ต้องหยุดก่อน และข้างรถต้องมีพื้นเดินได้ ไม่งั้นรถบอกเหตุผลแล้วให้ขับต่อ)
3. ขับไปทางตะวันออกตามแนว fork band ผ่าน **ช่องในกำแพงป่าตะวันออก** (z 3.4..6.6) เข้า **QUARRY ROAD** แล้วถึง **CYAN QUARRY** (จุดแร่ `quarry_cyan_a` มี 6 ครั้ง) ถนนกับบ่อแร่เป็นสอง chunk (`quarry_road` / `quarry_pit`) รอยต่ออยู่ที่ x 28 บนถนนตรง
4. ลงรถ ขุดแร่ (E) แล้วที่ท้ายรถ (CARGO) กด **E** เพื่อย้ายแร่จากกระเป๋าขึ้นรถ หรือ **C** เพื่อย้ายของบนรถกลับกระเป๋า Cargo มี 2 ช่องตามกติกา stack เดิม (ไซแอนช่องละ 4) และรับเฉพาะแร่
5. ขับกลับ ROVER BAY (ในรัศมี 4.5 m) แล้วกด **E** ที่ท้ายรถเพื่อเทแร่ลง **ตู้ cargo ของยาน** · ที่ Battery station กด **C** คราฟต์ cell จากไซแอนที่ขนมา เป็นอันจบลูป

รถขึ้นทางลาดที่ชันเกิน 15° ไม่ได้ (ทางขึ้นยาน, return ramp) ลงแม่น้ำหรือตกขอบไม่ได้ และกำแพงกับหินกั้นรถ · ขณะขับ กล้องและการโหลด chunk ตามตัวรถ ตัวละครซ่อนอยู่ในรถและไม่โดนดาเมจ · ลงรถแล้ว คำสั่งเดิน Dash หรือคลิกที่สั่งไว้ก่อนขึ้นรถถูกทิ้ง และปุ่มยิงที่กดค้างต้องปล่อยก่อน

**SaveV3 บล็อก `rover`:** `unlocked`, `position`, `yaw`, `cargo`, `delivered`, `crafted` · เซฟเก่าที่ไม่มีบล็อกนี้เริ่มด้วยรถเสียที่ bay · **กติกาเซฟขณะขับ:** รถถูกเก็บจอดตรงที่อยู่ ส่วนผู้เล่นถูกเก็บยืนอยู่ที่จุดลงรถที่ตรวจแล้วข้างรถ ดังนั้นโหลดแล้วจะเดินอยู่ข้างรถเสมอ (ถ้าไม่มีจุดข้างรถเลย รถจะกลับ bay) · ตำแหน่งรถที่ผิดปกติ (ในน้ำ นอกแผนที่ บนสันเขา บนหิน) ตอนโหลดจะ **กลับ ROVER BAY** โดยของบนรถอยู่ครบ และมีรถคันเดียวเสมอ · ตายขณะขับ: ลงรถก่อน รถจอดรออยู่ที่เดิมพร้อมของ · บินไปดาวอื่น: รถอยู่บนดาวป่า (ซ่อน) แล้วกลับมาอยู่ที่เดิม · ผลทดสอบ: [docs/TESTING-ROVER.md](docs/TESTING-ROVER.md)

## Phase 3 · เส้นทางสำรวจ Lookout (ในเกมหลัก)

ต่อจากเส้นทางป่า: บนดาดฟ้า **LOOKOUT CAMP** คราฟต์ ration (C) แล้วเดิน**ขึ้นเหนือ**ออกจากดาดฟ้าไปตาม **SURVEY TRAIL** (สันหน้าผาระดับเดียวกับดาดฟ้า x −20..−16.5, z −10..4.5)

1. เก็บ **SURVEY PART** 3 ชิ้น (E) ตามสัน · **REST POINT** กลางทาง (E กิน ration)
2. **SURVEY STATION** ปลายเหนือ: prompt แสดงวัสดุที่ต้องใช้ (3 parts) และสิ่งที่ปลดล็อก → E แล้ว E อีกครั้งเพื่อยืนยัน
3. E รับรางวัลครั้งแรก: 2 battery cells + 1 trail ration (กระเป๋าเต็ม = รอรับทีหลังได้ การซ่อมและทางลัดยังอยู่)
4. **RETURN RAMP** ทางลาดลงทางตะวันออกของสัน (z 1..3) ออกที่ทาง shortcut ใกล้ลานลงจอด → เดินกลับยาน

พื้นที่ใหม่แบ่ง chunk: `survey_south` / `survey_north` (รอยต่อ z −2.5 บนสัน) / `survey_ramp` โหลดและถอดตามระยะ (15/17 m) · SaveV3 บล็อก `lookout_survey` (parts, repaired, reward_claimed, shortcut_used, complete) · เซฟเก่าเริ่มพื้นที่นี้ใหม่ · ผลทดสอบ: [docs/TESTING-LOOKOUT-SURVEY.md](docs/TESTING-LOOKOUT-SURVEY.md)

## Phase 3 · เส้นทางป่า (ในเกมหลัก)

กด **F5** → ออกจากยานลงทางลาด เลี้ยวซ้าย (ตะวันตก) ผ่านแร่ไซแอน เข้าลาน **RIVER GLADE** (x −20..−8, z 4.5..12.5)

1. **E** ที่พุ่มผลไม้ (ฝั่งตะวันออกของแม่น้ำ) → Forest fruit
2. เดินลงแม่น้ำ (x −13.5..−11) → **ว่ายผิวน้ำ** ข้ามไปฝั่งตะวันตก
3. **E** ที่ SPRING → Clean water
4. **E** ที่โคนบันได (หน้าผาฝั่งตะวันตก) → ปีนขึ้น LOOKOUT CAMP
5. **C** ที่แคมป์ → Trail ration (ผลไม้ 1 + น้ำ 1 จากกระเป๋า) · **R** กิน
6. **E** ที่หัวบันได → ลง ว่ายกลับ แล้วเดินกลับยาน

| สถานะ | ทำได้ | ทำไม่ได้ |
|---|---|---|
| WALK | เดิน, คลิกขวา, Dash, ยิง, E, C, R | – |
| SWIM (ในแม่น้ำ) | WASD ความเร็วว่าย 2.35 m/s ลอยที่ระดับฝั่ง | Dash, ยิง, คลิกขวา, E |
| CLIMB (บนบันได) | – (เดินตามทางปีนเอง 1.45 s) | ทุก input, คำขอระหว่างปีนถูกทิ้ง |

ค่าทดลอง (`tuning_1b.json` → `route`): อาหารเริ่ม 80, น้ำเริ่ม 70, ลด 0.2/s และ 0.35/s **หลังเริ่มเส้นทาง** (เก็บของครั้งแรก), ration +35 อาหาร +45 น้ำ, อาหารหรือน้ำหมดเดินช้าลงเหลือ 80% · HUD แสดง WALK/SWIM/CLIMB, อาหาร, น้ำ และของในกระเป๋าเมื่ออยู่ในลานหรือเริ่มเส้นทางแล้ว · SaveV3 เพิ่มบล็อก `forest_route` (อาหาร น้ำ รหัสจุดที่เก็บแล้ว) เซฟเก่าเปิดได้และเริ่มเส้นทางใหม่ · โหลดเซฟที่ตำแหน่งในน้ำหรือบนบันไดจะกลับจุดปลอดภัยใกล้สุดโดยของและความคืบหน้าอยู่ครบ · ผลทดสอบ: [docs/TESTING-3-FOREST-ROUTE.md](docs/TESTING-3-FOREST-ROUTE.md)

## Phase 2B

### เล่นลูปใหม่
1. ในยาน เดินไป **STAR MAP** (ผนังซ้ายระหว่าง Battery station กับ Clone bay) กด **E** เปิดแผนที่ · **A/D** เลือกดาว · **E** บิน · **Esc** ปิด
2. แผนที่บอกก่อนบินว่าคู่หูแต่ละตัวจะทำอะไรที่ดาวปลายทาง เช่น "Emberling cannot breathe spore haze without a Spore rebreather: it waits aboard. You can still land and explore alone" และ "Lumen (WORK) stays on the ship and keeps making battery cells"
3. บินแล้วยานอยู่ที่เดิม ภายนอกเปลี่ยนเป็น Spore moon ลงไปคนเดียว ขุด **Spore crystal** (3 จุด จุดละ 2) ด้วย E
4. กลับยาน ที่ **PET PAD** กด **C** คราฟต์ **Spore rebreather** (Spore crystal 2 + Battery cell 1) กด **C** อีกครั้งเพื่อใส่ให้ Emberling แล้วสั่ง Emberling Follow ที่ตู้ฟัก (E) → Emberling ลงดาวได้
5. Star Map → Verdant moon บินกลับ ความคืบหน้าบนดาวป่า (แร่ หนามที่เผา รัง เที่ยว คลัง) อยู่ครบ

### กติกา 2B (`content_1b.json`: Planet `spore_moon`, Item `ore_spore`/`spore_rebreather`, Station `pet_pad`, Recipe `craft_rebreather`, PetGear `spore_rebreather` · `tuning_1b.json`: `ore_nodes.spore_*`, `phase2b`)
| เรื่อง | กติกา |
|---|---|
| บิน | ต้องอยู่บนยาน · ห้ามบินถ้ามี Beacon, Pod ของ Lumen/Emberling หรือ Emberling Critical ค้างที่ดาวนี้ · เที่ยวป่าที่ยังไม่จบถูกปิด (ของในกระเป๋าไม่หาย) |
| บรรยากาศ | สัตว์ลงดาวได้เมื่อ `compatible_environments` มีสภาพอากาศของดาว หรือ PetGear ที่ใส่อยู่รองรับ (`ContentDB.can_breathe`) · ตัวที่หายใจไม่ได้และกำลัง Follow จะพักบนยานเมื่อบิน · สั่ง Follow บนดาวที่หายใจไม่ได้ถูกปฏิเสธ · ผู้เล่นลงได้เสมอ |
| Lumen | Lumen ไม่มีช่องอุปกรณ์ใน 2B: บน Spore moon ทำ Work ได้ (สถานีผลิตต่อระหว่างสำรวจ) แต่ Follow ไม่ได้ |
| เที่ยว/รัง | เที่ยว (trip) และการเกิดใหม่ของบอสนับเฉพาะดาวป่า |
| SaveV3 | `save_version: 3` = SaveV2 + บล็อก `phase2b` (`travels`, `visited`) · `planet_id` เป็นดาวปัจจุบัน · `phase2a.pets[].gear_id` เก็บอุปกรณ์ · เปิด SaveV1/V2 ได้ (เริ่มที่ดาวป่า, เก็บไฟล์เดิมเป็น `.bak`) · ปฏิเสธ: V1/V2 อยู่ดาวอื่นหรือมี `phase2b`, V3 ไม่มี `phase2b`, สัตว์ Follow บนดาวที่หายใจไม่ได้, Beacon ต่างดาว ฯลฯ ไฟล์ที่ไม่ผ่านไม่ถูกแก้ |

### โครงสร้าง 2B
```text
scripts/game/phase2b_state.gd        กติกา 2B (ไม่มีโหนด) — state.p2b: travel_check/travel, rebreather, objective
scripts/world/phase2b_controller.gd  สลับโซน, Star Map UI, Pet pad C, HUD (เรียกจาก ForestLanding)
tools/build_forest_landing.gd        _phase2b(): คอนโซล Level/Ship/Cockpit + โหนดราก SporeMoon (ซ่อน/ปิดไว้)
tests/unit/test_2b_rules.gd · tests/unit/test_save_v3.gd · tests/integration/test_phase2b_scene.gd
tests/fixtures/saves/save_v2_from_2a.json   SaveV2 จริงที่เขียนโดยโค้ด 2A (929b454) มี Emberling แล้ว
tests/web/web_playthrough_2b.mjs
```
**ฉากชั่วคราว:** Spore moon อยู่ในไฟล์ฉากเดียวกัน (`SporeMoon` ระดับราก) ตอนบินจะซ่อน/ปิดโหนดของป่า (collider ออกจาก physics) แล้วเปิดโซน moon รอบยานลำเดิม ทางเดินคลิกขวาใช้ navmesh แยกต่อโซน การแยกฉากจริง (`ship_builder` + `planet_landing.gd`) ยังอยู่ในแผน ของใหม่เป็น primitive/สี/ป้ายใต้ `Visual` (Spore crystal ใช้สไปรต์แร่ cyan ย้อมสี) ผลทดสอบ: [docs/TESTING-2B.md](docs/TESTING-2B.md)

## Phase 2A

### เล่นลูปใหม่
1. ออกจากยานไปลานแร่ม่วง (ทางลัดกับ Lumen Follow หรือทางอ้อม) แล้วเดินไปทาง **ตะวันตก** ของลาน เข้าลาน **BROOD NEST**
2. ยิงบอส **Brood Mother** (14 HP, พุ่งทำ 2 ดาเมจและเตือนก่อนพุ่ง) ครั้งแรกดรอป **Ember egg** แน่นอน
3. กด **E** เก็บไข่ กลับยาน วางที่ **INCUBATOR** (E) ฟัก 40 วินาทีเวลาเกม · **C** ที่ตู้ฟัก = ใส่เซลล์แบต 1 ก้อนลดเวลาครึ่งหนึ่ง (ครั้งเดียวต่อไข่)
4. ฟักเสร็จกด **E** รับ Emberling · กด **E** ที่ตู้ฟักอีกครั้ง = ให้ Emberling ตาม (Follow) หรือพัก
5. ออกไปทางอ้อม เข้าใกล้กอหนาม กด **X** = Ember burn เผากอหนามนั้นถาวร (+10 XP, cooldown 8 s · Lv2 ที่ 30 XP: ระยะ 3.5→5 m, cooldown 5 s)

| ปุ่มใหม่ | ผล |
|---|---|
| X | Ember burn (Emberling ต้อง Follow และกอหนามอยู่ในระยะของมัน) |
| E (ตู้ฟัก) | วางไข่ / รับลูก / สลับ Emberling Follow-พัก |
| C (ตู้ฟัก) | ใส่เซลล์เร่งฟัก หรือหลอม Egg shard 3 ชิ้นเป็นไข่ |
| E (Emberling ล้ม) | ช่วยภายใน 25 วินาที (ฟื้น 50% HP) |
| F10 | เกมใหม่แบบ **Hardcore** (F9 = เกมใหม่ Standard) |

### กติกา 2A (`data/definitions/content_1b.json` + `tuning_1b.json` ส่วน `phase2a`)
| ระบบ | กฎ |
|---|---|
| รัง/บอส | บอสตายแล้วไม่เกิดซ้ำจนกว่าเก็บของที่ดรอปและเริ่ม trip ใหม่ (ออกจากยาน) |
| ไข่ | ครั้งแรกการันตี (`egg_drop_mode: guaranteed_first`) จากนั้นโอกาส 35% (Planet.nests) ไม่ได้ไข่ = Egg shard 1 ชิ้น พลาด 2 ครั้งติด ครั้งต่อไปการันตี (Pity) · Shard 3 ชิ้นหลอมเป็นไข่ที่ตู้ฟัก · ผลสุ่มมาจาก RNG ที่เก็บในเซฟ (โหลดใหม่ไม่ทำให้สุ่มใหม่) |
| ฟัก | ไข่ใบแรกได้ Emberling (trait แดง 3 : ทอง 1 สุ่มตอนวางไข่) ใบต่อไปเป็น +40 XP ให้ Emberling ตัวเดิม |
| คู่หู | ออกสนามได้ทีละตัว: Lumen Follow กับ Emberling Follow พร้อมกันไม่ได้ (Lumen Work + Emberling Follow ได้) ตั้งได้บนยานเท่านั้น |
| Critical | Emberling HP 0 (โดนบอสพุ่ง) → ล้ม 25 วินาที กด E ข้าง ๆ เพื่อช่วย · หมดเวลา/เดินกลับยานทิ้งไว้/ผู้เล่นตาย: **Standard** กลับยาน เสีย 10 XP (ไม่ต่ำกว่าพื้นเลเวล) · **Hardcore** ตายถาวร |
| Pod | ผู้เล่นตายขณะ Emberling ตาม → Emberling เข้า Pod ของตัวเองที่จุดนั้น (แยกจาก Pod ของ Lumen) |
| SaveV2 | `save_version: 2` = บอดี้ SaveV1 เดิม + บล็อก `phase2a` (Kit PetInstance สำหรับ Emberling) เปิด SaveV1 ของ 1B ได้ครบ (เขียนกลับเป็น V2, เก็บ V1 เดิมเป็น `.bak`) ตรวจ phase2a เข้ม (เลเวล/XP/สกิล, Critical ≤ 25 s, ดรอปขณะบอสยังอยู่ ฯลฯ) ไฟล์ที่ไม่ผ่านไม่ถูกแก้ · Web ใช้กลไก localStorage + navigator.locks เดิม |
| Web | `?noenemy` หยุด AI ทั้งแมลงและบอส (บอสยังยิงได้) |

### โครงสร้าง 2A
```text
scripts/game/phase2a_state.gd        กติกา 2A (ไม่มีโหนด) — state.p2 ใน GameState1B
scripts/world/phase2a_controller.gd  แสดงผล/รับ input 2A ในฉากป่า (บอส, ดรอป, ตู้ฟัก, Emberling, HUD)
scripts/forest/ember_pet.gd          Emberling (Visual แยกจากจุดโต้ตอบ Revive)
tools/build_forest_landing.gd        _phase2a(): ลานรัง (ตัด WestForest) + ตู้ฟักบนยาน
tests/unit/test_2a_rules.gd · tests/unit/test_save_v2.gd · tests/integration/test_phase2a_scene.gd
tests/fixtures/saves/save_v1_from_1b.json   เซฟ SaveV1 จริงที่เขียนโดยโค้ด 1B (cbeee63)
tests/web/web_playthrough_2a.mjs
```
ของใหม่ทั้งหมดเป็น primitive/สี/ป้ายใต้โหนด `Visual` (Emberling ใช้สไปรต์ Lumen เดิมย้อมสี, บอสใช้ฉากแมลงเดิมขยาย + collider ใหม่) ยังไม่ใช้โมเดล Tripo หรือ Polish Pack ผลทดสอบ: [docs/TESTING-2A.md](docs/TESTING-2A.md)

## Phase 1B

### เล่น

กด **F5** เปิดดาวป่า เริ่มในยาน (หลังคาซ่อนเมื่ออยู่ข้างใน) เดินไปที่ **PET PAD** กด **E** สลับ Lumen เป็น Follow/Work แล้วออกไปหาแร่ม่วงทางเหนือ เอากลับมาฝากที่ **CARGO** = จบหนึ่งเที่ยว จากนั้นลองอีกบทบาท

| ปุ่ม | ผล |
|---|---|
| คลิกขวาที่พื้น | เดินไปจุดที่เลือกและอ้อมสิ่งกีดขวาง |
| คลิกขวาที่ศัตรู | ล็อกเป้า เดินเข้าระยะ และยิงเมื่อแนวยิงโล่ง |
| W A S D · Shift · คลิกซ้าย | คุมเดินเอง · Dash · ยิงเอง |
| E | ใช้สิ่งตรงหน้า: ขุดแร่ (ต้องหันเข้าหา), Pet pad (สลับ Follow/Work), สถานี (รับเซลล์), Cargo (ฝากแร่), คันโยกเถาวัลย์, Beacon, Pod |
| C | คราฟต์เซลล์แบต 1 ก้อนจากแร่ฟ้า 2 ก้อน ที่ Battery station |
| Q | ใส่เซลล์แบตเข้าไฟฉาย (+25 s) |
| F | เปิด/ปิดไฟฉาย (กินแบต 1 s ต่อวินาที, เต็ม 40 s, เริ่ม 12 s) |
| K / L | เซฟ / โหลด (เดสก์ท็อปใช้ `user://starlit_1b_save.json` ส่วนเว็บใช้ localStorage ของ origin เดิม และยังอ่านเซฟเดิมจาก IndexedDB ได้, autosave ตอนเปลี่ยนบทบาท ฝาก คราฟต์ ตาย กู้ของ) |
| L / F8 เมื่อพบเซฟจากแท็บอื่น | L โหลดเซฟล่าสุด หรือ F8 ยืนยันเขียนทับด้วยข้อมูลของแท็บที่เปิดอยู่ |
| F9 | เริ่มเกมใหม่เมื่อเขียนเซฟสำเร็จ หากไฟล์เดิมโหลดไม่ได้ เกมจะเก็บสำเนาไว้ที่ `.rejected` |

Web: เติม `?noenemy` ท้าย URL เพื่อหยุดแมลงสำหรับทดสอบซ้ำ

### กติกา (ค่าอยู่ใน `data/definitions/tuning_1b.json`)

| ระบบ | กฎ |
|---|---|
| บทบาท | ตั้งได้เฉพาะบนยานที่ Pet pad ทีละบทบาท · Follow: Lumen ตามหลัง แสง mint เปิดประตูเถาวัลย์เมื่อเข้าใกล้ 3.5 m (0.3 s) และสถานีหยุด · Work: Lumen อยู่ที่พอร์ตสถานี ผลิตเซลล์แรกที่ 8 s แล้วทุก 18 s เพดาน 3 หยุด/ต่อเวลาที่เหลือเมื่อสลับ และ **ปิดทางลัดใหม่** |
| เส้นทาง | ทางลัดมืด (~21 m) ผ่านประตูเถาวัลย์ · ทางอ้อม (~45 m) อ้อมบึงผ่านหนาม 3 กอ ที่หดเมื่อโดนไฟฉาย (ลำแสง หรือรัศมี 1.6 m รอบตะเกียง) ถ้าไม่ส่องจะโดน 1 ดาเมจทุก 1.2 s และช้าลง 55% · คันโยกด้านในเปิดทางลัดกลับบ้านได้เสมอ |
| ขุด | กด E ใกล้แร่ ≤1.8 m ชั้นพื้นเดียวกันและหันหา จังหวะ hit ที่ 250 ms ได้แร่ 1 ก้อนครั้งเดียว ยกเลิกถ้าขยับหรือโดนตีก่อน hit |
| คลัง | กระเป๋า 3 ช่อง (แร่ฟ้า 4/ช่อง, ม่วง 2, เซลล์ 3) · Cargo ไม่จำกัด · เที่ยวสำเร็จเมื่อฝากแร่ม่วง |
| Standard | ตาย → ล้ม 1.2 s → ฟื้นที่ Clone Bay พร้อมเครื่องมือ · ของในกระเป๋าตกเป็น Beacon ที่จุดปลอดภัยล่าสุดชั้นเดิม · Lumen ที่ Follow อยู่เข้า Pod ที่ตำแหน่งมัน · มี Beacon ได้ 1 อัน ตายซ้ำขณะ Beacon ค้าง = Beacon เดิมอยู่ ของรอบหลังติดตัว · กระเป๋าเต็มเก็บเท่าที่ได้ ที่เหลืออยู่ใน Beacon |
| เซฟ | SaveV1 (`save_version` 1) เขียนแบบ atomic (`.tmp` → แทนที่, เก็บ `.bak`) ตรวจ version, ID, จำนวน และความสอดคล้องข้ามฟิลด์ ไฟล์เสีย/รุ่นไม่รองรับจะไม่ถูกแก้และล็อก autosave |

### โครงสร้าง 1B

```text
scenes/world/forest_landing.tscn   ฉาก 1B (สร้างจาก tools/build_forest_landing.gd)
scripts/game/      กติกาแบบไม่ผูกฉาก: game_state_1b, inventory, battery_station_model, mining_action, content_db, save_service
scripts/forest/    node ในฉาก: ship_interior (หลังคา), shortcut_gate, thorn_patch, pet_controller, ore_node, interactable, field_marker, forest_prop
scripts/world/forest_landing.gd    ตัวควบคุมฉาก 1B · scripts/ui/hud_1b.gd
assets/phase_1b/   asset_manifest_1b.json + assets/frames (42 PNG)
data/definitions/  content_1b.json (Item/Recipe/Station/Creature/PetSkill/Planet ตาม Kit) + tuning_1b.json
data/schemas/content.schema.json   schema จาก Claude Code Kit
tests/unit/test_1b_rules.gd, test_save_v1.gd · tests/integration/test_forest_landing.gd
tests/visual/capture_1b.gd · tests/web/web_playthrough_1b.mjs
```

ผลทดสอบล่าสุดอยู่ใน [docs/TESTING-1B.md](docs/TESTING-1B.md) และแหล่งที่มาภาพใน [docs/ASSET-SOURCES-1B.md](docs/ASSET-SOURCES-1B.md)

## เปิดเกม (1A)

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
godot --headless --path . --export-release "Windows Desktop" build/windows/STARLiT-1B.exe
```

ภาพจริงจาก renderer (ต้องมีจอหรือ Xvfb): `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tests/visual/capture.gd`

ผลทดสอบล่าสุด รายการทดสอบด้วยมือ และสิ่งที่ยังต้องตรวจบน Windows/GPU จริง อยู่ใน [docs/TESTING-1A.md](docs/TESTING-1A.md) ส่วนแหล่งที่มาของภาพและเฟรมที่ควรเกลาอยู่ใน [docs/ASSET-SOURCES.md](docs/ASSET-SOURCES.md)

## ขอบเขต

1B ส่งมอบวงจรเดโม: ดาวป่าหนึ่งโซน ยาน สัตว์หนึ่งตัว สองแร่ Standard recovery และ SaveV1 · 2A เพิ่มรัง ไข่ ตู้ฟัก Emberling Critical/Hardcore และ SaveV2 · 2B เพิ่ม Star Map, Spore moon (โซนชั่วคราว), กฎ spore haze, Spore crystal, Spore rebreather และ SaveV3 · ค่าย NPC (2C) ยังพักไว้ตาม [docs/PLAN-2B-2C.md](docs/PLAN-2B-2C.md)

เฟส 1A คือห้องฝึก ตัวละคร เป้าฝึก และการต่อสู้ขั้นต้นเท่านั้น ยาน สัตว์ Follow/Work คลังแร่ Beacon และ SaveV1 อยู่ในเฟส 1B ตาม [docs/STARLiT-Claude-Code-Kit-TH.md](docs/STARLiT-Claude-Code-Kit-TH.md)
