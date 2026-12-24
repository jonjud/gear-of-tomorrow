class_name Board
extends RefCounted

const SIZE := Vector2i(8, 6)
var parts := {}    # ของที่กินช่อง
var belts := []    # [[a, b], ...]
var blocked := {}  # กำแพง เป้าหมาย

func place(cell: Vector2i, type: StringName, rot := 0, row := -1) -> bool:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(cell):
		return false
	if parts.has(cell) or blocked.has(cell):
		return false
	var part := {"type": type, "rot": rot, "row": row}
	if type == &"clutch":
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Dictionary = parts.get(cell + dir, {})
			if q.get("type") == &"clutch" and LinkBuilder._has_port(part, dir) and LinkBuilder._has_port(q, dir):
				return false
	parts[cell] = part
	return true

func remove(cell: Vector2i) -> void:
	parts.erase(cell)
	belts = belts.filter(func(b): return not cell in b)

func add_belt(a: Vector2i, b: Vector2i) -> bool:
	for c in [a, b]:
		if parts.get(c, {}).get("type") != &"pulley":
			return false
	var d := b - a
	var length := absi(d.x) + absi(d.y)
	if (d.x != 0 and d.y != 0) or length < 2 or length > 6:
		return false
	var mine := _cells(a, b)
	for belt in belts:
		if a in belt or b in belt:  # รอกละ 1 สาย
			return false
		for c in _cells(belt[0], belt[1]):
			if c in mine:  # สายตัดหรือทับกัน
				return false
	belts.append([a, b])
	return true

func links() -> Array[Link]:
	var turning := {}
	for cell in parts:
		if parts[cell].type not in [&"rod", &"drum"]:
			turning[cell] = parts[cell]
	return LinkBuilder.build(turning, belts)

func _cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [a]
	while cells[-1] != b:
		cells.append(cells[-1] + (b - a).sign())
	return cells
