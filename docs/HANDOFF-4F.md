# STARLiT — Phase 4F Handoff & Phase 4G Readiness (`docs/HANDOFF-4F.md`)

## 1. สถานะการทำงาน (Local Working Tree)
> [!IMPORTANT]
> งาน Phase 4D, 4E และ 4F ทั้งหมดอยู่ที่ **local working tree ในเครื่องนี้เท่านั้น** (`C:\Users\uiu82\Documents\Codex\2026-11-27\new-chat-2\work\starlit-night-playtest`) บน branch `fix/starlit-night-rover-qa` (ฐาน `4fd0784`) ยังไม่ได้ commit, push, merge หรือ deploy รอเจ้าของทดลองเล่นและอนุมัติก่อนครับ

### ไฟล์หลักที่เพิ่ม/ปรับปรุงใน Phase 4F
- **Rules & SaveV3**: `scripts/game/underwater_state.gd`, `scripts/game/game_state_1b.gd`, `scripts/game/save_service.gd`, `data/definitions/content_1b.json`, `data/definitions/tuning_1b.json`
- **Traversal, Visuals & Input**: `scripts/core/input_setup.gd` (`KEY_V` = `"dive"`), `scripts/player/player_controller.gd`, `scripts/player/player_visual.gd`, `shaders/underwater_caustics.gdshader`
- **3 Underwater Zones & 4 Creatures**: `scripts/world/underwater_zone.gd`, `scenes/world/{shallow_glow_reef,abyssal_root_caverns,crystal_abyss}.tscn`, `scripts/world/rover_controller.gd`, `tools/build_forest_landing.gd`
- **HUD & Minimap**: `scripts/ui/hud_1b.gd` (`DivePanel`: Oxygen bar + Depth/Pressure warning + Gear badges + 5 resource icons), `scripts/ui/minimap_widget.gd` (ขยายแสดง 3 โซนใต้น้ำ)
- **HD-2D Art**: `tools/art/paint_phase4f_assets.py` (33 สไปรต์และไอคอนโปร่งใสใน `assets/sprites/starlit_night/`)
- **QA**: `tests/qa/test_phase4f_qa.gd` (37/37 PASS), `tests/web/web_playthrough_4f.mjs` (6/6 PASS)

---

## 2. เส้นทางทดลองเล่นจากยาน → Crystal Abyss → กลับยาน (F5)
1. เปิดโปรเจกต์ใน **Godot 4.7.2** แล้วกด **F5**
2. เดินจากยานไปทางตะวันออกผ่าน **Quarry → Crescent Ridge → Giant Root Forest → Bioluminescent Wetlands**
3. ลงสระเรืองแสงตรงกลางบึง (`DIVE TRENCH [V]`) แล้วกด **`V`** เพื่อดำน้ำเข้าสู่ **Zone A: Shallow Glow Reef (`4–10m`)**
   - สังเกต **DivePanel** มุมซ้าย (แถบ `O2`, `Depth`, `Gear`) และ **Tactical Minimap** มุมขวาบน
   - ดูฝูง **Glowfin** ว่ายหนีแล้วรวมฝูงใหม่, **Shellback** หดตัวเข้าเกราะเมื่อเข้าใกล้, เก็บ **Aqua Crystal** และ **Deepwater Fiber** ด้วย **`E`**, ลองกด **`Space`** ค้างเพื่อเร่งความเร็วใต้น้ำ
4. กด **`V`** ขึ้นสู่ผิวน้ำ กลับไปที่ **Cargo Locker บนยาน** กด **`C`** คราฟต์และสวมใส่ **Basic Rebreather** / **Underwater Mining Tool** / **Aquatic Pet Gear** (เมื่อใส่ `Aquatic Pet Gear` แล้ว **Lumen** จะตามลงใต้น้ำได้ ส่วน **Emberling** จะรอบนยานอย่างปลอดภัย)
5. ดำลงไปทางเหนือเข้าสู่ **Zone B: Abyssal Root Caverns (`12–24m`)** — ระวัง **Lantern Stalker** (มีสัญญาณเตือนไฟล่อสีแดง `! LANTERN STALKER` ก่อนไล่), เก็บ **Luminescent Pearl** และ **Pressure Shell** เพื่อคราฟต์ **Pressure-Resistant Suit**
6. สวม **Pressure-Resistant Suit** แล้วดำลงเหนือสุดสู่ **Zone C: Crystal Abyss (`26–38m`)** — ชม **Abyss Manta** ลอยผ่านปล่องคริสตัล, เก็บ **Ancient Alloy**, และกด **`E`** ที่เสา **Ancient Alien Signal** เพื่อปลดล็อกพิกัด **Phase 4G** จากนั้นกด **`V`** ขึ้นผิวน้ำและกลับยานครับ

---

## 3. แนวทางต่อยอดสู่ Phase 4G — Planet Guardians
- **จุดเชื่อมต่อที่เตรียมไว้แล้วใน `CrystalAbyss`**:
  - เคลียร์ลานกว้างกลาง `CrystalAbyss` (`x 48..60, z -78..-68`) และเสา `AncientAlienSignal` (`state.uw.signal_found == true`) ไว้เป็นเงื่อนไขปลุก **Aquatic Planet Guardian (บอสใต้น้ำ)**
  - `state.uw.objective_step() == 10` (`returned_with_loot == true`) พร้อมเชื่อมเข้าตาราง Planet Guardian Progression (`boss_id` ของดาวป่า, ดาวสปอร์, และบอสใต้น้ำ → รางวัล Guardian Core → ปลดล็อกพิกัดดาวดวงถัดไปใน Star Map!)
- **ข้อค้าง / สิ่งที่พร้อมทำต่อได้ทันที**:
  - ชุด Web playthrough รุ่นก่อนหน้า (`River Glade`, `Lookout`, `Rover`, `Drone`, `Camp A/B`, `Cross-planet`) รันผ่านครบใน Headless (`1393/1393`) แล้ว หากต้องการรันสคริปต์ Playwright แยกทีละตัวสามารถรันต่อจาก `build/web/index.html` ชุดเดิมได้ทันที
