# STARLiT · ชุดเริ่มพัฒนาสำหรับ Claude Code
อ้างอิง Gemini Master Brief และ STARLiT v0.3 · 28 พฤศจิกายน 2026

เอกสารนี้มีโครงสร้างโปรเจกต์ สัญญาข้อมูลพร้อม JSON Schema พรอมป์ 1A และ 1B ที่คัดลอกไปใช้ได้ และรายการ Asset โครงการยังอยู่ในขั้นวางแผน

## การตัดสินใจสำหรับต้นแบบ

| หัวข้อ | แนวทาง |
|---|---|
| เอนจิน | Godot 4, GDScript และ Compatibility Renderer เริ่ม Web export แบบ single-threaded ใช้ Windows build เป็น smoke test ตั้งแต่ 1A |
| การตายของผู้เล่น | ใน 1B ใช้ Standard ตาม brief v0.3 ของตกเป็น Beacon เก็บเครื่องมือกู้คืนพื้นฐาน กู้สัตว์ที่รอดได้ด้วยตัวเอง ย้ายการลดเลเวลและการลบ Beacon เดิมเมื่อตายซ้ำไปทดสอบใน Hardcore |
| การตายของสัตว์ | เมื่อผู้เล่นตายและสัตว์ยังรอด ใช้ Pod ที่กู้ได้ ส่วน Critical 20–30 วินาที การกลับ Pod อัตโนมัติและเสีย XP ใน Standard กับการตายถาวรใน Hardcore อยู่เฟส 2 |
| ดาวและไบโอม | เฟส 2 เริ่มดาวที่สองและค่ายเดียว แล้ววัดต้นทุนและผลทดสอบก่อนเพิ่มให้ถึง 3–4 Biome ตามเป้าหมายของ Gemini |
| เอกลักษณ์เดโม | สัตว์เรืองแสงหนึ่งตัว เลือก Follow เพื่อเปิดทางลัดหรือ Work เพื่อผลิตแบตเตอรี่ ใช้ช่วงออกสำรวจสองเที่ยวเพื่อแสดงว่าทั้งสองทางเลือกส่งผลต่างกัน |

## 1. โครงสร้าง Godot

```text
project.godot
export_presets.cfg
scenes/
  prototype/greybox_1a.tscn
  world/forest_landing.tscn
  ship/shuttle.tscn
  actors/player.tscn
  actors/glow_pet.tscn
  actors/prototype_enemy.tscn
  visuals/
  ui/
scripts/
  player/
  world/
  ship/
  pets/
  data/
  save/
assets/
  sprites/
  models/
  audio/
  materials/
data/
  definitions/
  schemas/content.schema.json
tests/
  run_tests.gd
  fixtures/
```

- ฉากตัวละครใช้ CharacterBody3D เป็นราก แยก CollisionShape3D, จุดวางอุปกรณ์, Visual และ Gameplay scripts ออกจากกัน ให้ทั้ง Sprite3D และ Mesh ใช้จุดยืนและจุดยึดไฟฉายชุดเดียวกัน
- เกมใช้แกน Y ขึ้น แนวพื้น XZ และหน่วยอ้างอิง 1 Godot unit ต่อ 1 ม. เก็บพิกัดเป็นอาร์เรย์ [x,y,z] ในเซฟ ข้อมูล content ใช้ ID ถาวร แยกจากข้อความแสดงผล
- เก็บสถานะเกมและเซฟโดยอ้างอิง ID เท่านั้น จัดทางเข้าระบบเซฟไว้ในสคริปต์เดียวและมีสัญญาณแจ้งผลสำหรับ UI ทดสอบไฟล์ชั่วคราวแยกจากเซฟของผู้เล่น
- เริ่มสร้างเฉพาะฉากและโฟลเดอร์ที่ใช้งานในเฟสปัจจุบัน เพิ่ม fixtures เมื่อนำ schema แต่ละกลุ่มมาใช้

## 2. สัญญาข้อมูลและ JSON Schema

ใช้ schema ด้านล่างเป็นสัญญาสำหรับข้อมูลหนึ่งรายการต่อออบเจ็กต์ Definition ส่วน runtime ของ Godot ให้ตรวจ fields และค่าอ้างอิงที่ต้องใช้ด้วย GDScript เฟส 1B ใช้ Item, Recipe, Station, Creature, PetSkill, Planet และ SaveV1 เท่าที่จำเป็น เก็บ Egg, PetGear และ CampState สำหรับเฟส 2 และให้รายการที่ยังไม่มีคอนเทนต์เป็นอาร์เรย์ว่าง

