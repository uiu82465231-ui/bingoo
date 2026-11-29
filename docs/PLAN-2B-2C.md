# แผน Phase 2B และ 2C (อิงโค้ดจริงที่ branch `claude/starlit-phase-2a`)

เอกสารนี้วางแผนจากโครงสร้างโค้ดหลัง 2A จุดที่ต้องแก้อ้างชื่อไฟล์/ฟังก์ชันที่มีอยู่จริง ยังไม่ได้ลงมือเขียน

## สภาพโค้ดตอนนี้ที่แผนต้องรองรับ

| เรื่อง | ที่อยู่ในโค้ด | ข้อจำกัดที่ต้องแก้ใน 2B |
|---|---|---|
| ฉากเดียว | `scenes/world/forest_landing.tscn` สร้างจาก `tools/build_forest_landing.gd` (`_ship()`, `_ground()`…) | ยาน/ทางลาด/ห้องในยานถูกสร้างในฟังก์ชันเดียวกับป่า ต้องแยกเป็นส่วนที่ใช้ซ้ำได้ |
| ตัวควบคุมฉาก | `scripts/world/forest_landing.gd` (`ForestLanding`) + `scripts/world/phase2a_controller.gd` | อ้าง `$Level/Shortcut/Gate`, `$Level/Detour/...` ตรง ๆ → ต้องแยกส่วนที่เป็นของดาวป่าออก |
| กติกา | `scripts/game/game_state_1b.gd` (`GameState1B`) + `phase2a_state.gd` (`state.p2`) | `planet_id` ตายตัว `forest_planet`, `ore_charges`/`beacon`/`shortcut_open` เป็นของดาวเดียว |
| เซฟ | `scripts/game/save_service.gd` (SaveV2) | `read()` บังคับ `scene_id == forest_landing` และ `planet_id == forest_planet` |
| ข้อมูล | `data/definitions/content_1b.json` (Planet มี `environment_id`, Creature มี `compatible_environments`) · schema Kit มี `PetGear.supported_environments` | ยังไม่มี PetGear และดาวที่สอง |
| สัตว์ | Lumen = บล็อก `pet` ของ SaveV1 · Emberling = `phase2a.pets[0]` (Kit PetInstance, `gear_id` = null) | `gear_id` ยังถูกปฏิเสธใน `_validate_pet` ("pet gear is phase 2") |

## Phase 2B · Star Map, ดาวที่สอง, บรรยากาศ, เครื่องช่วยหายใจสัตว์

> **สถานะ (branch `claude/starlit-phase-2b`):** ทำแล้วแบบ "ฉากชั่วคราว" ตามที่ผู้ใช้สั่ง ต่างจากแผนเดิมดังนี้
> - ดาวที่สองเป็นโซน `SporeMoon` ในฉากเดียวกัน สลับรอบยานลำเดิม ยังไม่ได้แยก `ship_builder`/`planet_landing.gd` (งานข้อ 2B-1 ยังค้าง)
> - ไม่บล็อกการบินเพราะสัตว์: ตัวที่หายใจไม่ได้จะพักบนยาน ผู้เล่นลงคนเดียวได้ (บล็อกเฉพาะ Beacon/Pod/Critical ค้าง และต้องอยู่บนยาน)
> - สูตร rebreather ใช้ทรัพยากรท้องถิ่น: Spore crystal 2 + Battery cell 1 ที่ Pet pad (station kind `craft`)
> - Lumen ยังอยู่ในบล็อก `pet` ของ SaveV1 (ไม่ย้ายเป็น PetInstance): Work ได้ทุกดาว Follow ได้เฉพาะดาวป่า
> - SaveV3 = SaveV2 + `phase2b` (`travels`, `visited`) ข้อมูลรายดาวอยู่ใน state เดิม (ore id ไม่ซ้ำกันข้ามดาว) ยังไม่ได้ย้ายเป็น `planets: {...}`

