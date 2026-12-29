extends RefCounted
class_name LinkBuilder


static func build(parts: Dictionary, belts: Array = []) -> Array[Link]:
	var links: Array[Link] = []
	var owner := {}  # ช่อง -> ชิ้นที่กินช่องนั้น
	for anchor: Vector2i in parts:
		for x in parts[anchor].get("size", 1):
			for y in parts[anchor].get("size", 1):
				owner[anchor + Vector2i(x, y)] = anchor
	var done := {}
	for cell: Vector2i in owner:
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var a: Vector2i = owner[cell]
			var b: Vector2i = owner.get(cell + dir, a)
			if a == b or done.has([a, b]):
				continue
			var p: Dictionary = parts[a]
			var q: Dictionary = parts[b]
			if not (_has_port(p, dir) and _has_port(q, -dir)):
				continue
			if p.type == &"clutch" and q.type == &"clutch":
				continue
			done[[a, b]] = true
			# ฟัน = 8 x ขนาด : ความเร็วปลายทาง = ต้นทาง x ฟันต้น / ฟันปลาย
			var link := _make(a, b, -_teeth(p, dir), &"gear")
			link.ratio_den = _teeth(q, -dir)
			if p.type == &"rev":  # กลับแค่ฝั่งเดียว (ขวา/ล่าง)
				link.flip_row = p.row
			if p.type == &"two":
				link.boost_row = p.row
			if dir == Vector2i.RIGHT and p.type == &"diff":
				link.type = &"diff_out"
			elif dir == Vector2i.DOWN and (p.type == &"diff" or q.type == &"diff"):
				link.type = &"diff_in"
				if p.type == &"diff":  # ให้ a = ขาเข้า, b = ดิฟฯ
					link.a = b
					link.b = a
					link.ratio_num = -_teeth(q, -dir)
					link.ratio_den = 8
			if p.type == &"clutch":
				link.clutch_row = p.row
			elif q.type == &"clutch":
				link.clutch_row = q.row
			links.append(link)
	for belt in belts:
		links.append(_make(belt[0], belt[1], 1, &"wire" if parts[belt[0]].type == &"dynamo" else &"belt"))  # ทิศเดิม
	return links

const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

static func _has_port(part: Dictionary, dir: Vector2i) -> bool:
	if part.type in [&"clutch", &"rev", &"two"]:
		return (dir.x != 0) == (part.rot % 2 == 0)
	if part.type == &"diff":  # เข้าบน+ล่าง ออกขวา
		return dir != Vector2i.LEFT
	if part.type == &"worm":  # ออกทาง rot เข้าทางตั้งฉาก
		return dir == DIRS[part.rot] or dir == DIRS[(part.rot + 1) % 4]
	return true

static func _teeth(part: Dictionary, dir: Vector2i) -> int:
	if part.type == &"comp":
		return 16 if dir == DIRS[part.rot] else 8
	if part.type == &"worm":
		return 1 if dir == DIRS[part.rot] else 8  # ทด 8:1
	return 8 * part.get("size", 1)

static func _make(a: Vector2i, b: Vector2i, num: int, type: StringName) -> Link:
	var link := Link.new()
	link.a = a
	link.b = b
	link.ratio_num = num
	link.ratio_den = 1
	link.type = type
	return link