| ข้อมูล | กฎที่ต้องทดสอบเพิ่มจาก Schema |
|---|---|
| Item / Recipe / Station | ID ไม่ซ้ำ Recipe อ้างถึงไอเท็มและสถานีที่มีอยู่ วัตถุดิบไม่ติดลบ และผลผลิตเข้าคลังเพียงครั้งเดียว |
| Creature / PetSkill | สกิลมีอยู่จริง เลเวลสกิลอยู่ในเพดานที่กำหนด สัตว์ตัวเดียวมีหน้าที่ Follow หรือ Work ทีละอย่าง |
| Egg / Planet / PetGear | รังอ้างไข่ที่มีอยู่ ไข่อ้างสายพันธุ์ที่มีอยู่ อุปกรณ์ต้องให้ความเข้ากันได้กับดาวปลายทางก่อนสั่ง Follow |
| CampState | รางวัลเควสต์และของในคลังรับได้ครั้งเดียว เก็บสถานะค่ายข้ามเที่ยวและโหลดเซฟ |
| SaveV1 | ถ้าอ่าน schema version ไม่รู้จักให้แจ้งข้อผิดพลาดและรักษาไฟล์เดิมไว้ ถ้า inventory เต็มให้ของที่ยังเก็บไม่ได้คงอยู่ใน Beacon สถานะ Critical/Pod ต้องมีดาวและตำแหน่ง ส่วน Critical เก็บเวลาคงเหลือ |

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "STARLiT data contracts",
  "oneOf": [
    {
      "$ref": "#/$defs/Item"
    },
    {
      "$ref": "#/$defs/Recipe"
    },
    {
      "$ref": "#/$defs/Station"
    },
    {
      "$ref": "#/$defs/Creature"
    },
    {
      "$ref": "#/$defs/Egg"
    },
    {
      "$ref": "#/$defs/PetSkill"
    },
    {
      "$ref": "#/$defs/PetGear"
    },
    {
      "$ref": "#/$defs/Planet"
    },
    {
      "$ref": "#/$defs/CampState"
    },
    {
      "$ref": "#/$defs/SaveV1"
    }
  ],
  "$defs": {
    "Stack": {
      "type": "object",
      "required": [
        "item_id",
        "count"
      ],
      "properties": {
        "item_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "count": {
          "type": "integer",
          "minimum": 1
        }
      },
      "additionalProperties": false
    },
    "Vector3": {
      "type": "array",
      "minItems": 3,
      "maxItems": 3,
      "items": {
        "type": "number"
      }
    },
    "Item": {
      "type": "object",
      "required": [
        "id",
        "name",
        "kind",
        "max_stack"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "name": {
          "type": "string",
          "minLength": 1
        },
        "kind": {
          "enum": [
            "resource",
            "tool",
            "consumable"
          ]
        },
        "max_stack": {
          "type": "integer",
          "minimum": 1
        }
      },
      "additionalProperties": false
    },
    "Recipe": {
      "type": "object",
      "required": [
        "id",
        "station_id",
        "inputs",
        "output",
        "duration_ms"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "station_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "inputs": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/Stack"
          }
        },
        "output": {
          "$ref": "#/$defs/Stack"
        },
        "duration_ms": {
          "type": "integer",
          "minimum": 0
        }
      },
      "additionalProperties": false
    },
    "Station": {
      "type": "object",
      "required": [
        "id",
        "name",
        "kind",
        "power_per_cycle"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "name": {
          "type": "string",
          "minLength": 1
        },
        "kind": {
          "enum": [
            "craft",
            "battery",
            "incubator"
          ]
        },
        "power_per_cycle": {
          "type": "integer",
          "minimum": 0
        }
      },
      "additionalProperties": false
    },
    "Creature": {
      "type": "object",
      "required": [
        "id",
        "name",
        "native_planet_id",
        "compatible_environments",
        "skill_ids",
        "max_hp"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "name": {
          "type": "string",
          "minLength": 1
        },
        "native_planet_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "compatible_environments": {
          "type": "array",
          "items": {
            "type": "string",
            "pattern": "^[a-z][a-z0-9_]*$"
          }
        },
        "skill_ids": {
          "type": "array",
          "items": {
            "type": "string",
            "pattern": "^[a-z][a-z0-9_]*$"
          }
        },
        "max_hp": {
          "type": "integer",
          "minimum": 1
        }
      },
      "additionalProperties": false
    },
    "Egg": {
      "type": "object",
      "required": [
        "id",
        "creature_id",
        "hatch_ms",
        "variants"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "creature_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "hatch_ms": {
          "type": "integer",
          "minimum": 1
        },
        "variants": {
          "type": "array",
          "items": {
            "type": "object",
            "required": [
              "trait_id",
              "weight"
            ],
            "properties": {
              "trait_id": {
                "type": "string",
                "pattern": "^[a-z][a-z0-9_]*$"
              },
              "weight": {
                "type": "integer",
                "minimum": 1
              }
            },
            "additionalProperties": false
          }
        }
      },
      "additionalProperties": false
    },
    "PetSkill": {
      "type": "object",
      "required": [
        "id",
        "name",
        "role",
        "max_level",
        "cooldown_ms"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "name": {
          "type": "string",
          "minLength": 1
        },
        "role": {
          "enum": [
            "follow",
            "work"
          ]
        },
        "max_level": {
          "type": "integer",
          "minimum": 1
        },
        "cooldown_ms": {
          "type": "integer",
          "minimum": 0
        }
      },
      "additionalProperties": false
    },
    "PetGear": {
      "type": "object",
      "required": [
        "id",
        "recipe_id",
        "supported_environments"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "recipe_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "supported_environments": {
          "type": "array",
          "items": {
            "type": "string",
            "pattern": "^[a-z][a-z0-9_]*$"
          }
        }
      },
      "additionalProperties": false
    },
    "Planet": {
      "type": "object",
      "required": [
        "id",
        "name",
        "environment_id",
        "biome_id",
        "landing_scene",
        "nests"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "name": {
          "type": "string",
          "minLength": 1
        },
        "environment_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "biome_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "landing_scene": {
          "type": "string",
          "minLength": 1
        },
        "nests": {
          "type": "array",
          "items": {
            "type": "object",
            "required": [
              "id",
              "egg_id",
              "drop_probability"
            ],
            "properties": {
              "id": {
                "type": "string",
                "pattern": "^[a-z][a-z0-9_]*$"
              },
              "egg_id": {
                "type": "string",
                "pattern": "^[a-z][a-z0-9_]*$"
              },
              "drop_probability": {
                "type": "number",
                "minimum": 0,
                "maximum": 1
              }
            },
            "additionalProperties": false
          }
        }
      },
      "additionalProperties": false
    },
    "CampState": {
      "type": "object",
      "required": [
        "camp_id",
        "disposition",
        "generator_online",
        "cache_looted",
        "quest_completed"
      ],
      "properties": {
        "camp_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "disposition": {
          "enum": [
            "neutral",
            "friendly",
            "hostile",
            "abandoned"
          ]
        },
        "generator_online": {
          "type": "boolean"
        },
        "cache_looted": {
          "type": "boolean"
        },
        "quest_completed": {
          "type": "boolean"
        }
      },
      "additionalProperties": false
    },
    "PetInstance": {
      "type": "object",
      "required": [
        "instance_id",
        "creature_id",
        "level",
        "xp",
        "hp",
        "gear_id",
        "status",
        "skill_levels",
        "incident"
      ],
      "properties": {
        "instance_id": {
          "type": "string",
          "pattern": "^[A-Za-z0-9_-]+$"
        },
        "creature_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "level": {
          "type": "integer",
          "minimum": 1
        },
        "xp": {
          "type": "integer",
          "minimum": 0
        },
        "hp": {
          "type": "integer",
          "minimum": 0
        },
        "gear_id": {
          "anyOf": [
            {
              "type": "string",
              "pattern": "^[a-z][a-z0-9_]*$"
            },
            {
              "type": "null"
            }
          ]
        },
        "status": {
          "enum": [
            "ship",
            "following",
            "working",
            "in_pod",
            "critical",
            "recovering",
            "dead"
          ]
        },
        "skill_levels": {
          "type": "object",
          "propertyNames": {
            "type": "string",
            "pattern": "^[a-z][a-z0-9_]*$"
          },
          "additionalProperties": {
            "type": "integer",
            "minimum": 1
          }
        },
        "incident": {
          "anyOf": [
            {
              "type": "null"
            },
            {
              "type": "object",
              "required": [
                "planet_id",
                "position",
                "remaining_ms"
              ],
              "properties": {
                "planet_id": {
                  "type": "string",
                  "pattern": "^[a-z][a-z0-9_]*$"
                },
                "position": {
                  "$ref": "#/$defs/Vector3"
                },
                "remaining_ms": {
                  "type": [
                    "integer",
                    "null"
                  ],
                  "minimum": 0
                }
              },
              "additionalProperties": false
            }
          ]
        }
      },
      "additionalProperties": false
    },
    "Beacon": {
      "type": "object",
      "required": [
        "id",
        "planet_id",
        "position",
        "loot"
      ],
      "properties": {
        "id": {
          "type": "string",
          "pattern": "^[A-Za-z0-9_-]+$"
        },
        "planet_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "position": {
          "$ref": "#/$defs/Vector3"
        },
        "loot": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/Stack"
          }
        }
      },
      "additionalProperties": false
    },
    "SaveV1": {
      "type": "object",
      "required": [
        "schema_version",
        "difficulty",
        "planet_id",
        "player_location",
        "player_position",
        "carried",
        "stored",
        "player_level",
        "unsynced_xp",
        "pets",
        "beacon",
        "camps",
        "ship_battery_units",
        "day_elapsed_ms"
      ],
      "properties": {
        "schema_version": {
          "const": 1
        },
        "difficulty": {
          "enum": [
            "standard",
            "hardcore"
          ]
        },
        "planet_id": {
          "type": "string",
          "pattern": "^[a-z][a-z0-9_]*$"
        },
        "player_location": {
          "enum": [
            "ship",
            "planet"
          ]
        },
        "player_position": {
          "$ref": "#/$defs/Vector3"
        },
        "carried": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/Stack"
          }
        },
        "stored": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/Stack"
          }
        },
        "player_level": {
          "type": "integer",
          "minimum": 1
        },
        "unsynced_xp": {
          "type": "integer",
          "minimum": 0
        },
        "pets": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/PetInstance"
          }
        },
        "beacon": {
          "anyOf": [
            {
              "$ref": "#/$defs/Beacon"
            },
            {
              "type": "null"
            }
          ]
        },
        "camps": {
          "type": "array",
          "items": {
            "$ref": "#/$defs/CampState"
          }
        },
        "ship_battery_units": {
          "type": "integer",
          "minimum": 0
        },
        "day_elapsed_ms": {
          "type": "integer",
          "minimum": 0
        }
      },
      "additionalProperties": false
    }
  }
}
```

## 3. พรอมป์ Claude Code · เฟส 1A

```text
คุณกำลังทำ STARLiT เฟส 1A ใน Godot 4 + GDScript + Compatibility Renderer
ตรวจ project.godot, AGENTS.md และโครงสร้าง repo ก่อนแก้ ถ้ามีงานเดิมให้ต่อจากงานนั้น ระบุเวอร์ชัน Godot ที่ใช้จริง หลีกเลี่ยง dependency เพิ่มถ้าระบบเดิมรองรับ
สร้างฉาก greybox ที่เปิดเล่นได้เมื่อ Run Project มีลานกำแพง ทางลาดเชื่อมพื้นสองระดับ และศัตรูหุ่นทดสอบหนึ่งตัว ใช้ placeholder และไฟฉายจริงจาก SpotLight3D
ทำ CharacterBody3D เคลื่อนที่ WASD แบบสัมพันธ์กับกล้องและ normalize แนวทแยง Dash ใช้ cooldown แยกทิศเดินจากทิศเล็ง และรองรับเมาส์ 360° ใช้ raycast จากกล้องหาพื้นจริงเพื่อรองรับทางลาด ส่วนการตรวจโดนเป้าหมายให้ตรวจแนวจากต้นทางอาวุธและทดสอบการบังด้วยกำแพง
กล้องเริ่ม Orthographic มุมประมาณ 45 องศา กล้องเคลื่อนต่อเนื่องเมื่อขึ้นทางลาด ใช้กลไกเล็งและปรับกล้องแยกกันเพื่อทวนปัญหาได้
Acceptance: เดินและ Dash ขึ้นลงลาดซ้ำได้โดยไม่ตกผ่านพื้น เดินทแยงไม่เร็วกว่าแนวตรง เล็งได้รอบตัวทั้งสองระดับ ยิงโดนหุ่นเมื่อทางโล่งและไม่ยิงทะลุกำแพง ลำแสงทดสอบได้ในพื้นที่มืด
เพิ่มการทดสอบ headless สำหรับ normalize input, cooldown และ raycast/การบังตามที่ฉากรองรับ และเขียนขั้นตอนทดสอบด้วยมือสำหรับเว็บ การตอบสนองเมาส์ เงา และการข้ามทางลาด
รันตามชื่อ executable ที่ติดตั้งจริง
  godot --headless --path . --editor --import
  godot --headless --path . --script res://tests/run_tests.gd
