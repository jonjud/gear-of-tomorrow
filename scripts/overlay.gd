# ชั้นบนสุด: ป้ายทิศ+ความเร็วของทุกเฟือง และวงเน้นชิ้นที่กำลังดู
extends Node2D

const INK := Color("1f3a5f")
const PAPER := Color("fbf5e6")
const BLUE := Color("2f6fd0")
const RED := Color("a8322a")

var board

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	var cell : float = board.cell
	for part in board.get_unique_parts():
		if not part.is_source_connecting:
			continue
		var footprint : Vector2i = part.data.get_footprint(part.rot)
		var spots : Array = []
		if part.data.is_compound: # สองฝั่งหมุนเท่ากัน ติดป้ายเดียวพอ
			spots.append(Vector2(part.origin_cell) * cell + Vector2(cell / 2.0, cell))
		else:
			spots.append(Vector2(part.origin_cell) * cell + Vector2(footprint.x * cell / 2.0, footprint.y * cell))
		for spot in spots:
			_tag(spot + Vector2(0, -10), part)

	var seen = board.inspected
	if is_instance_valid(seen) and not board.has_gear_conflict:
		_ring(seen, BLUE)
		if is_instance_valid(seen.driver):
			var a := _center(seen.driver)
			var b := _center(seen)
			var dir := (b - a).normalized()
			draw_line(a, b - dir * 18, BLUE, 4.0)
			draw_colored_polygon(PackedVector2Array([b - dir * 8, b - dir * 22 + dir.orthogonal() * 8, b - dir * 22 - dir.orthogonal() * 8]), BLUE)
	for part in board.jam_pair:
		if is_instance_valid(part):
			_ring(part, RED)

func _center(part) -> Vector2:
	return (Vector2(part.origin_cell) + Vector2(part.data.get_footprint(part.rot)) / 2.0) * board.cell

func _ring(part, color : Color) -> void:
	var area := Rect2(Vector2(part.origin_cell) * board.cell, Vector2(part.data.get_footprint(part.rot)) * board.cell)
	draw_rect(area.grow(-1), color, false, 4.0)

func _tag(center : Vector2, part) -> void:
	var rect := Rect2(center - Vector2(29, 9), Vector2(58, 18))
	var color := RED if part.is_conflicting else INK
	draw_rect(rect, PAPER)
	draw_rect(rect, color, false, 1.5)
	if part.is_conflicting:
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 14), "JAM", HORIZONTAL_ALIGNMENT_CENTER, 58, 13, color)
		return
	# ลูกศรโค้งบอกทิศ
	var c := rect.position + Vector2(10, 9)
	var sweep := TAU * 0.72 * (1.0 if part.is_cw else -1.0)
	var end := -PI / 2.0 + sweep
	draw_arc(c, 5.0, -PI / 2.0, end, 16, color, 1.8, true)
	var tip := c + Vector2.from_angle(end) * 5.0
	var forward := Vector2.from_angle(end + PI / 2.0 * signf(sweep))
	draw_colored_polygon(PackedVector2Array([tip + forward * 4, tip + forward.orthogonal() * 3.5, tip - forward.orthogonal() * 3.5]), color)
	var rpm := str(snappedf(part.rotating_velocity, 0.01)).trim_suffix(".0")
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(19, 14), rpm, HORIZONTAL_ALIGNMENT_CENTER, 37, 13, color)
