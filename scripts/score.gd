class_name Score
extends RefCounted
# คะแนน 3 แกน (น้อย = ดี) นับเฉพาะของที่ผู้เล่นวางเอง ตัวเลขรอจูน

const PRICE := {&"gear": 1, &"gear2": 2, &"gear3": 3, &"cam": 2, &"cam1": 10, &"rod": 1,
	&"clutch": 2, &"rev": 3, &"two": 4, &"comp": 3, &"worm": 5, &"geneva": 6, &"diff": 12,
	&"pulley": 1, &"bevel": 1, &"sprocket": 1, &"dynamo": 1, &"motor": 1}  # ห้ามมีชิ้นไหนฟรี
const LINK_PRICE := {&"pulley": 8, &"bevel": 6, &"sprocket": 6, &"dynamo": 18}
const FRICTION := {&"gear2": 1.5, &"gear3": 2.0, &"worm": 4.0, &"diff": 3.0}
const BELTED_FRICTION := 0.5  # รอกลื่นกว่าเฉพาะตอนมีสายจริง
const PATH := "user://best2.cfg"

static func of(board: Board, locked: Array, speeds: Dictionary) -> Dictionary:
	var s := {"cost": 0.0, "area": 0.0, "friction": 0.0}
	for cell: Vector2i in board.parts:
		if cell in locked:
			continue
		var part: Dictionary = board.parts[cell]
		s.cost += PRICE.get(part.type, 0)
		s.area += part.size * part.size
		if speeds.has(cell):
			var belted: bool = part.type == &"pulley" and board.belts.any(func(l): return cell in l)
			s.friction += (BELTED_FRICTION if belted else FRICTION.get(part.type, 1.0)) * absf(float(speeds[cell][0]) / speeds[cell][1])
	for belt: Array in board.belts:
		if not (belt[0] in locked and belt[1] in locked):
			s.cost += LINK_PRICE[board.parts[belt[0]].type]
	for lever: Dictionary in board.levers:
		s.cost += 3 + lever.cells.size()  # แถวกระบอก + ก้านช่องละ 1
	return s

static func load_best(title: String) -> Dictionary:
	var file := ConfigFile.new()
	file.load(PATH)
	var best := {}
	for key: String in ["cost", "area", "friction"]:
		if file.has_section_key(title, key):
			best[key] = file.get_value(title, key)
	return best

# ดาวแยกทีละแกน: สถิติดีสุดถึงเป้าหรือยัง
static func stars(best: Dictionary, par: Array) -> Array[bool]:
	var out: Array[bool] = []
	for i in 3:
		var key: String = ["cost", "area", "friction"][i]
		out.append(best.has(key) and best[key] <= par[i] + 0.001)
	return out

# เก็บสถิติดีที่สุดแยกทีละแกน
static func save_best(title: String, now: Dictionary) -> Dictionary:
	var file := ConfigFile.new()
	file.load(PATH)  # ครั้งแรกยังไม่มีไฟล์ ไม่เป็นไร
	var best := {}
	for key: String in now:
		best[key] = minf(file.get_value(title, key, now[key]), now[key])
		file.set_value(title, key, best[key])
	file.save(PATH)
	return best
