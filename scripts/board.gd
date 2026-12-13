#board.gd
extends Node2D

@export var cell : int = 64 #pixels
@export var rows : int = 8
@export var columns : int = 12

var hover_cell : Vector2i = Vector2i(-1, -1) #-1 , -1 is not true bro it can't harm us
var gears : Dictionary = {} #Key = Vector2i(column,row) , Value = Part

var selected_data : PartData
var small : PartData = preload("res://resources/small_gear.tres")
var medium : PartData = preload("res://resources/medium_gear.tres")
var big : PartData = preload("res://resources/big_gear.tres")

func _ready() -> void:
	selected_data = small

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
	#it's equal to find the whole cells by flooring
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


# Return all cells occupied by a part
# origin_cell = top-left cell
func get_occupied_cells(origin_cell: Vector2i, size: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	
	for x in range(size):
		for y in range(size):
			var check_cell := origin_cell + Vector2i(x, y)
			cells.append(check_cell)
	
	return cells #cells that occupied


func try_place(c: Vector2i, data: PartData) -> void:
	var board_rect := Rect2i(0, 0, columns, rows)
	var to_place := Rect2i(c, Vector2i(data.size, data.size))
	
	# Check board boundaries
	if not board_rect.encloses(to_place):
		return
	
	# Get all occupied cells
	var occupied_cells := get_occupied_cells(c, data.size)
	
	# Check occupied cells
	for check_cell in occupied_cells:
		if gears.has(check_cell): #there's an occupied cell in gears dict
			return
	
	var p: Part = Part.new()
	p.setup(data, c)
	
	# Register all occupied cells
	for check_cell in occupied_cells:
		gears[check_cell] = p
	
	add_child(p)
	print(gears.keys())


func _input(event: InputEvent) -> void:
	
	if event.is_action_pressed("small_gear"):
		selected_data = small
	elif event.is_action_pressed("medium_gear"):
		selected_data = medium
	elif event.is_action_pressed("big_gear"):
		selected_data = big

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
			try_place(pos_to_cell(get_local_mouse_position()),selected_data)
		elif event.is_pressed() and event.button_index == MOUSE_BUTTON_RIGHT:
			if pos_to_cell(get_local_mouse_position()) not in gears:
				return
			else: 
				var gear_there : Part = gears[pos_to_cell(get_local_mouse_position())]
				var occupied : Array = get_occupied_cells(gear_there.origin_cell,gear_there.data.size)
				for i in occupied:
					gears.erase(i)
				gear_there.queue_free()
			

func _process(delta: float) -> void:
	highlight_grid()