หากมี export templates และ preset ชื่อ Web ให้ mkdir -p build/web แล้วรัน
  godot --headless --path . --export-release "Web" build/web/index.html
เปิด build ผ่าน HTTP และทดสอบการควบคุมจริง หากมี Windows preset ให้ export แล้วแยกผล export จากผลทดสอบบน Windows จริง
สรุปไฟล์ที่แก้ คำสั่ง ผลที่ทดสอบจริง และข้อจำกัดที่พบ หยุดเมื่อฉาก 1A พร้อมตรวจรับ ก่อนเพิ่มระบบเฟสถัดไป
```

## 4. พรอมป์ Claude Code · เฟส 1B

```text
ต่อจาก STARLiT เฟส 1A ใช้ตัวควบคุม กล้อง ระบบ collision และฉาก/แนวทางใน repo เดิม ทำเดโม 15–20 นาทีบนดาวป่าหนึ่งโซน ขนาดพอให้ลงสำรวจ กลับยาน แล้วลองอีกรอบ
เพิ่มแร่สองชนิด ยานหนึ่งลำ สถานีแบตเตอรี่หนึ่งจุด สัตว์เรืองแสงหนึ่งตัว และเส้นทางมืดหนึ่งทาง แยกหลังคายานเป็น Visual ที่ซ่อนหรือเฟดเมื่อเข้ายาน โดยประตูและพื้นยังชนตามเดิม
ให้ผู้เล่นตั้งบทบาทสัตว์บนยาน:
- Follow: ส่องทางลัดมืดและตามผู้เล่น สถานีหยุดผลิตขณะสัตว์ออกสำรวจ
- Work: สัตว์อยู่บนยานและสถานีผลิตแบตเตอรี่ตามเวลาเกมโดยมีเพดาน ผู้เล่นใช้แบตเตอรี่กับไฟฉายและใช้เส้นทางสำรองได้
เพิ่มคลังยานและสูตรใช้งานหนึ่งสูตร เมื่อผู้เล่นตายแบบ Standard ให้ฟื้นที่ยานพร้อมเครื่องมือพื้นฐาน ย้ายทรัพยากรภาคสนามลง Beacon ตามดาวและพิกัด หากสัตว์ที่พามาด้วยยังรอด ให้กู้จาก Pod ได้โดยไม่ต้องมีสัตว์อีกตัว
เพื่อทดสอบเดโม ให้มี Beacon เดียว หากยังมีกล่องเดิมและผู้เล่นตายอีก ให้รักษากล่องเดิมไว้และเก็บทรัพยากรรอบหลังไว้ในกระเป๋าที่ฟื้นบนยาน กำหนดกติกานี้ชัดในข้อความแจ้งเตือน
ใช้ SaveV1 ตรวจ ID และ schema version ก่อนใช้ข้อมูล เก็บสถานะ Beacon, Pod, สัตว์, คลัง, ผลผลิตสถานี และเวลาเกม เมื่อกู้ Beacon อัปเดตของที่เหลือและ inventory ในธุรกรรมเซฟเดียวกัน ทดสอบเซฟจากเว็บและการโหลด Windows แยกกัน
Acceptance: เล่นครบสองเที่ยวโดยเลือกต่างบทบาทแล้วเห็นผลจริง กลับยาน เก็บของ คราฟต์ ตาย กู้ Beacon และช่วยสัตว์ได้ ต่อให้กระเป๋าเต็มหรือเซฟแล้วเปิดใหม่ การกู้ไม่แจกของซ้ำ
ทดสอบ headless ด้วย godot --headless --path . --script res://tests/run_tests.gd พร้อมเพิ่ม fixtures สำหรับสลับบทบาท, ผลผลิตมีเพดาน, ตายซ้ำ, กู้สัตว์, inventory เต็ม และเซฟเสีย
ทำคู่มือ playtest 5 คน เป้าหมาย 4/5 กลับยานได้และ 3/5 อธิบาย Follow/Work ได้ด้วยคำพูดตัวเอง
เตรียม ID และสัญญาข้อมูลสำหรับรัง ตู้ฟัก อุปกรณ์ และสถานะสัตว์ เฟสนี้ส่งมอบวงจรเดโมก่อน
รายงานคำสั่งจริง ผลทดสอบ แพลตฟอร์มที่รันจริง และข้อจำกัด
```

### งานต่อยอดในเฟส 2

- เริ่มดาวที่สองหนึ่งดวงกับข้อกำหนดการหายใจหนึ่งแบบ UI แสดงเหตุผลที่สัตว์ลงดาวไม่ได้และอุปกรณ์ที่ต้องใช้ มีทางไปหาแร่หรือใช้สัตว์ท้องถิ่นได้
- เพิ่มมินิบอสตัวแม่หนึ่งรัง ไข่หนึ่งสายพันธุ์ ตู้ฟักหนึ่งช่อง และระบบจ่ายพลังงานเพื่อเร่งฟัก ลองเปรียบเทียบดรอปไข่แบบสุ่มกับแบบการันตีไข่ใบแรกก่อนล็อกอัตรา
- เพิ่ม XP และอัปสกิลของสัตว์หนึ่งขั้น ทดสอบ Critical เริ่มที่ 25 วินาทีภายในกรอบ 20–30 วินาที Standard ส่งกลับ Pod อัตโนมัติและเสีย XP บางส่วน ส่วน Hardcore ตายถาวรเมื่อหมดเวลาหรือถอนตัวทิ้งไว้ ทดสอบตอนผู้เล่นตายระหว่างช่วยสัตว์และตอนโหลดเซฟกลางเหตุการณ์
- เพิ่มค่ายเร่ร่อนหนึ่งค่ายที่มีทางอ้อม ทำภารกิจ ค้า และปล้นได้ เก็บผลข้ามเที่ยว และตรวจว่าไม่ตัดทางกู้ Beacon

## 5. Asset Checklist

ตัวเลขเป็นค่าตั้งต้นสำหรับเทสต์ในกล้องเดียวกัน ใช้ PNG โปร่งใสที่ภาพต้นฉบับและอัปเดตสเกลจากฉากเทสต์ก่อนผลิตหลายชิ้น

| เฟส | Asset | ขนาดเริ่มต้นและ pivot |
|---|---|---|
| 1A | ลาน ทางลาด กำแพง นักสำรวจและศัตรูทดสอบ | สร้างจาก primitive ใน Godot เทียบความสูงตัวละคร 1.7 ม. ใช้จุดยืนกลางระหว่างเท้าบนพื้น |
| 1B | นักสำรวจ สัตว์เรืองแสง ศัตรูหนึ่งชนิด | PNG ต่อเฟรม 256×256 มุมหน้า/หลังและด้านข้างแบบกลับภาพเมื่อเหมาะ จุดยืนตรงกลางล่างใช้ตำแหน่งเดียวกันทุกเฟรม สัตว์ลอยใช้ offset แยก |
| 1B | ยาน หลังคา ทางลาด สถานี แร่สองชนิด Beacon และ Pod | พร็อพ upright เริ่ม 512×512 ถ้าใช้สไปรต์ วาง pivot กลางฐาน ใช้ mesh ง่ายสำหรับโครงยานและทางลาด แยกหลังคาเป็นชิ้นสลับการแสดงผลได้ |
| 1B | HUD ไอคอนสถานี/แบตเตอรี่/สัตว์และโลโก้ STARLiT | ไอคอนเริ่ม 128×128 มีระยะขอบและทดสอบตอนย่อ ใช้โลโก้ดาวมิ้นต์บน i ตามภาพอ้างอิง |
| 2 | ตัวแม่ รัง ไข่ ตู้ฟักและอุปกรณ์หายใจ | พร็อพรัง 512×512 และไอคอนไข่ 128×128 ใช้ตำแหน่ง interaction แยกจากรูป ทดสอบ silhouette ตัวแม่จากกล้องจริง |
| 3 | โมเดล GLB ของยาน หลังคา สถานีหลัก และสัตว์นำร่อง | ใช้หน่วยเมตร แกน Y ขึ้นใน Godot จุดยืน/จุดยึดตรงกับฉากเดิม หลังคาแยก mesh ส่งออกจาก Blender แล้วตรวจสเกล วัสดุ แสง และ animation ในฉากเล่นจริง |

## แหล่งอ้างอิง

- [Gemini · STARLiT Master Brief](https://share.gemini.google/cv0PTJCnZVmm)
- [STARLiT Project Brief v0.3 และภาพอ้างอิง](https://chatgpt.com/library?file_id=libfile_30f139a686b08191b409bd2df346ed6b&account_id=personal)
- [Godot · Exporting for the Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
- [Godot · Command line tutorial](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)
