# STARLiT Phase 1A · Claude Start Pack

## เริ่มจากมือถือ
1. ดาวน์โหลด ZIP นี้ เก็บไว้ใน repo GitHub ส่วนตัวของ STARLiT หรือส่งเข้า Cloud session หากช่องทางที่ใช้รองรับไฟล์แนบ ZIP อยู่ใน repo เพียงชั่วคราวได้ เมื่อแตกแล้วให้ commit ไฟล์ที่ใช้งานจริง
2. เปิด Claude Code Cloud กับ repo เดียวกัน แล้วส่งข้อความด้านล่าง หาก Claude ยังไม่เห็นไฟล์ ให้ตรวจว่าไฟล์ ZIP อยู่ใน branch ที่ session เปิด

> เปิดไฟล์ STARLiT-Phase-1A-Claude-Start-Pack.zip และแตกในไดเรกทอรีงานของ repo นี้ ตรวจ README.md, ASSET-GUIDE-TH.md และ asset_manifest.json จากนั้นลงมือทำตาม CLAUDE-PROMPT-TH.md ทุกหัวข้อทีละขั้น เริ่มที่เฟส 1A แล้วส่ง Pull Request พร้อมผลทดสอบจริง

| ไฟล์ | ใช้ทำอะไร |
|---|---|
| CLAUDE-PROMPT-TH.md | พรอมป์เต็ม กติกาการเล่น ตัวเลขฉาก เกณฑ์ตรวจรับและขั้นตอนส่งงาน |
| ASSET-GUIDE-TH.md | ภาพแต่ละชิ้น, การผูกแอนิเมชัน, pivot และลำดับการใช้ไฟล์ |
| asset_manifest.json | รายชื่อ PNG พิกัด pivot เวลาเฟรม ลูป และคีย์ state สำหรับสร้าง SpriteFrames |
| assets/frames | PNG RGBA แยกเฟรมพร้อมนำเข้า 32 ไฟล์ |
| assets/source-sheets | ภาพต้นฉบับจัดช่องสี่คอลัมน์สองแถว แยกนักสำรวจ ท่าเสริม ศัตรู และ VFX |
| previews | GIF ตัวอย่างการเล่นเฟรมและภาพรวมเฟรมบนพื้นเข้ม |
| references | ทิศทางภาพฉาก ชิ้นส่วนลาน ภาพทดสอบไฟฉาย และโลโก้ |

ขอบเขตงานคือ 1A ห้องทดสอบการควบคุมและต่อสู้เบื้องต้น ใช้ prefab/primitives ใน Godot สำหรับพื้น ทางลาด กำแพง และแพลตฟอร์ม ส่วนยาน สัตว์ Follow/Work และระบบกู้ของอยู่ใน 1B ชุดนี้เป็นสเปกและภาพสำหรับสร้างโปรเจกต์ใน Claude Code
