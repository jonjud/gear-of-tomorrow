extends Node2D

@export var cell : int = 64 #pixels
@export var rows : int = 8
@export var columns : int = 12

var gears : Dictionary = {} #Key = Vector2i(column,row) , Value = boolean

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

#get vector2i and convert them to world pos
func cell_to_pos(c : Vector2i) -> Vector2:
	return Vector2(c.x * cell + cell/2.0 , c.y * cell+ cell/2.0)

#get vector2 and convert them to local cell (Vector2i)
func pos_to_cell(p : Vector2) -> Vector2i :
	#floor is returns the largest integer less than or equal to the given number
	return Vector2i(floori(p.x / cell),floori(p.y/cell))
