extends RefCounted
class_name LinkBuilder

# ตอนนี้รองรับเฉพาะเฟืองเล็ก (1 ช่อง 8 ฟัน)
static func from_small_gears(gears: Dictionary) -> Array[Link]:
	var links: Array[Link] = []
	for cell: Vector2i in gears:
		# มองแค่ขวากับล่าง แต่ละคู่จะได้ Link เดียว
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var other: Vector2i = cell + dir
			if gears.has(other):
				var link := Link.new()
				link.a = cell
				link.b = other
				link.ratio_num = -1  # กลับทิศ ความเร็วเท่าเดิม
				link.ratio_den = 1
				link.type = &"gear"
				links.append(link)
	return links
