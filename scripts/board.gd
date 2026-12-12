#board.gd
extends Node2D

@export var cell : int = 64 #pixels
@export var rows : int = 8
@export var columns : int = 12

var hover_cell : Vector2i = Vector2i(-1, -1) #-1 , -1 is not true bro it can't harm us
var gears : Dictionary = {} #Key = Vector2i(column,row) , Value = Part/PartData

func _ready() -> void:
	pass

#draw for custom draw grid
func _draw() -> void:
	#draw a vertical line
	for c in range(columns + 1):
		draw_line(Vector2(c * cell,0),Vector2(c*cell,cell * rows),Color.AQUA)
	#Draw a Horizontal Line 
	for r in range(rows + 1):
		draw_line(Vector2(0,r*cell),Vector2(columns * cell,r*cell),Color.CRIMSON)
	if hover_cell != Vector2i(-1,-1):
		draw_rect(Rect2(hover_cell * cell, Vector2(cell,cell)),Color(0.18, 0.8, 0.4, 0.3))

#get vector2i and convert them to world pos
func cell_to_pos(c : Vector2i) -> Vector2:
	return Vector2(c.x * cell + cell/2.0 , c.y * cell+ cell/2.0)

#get vector2 and convert them to local cell (Vector2i)
func pos_to_cell(p : Vector2) -> Vector2i :
	#floor is returns the largest integer less than or equal to the given number
	return Vector2i(floori(p.x / cell),floori(p.y/cell))

#try highlighting 
func highlight_grid() -> void:
	#local = measure in the Node we are scripting with
	var mouse_pos : Vector2 = get_local_mouse_position()
	var c : Vector2i = pos_to_cell(mouse_pos)
	
	var board_rect = Rect2i(0, 0, columns, rows)
	var new_hover = Vector2i(-1,-1)

	if board_rect.has_point(c):
		new_hover = c

	if hover_cell != new_hover:
		hover_cell = new_hover
		queue_redraw() #so don't have to redraw everyframe yay

func _process(delta: float) -> void:
	highlight_grid()