### ขอบเขต
- **Cockpit + Star Map** บนยาน: คอนโซลใหม่ฝั่งตะวันออกของห้อง (ราว x 2.8, z 15.2 ระหว่าง Cargo กับ Pet pad ต้องเว้นทางเดินจาก PAD/LOCKER ที่เทสต์ 1B ใช้) `Interactable` kind `star_map`
- **ดาวที่สองหนึ่งโซน**: `spore_moon` (biome สปอร์/หมอก) environment `spore_haze` ขนาดโซน ~30×24 m มีแร่ชนิดใหม่ 1 ชนิดที่ใช้คราฟต์อุปกรณ์
- **กฎบรรยากาศหนึ่งแบบ**: `spore_haze` — สัตว์ที่ `compatible_environments` ไม่มี `spore_haze` ลงดาวไม่ได้ เว้นแต่สวม PetGear ที่ `supported_environments` มี `spore_haze` (ผู้เล่นใส่ชุดอยู่แล้ว ไม่ต้องคิดอากาศผู้เล่นใน 2B)
- **เครื่องช่วยหายใจสัตว์หนึ่งสูตร**: PetGear `spore_rebreather` ← Recipe `craft_rebreather` ที่ Battery station (หรือ station ใหม่ kind `craft`) ใช้ `ore_cyan` 2 + `battery` 1 ติดได้ทีละสัตว์ (`gear_id`)
- เปิด Emberling/Lumen ให้ใส่ gear: Lumen ต้องย้ายจากบล็อก `pet` (SaveV1) ไปเป็น PetInstance ใน SaveV3 (ดูด้านล่าง)

### จุดตรวจเงื่อนไขก่อนลงดาว (สำคัญ)
1. **`GameState.travel_check(planet_id) -> {ok, blockers[]}`** ฟังก์ชัน pure ใน `scripts/game/` (ไฟล์ใหม่ `travel_rules.gd`) เป็นที่ตัดสินเพียงจุดเดียว ตรวจ: ผู้เล่นอยู่บนยาน, ไม่มี trip ค้าง/สัตว์ Critical หรือใน Pod ที่ดาวเดิม, Beacon ค้างที่ดาวเดิม (เตือน ไม่บล็อก), สัตว์ที่ตั้งเป็น Follow/พาลงต้อง `compatible_environments ∋ env` **หรือ** `gear.supported_environments ∋ env`
2. **Star Map UI** (`scripts/ui/star_map.gd`, Control) เรียก `travel_check` ทุกครั้งที่เลือกดาว แสดงเหตุผลรายตัว เช่น "Emberling: spore haze — needs Spore rebreather (craft: 2 cyan + 1 cell)" และปุ่ม Travel ปิดเมื่อมี blocker
3. **ตอนเปลี่ยนฉาก** (`ForestLanding`/ตัวควบคุมดาวใหม่ `_ready`) เรียก `travel_check` ซ้ำกับ state ที่โหลดมา ถ้าไม่ผ่าน (เช่นแก้เซฟมือ) ให้สัตว์ที่ไม่รองรับอยู่บนยาน ไม่ crash
4. **ตอนโหลดเซฟ** (`load_dict`) ปฏิเสธเซฟที่มีสัตว์ `following` อยู่บนดาวที่ไม่รองรับโดยไม่มี gear (ไฟล์ไม่ถูกแก้ ตามกติกาเดิม)
5. **ตอนถอด gear ขณะอยู่บนดาว**: ถอดได้เฉพาะบนยาน (ตรวจใน `set_gear()`)

