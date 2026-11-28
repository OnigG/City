# ย่านรุ่ง · Dawn District

เกมสร้างเมืองบนกริด 24 × 16 ช่อง ผู้เล่นเลือกว่าจะต่อสะพาน จัดรถเมล์ หรือใช้เที่ยวบินเพื่อเชื่อมบ้านกับงาน พร้อมดูผลต่อการเดินทางและงบเมือง

## เปิดเกม

เปิด `Pocket Borough/project.godot` ใน Godot 4.5 ขึ้นไปแล้วกด F5 หากต้องการทดลองผังสองแบบจากจุดตั้งต้นเดียวกัน ให้รันจากราก repository ด้วยคำสั่งด้านล่าง รอบลองเล่นจะเริ่มที่คุ้งน้ำ seed 107 โดยพักเวลาไว้

```sh
godot --path "Pocket Borough" -- --playtest
```

## สำหรับผู้พัฒนา

ซอร์สปัจจุบันอยู่ใน `Pocket Borough/scripts/` แผนที่ โมเดล ภาพ และเสียงอยู่ใน `Pocket Borough/assets/` เครื่องมือสร้างแอสเซ็ตอยู่ใน `tools/` ดูผังเป้าหมาย ตารางย้าย และเกณฑ์ตรวจแต่ละขั้นได้ใน [พิมพ์เขียว Clean Architecture](../docs/architecture/README.md)

รันจากราก repository หลัง import ทรัพยากรครั้งแรก

```sh
godot --headless --editor --path "Pocket Borough" --import
godot --headless --path "Pocket Borough" --script ../tests/transport.gd
godot --headless --path "Pocket Borough" --script ../tests/development.gd
godot --headless --path "Pocket Borough" --script ../tests/playtest.gd -- --playtest
```
