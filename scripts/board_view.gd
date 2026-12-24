extends Node2D

const CELL := 72
const SOURCE := Vector2i(0, 2)  # A3
var board := Board.new()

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
		draw_circle((Vector2(cell) + Vector2(0.5, 0.5)) * CELL, CELL * 0.45, color)
