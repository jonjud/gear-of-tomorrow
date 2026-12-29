class_name Board
extends RefCounted

const SIZE := Vector2i(8, 6)
const MAX_ROWS := 3
const NO_LEVER := MAX_ROWS  # แถวว่าง คลัตช์ตัดตลอด
var parts := {}
var belts := []
var levers := []            # [{"clutch": ช่อง, "cells": ทางก้าน}]
var blocked := {}

func place(cell: Vector2i, type: StringName, rot := 0, row := -1) -> bool:
	var n: int = {&"gear2": 2, &"gear3": 3}.get(type, 1)
	for x in n:
		for y in n:
			var at := cell + Vector2i(x, y)
			if not Rect2i(Vector2i.ZERO, SIZE).has_point(at) or blocked.has(at) or owner_of(at) != Vector2i(-1, -1):
				return false
	if type == &"drum" and drum_cell() != Vector2i(-1, -1):
		return false  # มีได้กระบอกเดียว
	var part := {"type": type, "rot": rot, "row": row, "size": n}
	if type in [&"clutch", &"rev", &"two"]:
		part.row = NO_LEVER
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Dictionary = parts.get(cell + dir, {})
			if q.get("type") == &"clutch" and LinkBuilder._has_port(part, dir) and LinkBuilder._has_port(q, dir):
				return false
	parts[cell] = part
	return true

# ช่องนี้เป็นของชิ้นไหน (คืนมุมบนซ้ายของชิ้น)
func owner_of(cell: Vector2i) -> Vector2i:
	for a: Vector2i in parts:
		if Rect2i(a, Vector2i.ONE * parts[a].size).has_point(cell):
			return a
	return Vector2i(-1, -1)

func drum_cell() -> Vector2i:
	for cell: Vector2i in parts:
		if parts[cell].type == &"drum":
			return cell
	return Vector2i(-1, -1)

func add_lever(clutch: Vector2i) -> bool:
	var drum := drum_cell()
	var part: Dictionary = parts.get(clutch, {})
	if drum == Vector2i(-1, -1) or part.get("type") not in [&"clutch", &"rev", &"two"] or part.row != NO_LEVER:
		return false
	var used := levers.map(func(l): return parts[l.clutch].row)
	var row := 0
	while row in used:
		row += 1
	if row >= MAX_ROWS:
		return false
	for corner in [Vector2i(clutch.x, drum.y), Vector2i(drum.x, clutch.y)]:
		var path := _path(drum, corner, clutch)
		if levers.all(func(l): return not path.any(func(c): return c in l.cells)):
			part.row = row
			levers.append({"clutch": clutch, "cells": path})
			return true
	return false

func remove(cell: Vector2i) -> void:
	var is_drum: bool = parts.get(cell, {}).get("type") == &"drum"
	for l in levers.duplicate():
		if is_drum or l.clutch == cell:
			parts[l.clutch].row = NO_LEVER
			levers.erase(l)
	parts.erase(cell)
	belts = belts.filter(func(b): return not cell in b)

# ลากเชื่อม: รอก=สายพาน, ดอกจอก=เพลา, จานโซ่=โซ่
func add_belt(a: Vector2i, b: Vector2i) -> bool:
	var kind: StringName = parts.get(a, {}).get("type", &"")
	if kind == &"dynamo":  # สายไฟ: ไดนาโม -> มอเตอร์ อ้อมอะไรก็ได้
		if parts.get(b, {}).get("type") != &"motor" or belts.any(func(l): return a in l or b in l):
			return false
		belts.append([a, b])
		return true
	if a == b or kind not in [&"pulley", &"bevel", &"sprocket"] or parts.get(b, {}).get("type") != kind:
		return false
	if [a, b] in belts or [b, a] in belts:
		return false
	if kind != &"sprocket":  # โซ่ลากเฉียงได้ ขับหลายจานได้
		var d := b - a
		var length := absi(d.x) + absi(d.y)
		if (d.x != 0 and d.y != 0) or length < 2 or (kind == &"pulley" and length > 6):
			return false
		var most := 1 if kind == &"pulley" else 2
		for end in [a, b]:
			if belts.filter(func(l): return end in l).size() >= most:
				return false
		var mine := _cells(a, b)
		for l in belts:
			if parts[l[0]].type in [&"sprocket", &"dynamo"]:
				continue
			for c in _cells(l[0], l[1]):
				if c in mine and not (c in l and (c == a or c == b)):
					return false
	belts.append([a, b])
	return true

func links() -> Array[Link]:
	var turning := {}
	for cell in parts:
		if parts[cell].type not in [&"rod", &"drum"]:
			turning[cell] = parts[cell]
	return LinkBuilder.build(turning, belts)

# ทางก้าน: ไม่นับช่องกระบอก
func _path(a: Vector2i, corner: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var at := a
	for goal: Vector2i in [corner, b]:
		while at != goal:
			at += (goal - at).sign()
			cells.append(at)
	return cells

func _cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [a]
	while cells[-1] != b:
		cells.append(cells[-1] + (b - a).sign())
	return cells
