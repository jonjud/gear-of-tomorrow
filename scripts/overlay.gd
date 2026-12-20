extends Node2D

const INK := Color("1f3a5f")
const PAPER := Color("fbf5e6")
const BRASS := Color("e0b84f")
const BLUE := Color("2f6fd0")
const RED := Color("a8322a")

var board

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	var seen = board.inspected
	if is_instance_valid(seen) and not board.has_gear_conflict and is_instance_valid(seen.driver):
		_link(seen.driver, seen) 
	_draw_hint_ghosts()
	var cell : float = board.cell
	for part in board.get_unique_parts():
		if part.is_source:
			_source_label(part)
	for part in board.get_unique_parts():
		if not part.is_source_connecting:
			continue
		var footprint : Vector2i = part.data.get_footprint(part.rot)
		var spots : Array = []
		if part.data.is_compound: 
			spots.append(Vector2(part.origin_cell) * cell + Vector2(cell / 2.0, cell))
		else:
			spots.append(Vector2(part.origin_cell) * cell + Vector2(footprint.x * cell / 2.0, footprint.y * cell))
		for spot in spots:
			_tag(spot + Vector2(0, -10), part)

	if is_instance_valid(seen) and not board.has_gear_conflict:
		_ring(seen, BLUE)
	for part in board.jam_pair:
		if is_instance_valid(part):
			_ring(part, RED)

# เส้นโยงแบบแบบแปลน: เส้นประทองเหลืองขอบหมึก ไหลจากเฟืองขับไปเฟืองตาม
func _link(from_part, to_part) -> void:
	for contact in board.get_contacts(to_part):
		if contact["gear"] != from_part:
			continue
		var a := _axle(from_part, contact["other_cell"])
		var b := _axle(to_part, contact["my_cell"])
		var dir := (b - a).normalized()
		var start := a + dir * 15.0 # เว้นตัวเลขฟันตรงกลาง
		var tip := b - dir * 14.0
		var neck := tip - dir * 11.0
		var side := dir.orthogonal()
		draw_line(start, neck, PAPER, 7.0, true)
		draw_line(start, neck, INK, 5.0, true)
		var length := start.distance_to(neck)
		var d := fmod(Time.get_ticks_msec() / 60.0, 12.0) - 12.0
		while d < length:
			if d + 7.0 > 0.0:
				draw_line(start + dir * maxf(d, 0.0), start + dir * minf(d + 7.0, length), BRASS, 2.5, true)
			d += 12.0
		var head := PackedVector2Array([tip, neck + side * 7.0, neck + dir * 3.0, neck - side * 7.0])
		draw_colored_polygon(head, BRASS)
		head.append(tip)
		draw_polyline(head, INK, 1.5, true)
		draw_circle(start, 5.0, INK)
		draw_circle(start, 2.5, BRASS)
		return

# จุดแกนของเฟืองฝั่งที่แตะกัน (เฟืองประกอบมีสองแกน)
func _axle(part, touch_cell : Vector2i) -> Vector2:
	if part.data.is_compound:
		return (Vector2(touch_cell) + Vector2(0.5, 0.5)) * board.cell
	return (Vector2(part.origin_cell) + Vector2(part.data.get_footprint(part.rot)) / 2.0) * board.cell

func _ring(part, color : Color) -> void:
	var area := Rect2(Vector2(part.origin_cell) * board.cell, Vector2(part.data.get_footprint(part.rot)) * board.cell)
	draw_rect(area.grow(-1), color, false, 4.0)

func _tag(center : Vector2, part) -> void:
	var rect := Rect2(center - Vector2(26, 9), Vector2(52, 18))
	var color := RED if part.is_conflicting else INK
	draw_rect(rect, PAPER)
	draw_rect(rect, color, false, 1.5)
	if part.is_conflicting:
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 14), tr("JAM"), HORIZONTAL_ALIGNMENT_CENTER, 52, 13, color)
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
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(18, 14), rpm, HORIZONTAL_ALIGNMENT_CENTER, 33, 13, color)

# ป้ายทองเหลืองเขียนว่า SOURCE เหนือเฟืองต้นทาง (ถ้าชิดขอบบนให้ย้ายไปไว้ใต้เฟือง)
func _source_label(part) -> void:
	var cell : float = board.cell
	var footprint : Vector2i = part.data.get_footprint(part.rot)
	var text : String = tr("SOURCE")
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12
	var top := Vector2(part.origin_cell) * cell
	var cx := top.x + footprint.x * cell / 2.0
	var y := top.y - 15 if part.origin_cell.y > 0 else top.y + footprint.y * cell + 3
	var rect := Rect2(cx - w / 2.0, y, w, 14)
	draw_rect(rect, BRASS)
	draw_rect(rect, INK, false, 1.5)
	draw_string(font, Vector2(rect.position.x, y + 11), text, HORIZONTAL_ALIGNMENT_CENTER, w, 11, INK)

# เงาโปร่งแสงของชิ้นที่ควรวาง (เฉลย) หายไปเองเมื่อผู้เล่นวางตรงตำแหน่ง
func _draw_hint_ghosts() -> void:
	var cell : float = board.cell
	var pulse := 0.34 + 0.12 * sin(Time.get_ticks_msec() / 350.0)
	for hint in board.hint_pieces:
		if board.hint_piece_done(hint):
			continue
		var data : PartData = hint["data"]
		var origin := Vector2(hint["cell"]) * cell
		var size := Vector2(data.get_footprint(hint["rot"])) * cell
		Hud.draw_piece(self, data, hint["rot"], origin, cell, pulse)
		var rect := Rect2(origin, size).grow(-2)
		draw_rect(rect, Color(BRASS, 0.10))
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(BRASS, 0.95), 2.0, 6.0)