### งานโค้ดที่ต้องทำ
| ส่วน | ไฟล์ | งาน |
|---|---|---|
| แยกยาน | `tools/build_forest_landing.gd` → `tools/ship_builder.gd` (ใหม่) | ย้าย `_ship()` + phase2a incubator + คอนโซล Star Map ไปฟังก์ชันที่ builder ทุกดาวเรียก ให้พิกัด/ชื่อโหนดในยานเหมือนเดิม (เทสต์ 1B/2A อ้าง `Level/Ship/...`) |
| ดาวใหม่ | `tools/build_spore_moon.gd` → `scenes/world/spore_moon_landing.tscn` | primitive + Shader เดิม (`forest_ground.gdshader` ปรับสี) สไปรต์เดิมย้อมสี ตามนโยบายเดิม (ยังไม่ใช้ Tripo/Polish Pack) |
| ตัวควบคุม | `scripts/world/forest_landing.gd` → แยก `planet_landing.gd` (ฐาน: player, ship, HUD, save, death, interaction) + `forest_features.gd` (gate, thorns, ores ป่า) + `spore_features.gd` | ลดการอ้าง `$Level/Shortcut` ตรง ๆ ในฐาน |
| กติกา | `game_state_1b.gd` | ย้ายข้อมูลรายดาว (`ore_charges`, `shortcut_open`, `beacon`) เข้า `planets: {planet_id: {...}}` + `current_planet` |
| ข้อมูล | `content_1b.json` | Planet `spore_moon`, Item `ore_spore`, PetGear `spore_rebreather`, Recipe `craft_rebreather` (ตรวจด้วย Kit schema + ContentDB) |
| เซฟ | `save_service.gd` | **SaveV3**: อ่าน V1/V2 (ย้ายข้อมูลป่าเข้า `planets.forest_planet`, Lumen → PetInstance), `scene_id` ตาม `current_planet` แทนค่าคงที่ |

### เทสต์ที่ต้องมี
- unit: `travel_check` ทุก blocker, gear/compat matrix, craft rebreather atomic, ถอด gear นอกยานถูกปฏิเสธ
- save: V1 (fixture จาก 1B) → V3, V2 (fixture จาก 2A) → V3 ข้อมูลไม่หาย; เซฟสัตว์ไม่รองรับบนดาว → INVALID ไม่แก้ไฟล์
- integration: เปิด Star Map เห็นเหตุผลบล็อก → คราฟต์ rebreather → ใส่ → เดินทาง → สัตว์ลงดาวได้ → กลับป่า ข้อมูลป่า (แร่/Beacon/หนามที่เผา) ยังอยู่
- Web: เดินทางไปกลับ + K/reload บนดาวที่สอง

## Phase 2C · ค่ายเอเลี่ยนหนึ่งจุด

### ขอบเขต
ค่ายหนึ่งจุดบนดาวป่า (ทางทิศใต้–ตะวันออก เดิมเป็นกล่อง `SouthEastForest` ใน `_blockers()` เปิดช่องเหมือนรัง 2A) ผู้เล่น **เดินผ่าน** ได้เสมอ และเลือกได้ 3 ทาง:

| การกระทำ | เงื่อนไข | ผล |
|---|---|---|
| **ซ่อมเครื่องปั่นไฟ** (เควสต์) | ส่ง `ore_cyan` 3 + `battery` 1 ที่เครื่องปั่นไฟ | `generator_online = true`, `quest_completed = true`, disposition → `friendly`; เปิด **ทางลัดค่าย** (ประตูไฟฟ้าตัดจากลานลงจอดไปทางอ้อมฝั่งตะวันออก ข้าม ThornsSouth/Mid) |
| **ค้าขาย** | disposition ≠ hostile | แลก `egg_shard`↔`ore_violet` หรือ `ore_cyan`→`battery` อัตราดีขึ้นเมื่อ friendly รายการ/สต็อกอยู่ใน data |
| **ปล้น** | เปิดหีบ cache | ได้ของครั้งเดียว `cache_looted = true`, disposition → `hostile` ปิดการค้า เปิด AI ยามค่าย (บั๊ก 1A 2 ตัวผูก leash ในค่าย) |

