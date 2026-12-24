extends Node2D

const CELL := 72
const SOURCE := Vector2i(0, 2)  # A3
var board := Board.new()

const SECONDS_PER_CYCLE := 4.0  # ต้นทางหมุน 1 รอบ
const TOOLS := {KEY_1: &"gear", KEY_2: &"cam", KEY_3: &"pulley", KEY_4: &"clutch", KEY_5: &"rod"}
const NONE := Vector2i(-1, -1)
var drag_from := NONE
var tool: StringName = &"gear"
var rot := 0
var time := 0.0

func _ready() -> void:
	position = Vector2(40, 40)
	board.place(SOURCE, &"source")
	for y in range(1, 5):
		board.blocked[Vector2i(3, y)] = &"wall"    # D2–D5
	board.blocked[Vector2i(7, 0)] = &"bell"        # H1
	board.blocked[Vector2i(7, 5)] = &"hammer"      # H6

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if TOOLS.has(event.keycode):
			tool = TOOLS[event.keycode]
		elif event.keycode == KEY_R:
			rot = (rot + 1) % 2
	elif event is InputEventMouseButton:
		var cell := Vector2i((get_local_mouse_position() / CELL).floor())
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				if drag_from != NONE:
					board.add_belt(drag_from, cell)  # ผิดกติกาจะไม่เกิดสาย
				drag_from = NONE
			elif board.parts.get(cell, {}).get("type") == &"pulley":
				drag_from = cell
			else:
				board.place(cell, tool, rot)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and cell != SOURCE:
			board.remove(cell)

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Board.SIZE * CELL), Color("f3e9d2"))
	for x in Board.SIZE.x:
		for y in Board.SIZE.y:
			draw_rect(Rect2(Vector2(x, y) * CELL, Vector2(CELL, CELL)), Color("1f3a5f"), false, 1.0)
	var speeds: Dictionary = Simulator.solve(SOURCE, board.links()).speeds
	for cell: Vector2i in board.parts:
		var color := Color("8a8a8a")      
		if cell == SOURCE:
			color = Color("7a2e2e")         
		elif speeds.has(cell):
			color = Color("c8a24a")        
		var angle := (cell.x + cell.y) % 2 * PI / 8  # เหลื่อมครึ่งฟัน ให้ขบกันพอดี
		if speeds.has(cell):
			var s: Array = speeds[cell]
			angle += TAU * time / SECONDS_PER_CYCLE * s[0] / s[1]
		var center := (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
		var part: Dictionary = board.parts[cell]
		if part.type == &"clutch":
			var dir := Vector2.RIGHT if part.rot == 0 else Vector2.DOWN
			draw_line(center - dir * CELL * 0.5, center + dir * CELL * 0.5, color, 14.0)
			draw_rect(Rect2(center - Vector2.ONE * CELL * 0.28, Vector2.ONE * CELL * 0.56), color)
		elif part.type == &"rod":
			var dir := Vector2.RIGHT if part.rot == 0 else Vector2.DOWN
			draw_line(center - dir * CELL * 0.5, center + dir * CELL * 0.5, Color("7a4a1f"), 10.0)
		else:
			_draw_gear(center, angle, color)
			if part.type == &"cam":
				var lobe := Vector2.from_angle(angle) * CELL * 0.38
				draw_line(center - lobe, center + lobe, Color("7a4a1f"), 18.0)
			elif part.type == &"pulley":
				draw_arc(center, CELL * 0.25, 0, TAU, 32, Color("1f3a5f"), 6.0)
	for cell: Vector2i in board.blocked:
		var pos := Vector2(cell) * CELL
		if board.blocked[cell] == &"wall":
			draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("5b4a3a"))
		else:
			draw_circle(pos + Vector2.ONE * CELL * 0.5, CELL * 0.35, Color("a0703a"))
			draw_rect(Rect2(pos + Vector2(0, CELL * 0.25), Vector2(8, CELL * 0.5)), Color("1f3a5f"))  # แป้นรับ
			draw_string(ThemeDB.fallback_font, pos + Vector2(14, CELL - 6), board.blocked[cell],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("1f3a5f"))
	
	for belt in board.belts:
		var a := (Vector2(belt[0]) + Vector2(0.5, 0.5)) * CELL
		var b := (Vector2(belt[1]) + Vector2(0.5, 0.5)) * CELL
		var side := (b - a).normalized().orthogonal() * CELL * 0.25
		for s in [side, -side]:
			draw_line(a + s, b + s, Color(0.3, 0.18, 0.1, 0.7), 5.0)
	if drag_from != NONE:
		var from := (Vector2(drag_from) + Vector2(0.5, 0.5)) * CELL
		draw_line(from, get_local_mouse_position(), Color("1f3a5f"), 2.0)
	var text := "1 gear  2 cam  3 pulley  4 clutch  R rotate  |  %s %s" % [tool, "H" if rot == 0 else "V"]
	draw_string(ThemeDB.fallback_font, Vector2(0, Board.SIZE.y * CELL + 30), text)

func _draw_gear(center: Vector2, angle: float, color: Color) -> void:
	for i in 8:
		var a := angle + i * TAU / 8
		draw_colored_polygon(PackedVector2Array([
			center + Vector2.from_angle(a - 0.17) * CELL * 0.42,
			center + Vector2.from_angle(a - 0.09) * CELL * 0.57,
			center + Vector2.from_angle(a + 0.09) * CELL * 0.57,
			center + Vector2.from_angle(a + 0.17) * CELL * 0.42,
		]), color)
	draw_circle(center, CELL * 0.43, color)
	draw_line(center, center + Vector2.from_angle(angle) * CELL * 0.35, Color("1f3a5f"), 4.0)
	draw_circle(center, CELL * 0.08, Color("1f3a5f"))
