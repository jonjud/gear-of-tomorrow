extends Node2D

const CELL := 72
const SOURCE := Vector2i(0, 2)  # A3
var board := Board.new()

const SECONDS_PER_CYCLE := 4.0  # ต้นทางหมุน 1 รอบ
var time := 0.0

func _ready() -> void:
	position = Vector2(40, 40)
	board.place(SOURCE, &"source")

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var cell := Vector2i((get_local_mouse_position() / CELL).floor())
	if event.button_index == MOUSE_BUTTON_LEFT:
		board.place(cell, &"gear")
	elif event.button_index == MOUSE_BUTTON_RIGHT and cell != SOURCE:
		board.remove(cell)
	queue_redraw()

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
		_draw_gear((Vector2(cell) + Vector2(0.5, 0.5)) * CELL, angle, color)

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
