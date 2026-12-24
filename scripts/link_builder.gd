extends RefCounted
class_name LinkBuilder


static func build(parts: Dictionary, belts: Array = []) -> Array[Link]:
	var links: Array[Link] = []
	for cell: Vector2i in parts:
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var other: Vector2i = cell + dir
			if not parts.has(other):
				continue
			var p: Dictionary = parts[cell]
			var q: Dictionary = parts[other]
			if not (_has_port(p, dir) and _has_port(q, dir)):
				continue
			if p.type == &"clutch" and q.type == &"clutch":
				continue  # ต้นแบบยังไม่ให้คลัตช์ต่อกันเอง
			var link := _make(cell, other, -1, &"gear")
			if p.type == &"clutch":
				link.clutch_row = p.row
			elif q.type == &"clutch":
				link.clutch_row = q.row
			links.append(link)
	for belt in belts:
		links.append(_make(belt[0], belt[1], 1, &"belt"))  # ทิศเดิม
	return links

static func _has_port(part: Dictionary, dir: Vector2i) -> bool:
	if part.type != &"clutch":
		return true
	return (dir.x != 0) == (part.rot % 2 == 0)  # rot คู่ = แนวนอน

static func _make(a: Vector2i, b: Vector2i, num: int, type: StringName) -> Link:
	var link := Link.new()
	link.a = a
	link.b = b
	link.ratio_num = num
	link.ratio_den = 1
	link.type = type
	return link