### ผลต่อสถานะค่าย (ตามสคีมา Kit `CampState`)
- **หลังเดินทางกลับมา** (ออกจากโซนแล้วเริ่ม trip ใหม่ หรือกลับจากดาวที่สองใน 2B):
  - `friendly` + `generator_online`: ทางลัดค่ายเปิดค้าง, ร้านเติมสต็อกทุก trip ใหม่ (นับใน `on_trip_start()` แบบเดียวกับรังใน 2A)
  - `hostile`: ยามกลับมาเต็ม HP ทุก trip, ไม่เปิดร้าน; ผ่าน `N` trip โดยไม่โจมตี → `neutral` (ค่ารอใน tuning) แต่ `cache_looted` คงเป็น true ตลอด
  - `abandoned`: เมื่อเครื่องปั่นไฟไม่ถูกซ่อมและค่ายถูกปล้นแล้ว ผ่าน `M` trip → ค่ายร้าง ไม่มีร้าน/ยาม เครื่องปั่นไฟยังซ่อมได้ (เปิดทางลัดได้แต่ไม่มีร้าน)
- **หลังโหลดเซฟ**: ทุกค่าอ่านจาก `CampState` ตรง ๆ; รางวัลเควสต์และหีบ **รับได้ครั้งเดียว** (ธงใน state เปลี่ยนในทรานแซกชันเดียวกับการให้ของ เหมือน `pickup_drop()` ของ 2A); ยามที่ถูกฆ่าใน trip เดียวกันไม่เกิดซ้ำเมื่อโหลดกลาง trip (เก็บ `guards_defeated` ต่อ trip)
- **ไม่ตัดทางกู้ Beacon**: ยามมี leash ในเขตค่าย และ Beacon/Pod ที่ตกในเขตค่ายถูกย้ายไปจุดปลอดภัยนอกเขต (`last_safe_position` นอกค่าย) ตรวจด้วย integration test ตายในค่ายแล้วกู้ได้

### งานโค้ดที่ต้องทำ
| ส่วน | ไฟล์ | งาน |
|---|---|---|
| กติกา | `scripts/game/camp_state.gd` (ใหม่, แบบ `Phase2AState`) | `repair_generator()`, `trade(offer_id)`, `loot_cache()`, `on_trip_start()`, `to_dict()/load_dict()` ตาม CampState + ฟิลด์เสริมแยก (`stock`, `hostile_trips`) |
| ฉาก | `tools/build_forest_landing.gd` (`_camp()` ใหม่) | เปิดช่อง `SouthEastForest`, เต็นท์/เครื่องปั่นไฟ/หีบเป็น primitive ใต้ `Visual` แยก collider + `Interactable` (`camp_generator`, `camp_trader`, `camp_cache`) + ประตูไฟฟ้า (แบบ `ShortcutGate`) |
| ตัวควบคุม | `scripts/world/camp_controller.gd` | แบบเดียวกับ `Phase2AController`: hook `interact/prompt_for/tick/apply_world/debug` |
| เซฟ | SaveV3 (รวมกับ 2B) | บล็อก `camps: [CampState]` (Kit SaveV1 schema มี `camps` อยู่แล้ว) |

### เทสต์ที่ต้องมี
- unit: ซ่อมครั้งเดียว, ค้าขายไม่มีของติดลบ/ไม่ซ้ำ, ปล้นครั้งเดียว, disposition transitions ตาม trip
- save: โหลดก่อน/หลังซ่อม, หลังปล้น (cache ไม่เปิดซ้ำ), hostile ค้างหลังโหลด
- integration: เดินผ่านค่ายเฉย ๆ ไม่เปลี่ยนสถานะ, ซ่อม → ทางลัดเปิดใช้ได้จริง, ปล้น → ยามไล่, ตายในค่ายแล้วกู้ Beacon ได้

## ลำดับที่แนะนำ
1. 2B-1: แยก ship builder + `planet_landing.gd` (ไม่เปลี่ยนพฤติกรรม เทสต์ 1B/2A ต้องผ่าน 619/619 เท่าเดิม)
2. 2B-2: SaveV3 + ย้าย Lumen เป็น PetInstance (fixture V1+V2 ต้องเปิดได้)
3. 2B-3: Star Map + `travel_check` + rebreather + ดาวที่สอง
4. 2C: ค่าย (อยู่บนดาวป่า ทำขนานกับ 2B-3 ได้หลังข้อ 2)
