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
var source : PartData = preload("res://resources/sources/source_1.tres")
var has_gear_conflict : bool = false
var is_level_completed: bool = false
var was_level_completed: bool = false
var board_restricted_cells : Array[Vector2i] = []
#for limiting the gear
var remaining_gear_counts : Dictionary[PartData, int] = {}

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.UP,
	Vector2i.DOWN
]

enum ObjectiveStatus {
	PASSED_SPEC,
	WRONG_DIRECTION,
	WRONG_VELOCITY,
	NOT_CONNECTED
}

func _ready() -> void:
	selected_data = small
	var test_source: SourceData = preload("res://resources/sources/s/s_1.tres")
	#var test_source_2: SourceData = preload("res://resources/sources/s/s_2.tres")
	create_source(test_source)
	#create_source(test_source_2)
	initialize_gear_system()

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
	for board_cell in board_restricted_cells:
		draw_rect(Rect2(board_cell * cell, Vector2(cell,cell)),Color.RED)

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

	#check limits
	if remaining_gear_counts.get(data, 0) <= 0:
   		return
	
	# Get all occupied cells
	var occupied_cells := get_occupied_cells(c, data.size)
	
	# Check occupied cells
	for check_cell in occupied_cells:
		if gears.has(check_cell): #there's an occupied cell in gears dict
			return
		if board_restricted_cells.has(check_cell):
			return
	
	create_part(c,data)
	remaining_gear_counts[data] -= 1
	#start gearing
	initialize_gear_system()

func create_source(source_data : SourceData) -> Part:
	var p : Part = create_part(source_data.s_placed_cell,source_data.s_part)
	p.is_source = true
	p.is_locked = true
	p.source_initial_velocity = source_data.s_velocity
	p.source_initial_is_cw = source_data.s_is_cw
	
	return p

func create_objective(obj_data : ObjectiveData) -> Part:
	var p : Part = create_part(obj_data.obj_placed_cell,obj_data.obj_part)
	p.is_locked = true
	p.objective_data = obj_data
	return p

func get_objective_status(target: Part) -> ObjectiveStatus:
	var objective: ObjectiveData = target.objective_data
	# Check Source connection
	if not target.is_source_connecting:
		return ObjectiveStatus.NOT_CONNECTED
	# Check rotation direction
	if target.is_cw != objective.obj_req_is_cw:
		return ObjectiveStatus.WRONG_DIRECTION
	# Check rotation velocity
	var velocity_difference: float = abs(target.rotating_velocity - objective.obj_req_velocity)
	if velocity_difference > objective.obj_tolerance:
		return ObjectiveStatus.WRONG_VELOCITY
	# All specifications passed
	return ObjectiveStatus.PASSED_SPEC

#Seperate the create function fom try place
func create_part(c : Vector2i , data : PartData) -> Part:
	var part : Part = Part.new()
	part.setup(data,c,cell)
	
	var occupied : Array[Vector2i] = get_occupied_cells(c,data.size)
	for check_cell in occupied:
		gears[check_cell] = part #tell the system that the cell that occupied here were this part
	add_child(part)
	return part

func clear_level() -> void:
	# Collect unique Part instances
	var parts: Array[Part] = []
	for gear in gears.values():
		if not parts.has(gear):
			parts.append(gear)
	# Remove all Part nodes
	for part in parts:
		part.queue_free()
	# Clear grid data
	gears.clear()
	# Reset board state
	has_gear_conflict = false
	#clear completion stage 
	is_level_completed = false
	was_level_completed = false
	#clear broad restricted cell
	board_restricted_cells.clear()
	remaining_gear_counts.clear()

func get_objective_parts() -> Array[Part]:
	var targets: Array[Part] = []

	for part in get_unique_parts():
		if part.objective_data != null:
			targets.append(part)

	return targets

func load_level(level_data: LevelData) -> void:
	# Clear previous level
	clear_level()
	# Set grid size
	columns = level_data.grid_size.x
	rows = level_data.grid_size.y
	for cell in level_data.restricted_cells:
		board_restricted_cells.append(cell)
	for gear_limit in level_data.gear_limits:
		if gear_limit.gear_part == null:
			push_error("Level %s: Gear Limit has no PartData." % level_data.level_key)
			return

	remaining_gear_counts[gear_limit.gear_part] = gear_limit.gear_amount
		
	queue_redraw()
	var index := 0
	for source_data in level_data.source_data:
		if source_data.s_part == null:
			push_error("Level %s: Source at index %d has no PartData." % [level_data.level_key, index])
			return
		create_source(source_data)
		index += 1
	# Create objectives
	for objective in level_data.objective_data:
		create_objective(objective)
	# Calculate gear system
	initialize_gear_system()


func get_neighbor_gears(p : Part) -> Array[Part]:
	var home : Array[Vector2i] = get_occupied_cells(p.origin_cell,p.data.size)
	# n = neighbor cell
	var neighbors : Array[Part] = []
	for cell in home:
		
		for direction in DIRECTIONS:
			var neighbor_cell := cell + direction
			
			#check if it is having gear in the cell we are considering 
			#and this if it's not empty
			if gears.has(neighbor_cell):
				
				#get the part in that cell
					var neighbor : Part = gears[neighbor_cell]
					
					#not self , not empty and not duplicate
					if neighbor != p and not neighbors.has(neighbor):
						#assign neighbor part
						neighbors.append(neighbor)
					
	return neighbors

func operating(driver : Part , driven : Part) -> void:
	#N1T1 = N2T2 > N2 = N1* (T1/T2) = N1 / GR
	#driver.reset()
	#driven.reset()
	driven.is_cw = !driver.is_cw
	var gr : float = driver.data.get_gear_ratio(driven.data)
	driven.rotating_velocity = driver.rotating_velocity / gr
	if driver.is_source_connecting:
		driven.is_source_connecting = true
	print (driven.rotating_velocity)

func check_source() -> Array[Part]:
	var source_array : Array[Part]
	if gears.is_empty():
		return []
	for gear in gears:
		if gears[gear].is_source == true and not source_array.has(gears[gear]):
			source_array.append(gears[gear])
	return source_array

func _input(event: InputEvent) -> void:
	
	if event.is_action_pressed("small_gear"):
		selected_data = small
	elif event.is_action_pressed("medium_gear"):
		selected_data = medium
	elif event.is_action_pressed("big_gear"):
		selected_data = big
	elif event.is_action_pressed("source"):
		selected_data = source

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
			try_place(pos_to_cell(get_local_mouse_position()),selected_data)
		elif event.is_pressed() and event.button_index == MOUSE_BUTTON_RIGHT:
			var mouse_posi : Vector2i = pos_to_cell(get_local_mouse_position())
			if  mouse_posi not in gears:
				return
			var gear_there : Part = gears[mouse_posi]
			var occupied : Array = get_occupied_cells(gear_there.origin_cell,gear_there.data.size)
			if gear_there.is_locked:
				return
			for i in occupied:
				gears.erase(i)
			remaining_gear_counts[gear_there.data] = remaining_gear_counts.get(gear_there.data, 0) + 1
			gear_there.queue_free()
			initialize_gear_system()
			

func reset_all() -> void:
		for gear in gears:
			gears[gear].reset()

func setup_source() -> void:
	var p_source = check_source()
	for part in p_source:
		part.rotating_velocity = part.source_initial_velocity
		part.is_cw = part.source_initial_is_cw
		part.is_source_connecting = true

#changed the name
func propagate_gear_motion() -> void:
	var queue: Array = []
	var visited: Array[Part] = []
	
	# start with Source
	for source in check_source():
		queue.append({
			"gear": source,
			"driver": null
		})
	
	# processing till queue is empty
	while not queue.is_empty():
		var item = queue.pop_front()
	
		var current: Part = item["gear"]
		var driver: Part = item["driver"]

		if visited.has(current):
			continue

		visited.append(current)
	
		# send the force from driver
		if driver != null:
			operating(driver, current)
	
		# find neighbors
		var neighbors := get_neighbor_gears(current)
	
		for neighbor in neighbors:
			
	
				queue.append({
					"gear": neighbor,
					"driver": current
				})

func is_gear_conflict(a : Part , b : Part) -> bool:
	#Checking Direction of Rotation
	if a.is_cw == b.is_cw:
		return true
	#Checking the velocity
	#Using N1T1 = N2T2
	var a_velo : float = a.rotating_velocity * a.data.teeth
	var b_velo : float = b.rotating_velocity * b.data.teeth
	if not is_equal_approx(a_velo,b_velo):
		return true
	return false

#Check the whole grid
func check_gears_conflict() -> void:
	var all_unique_gear: Array[Part] = []
	for gear in gears.values():
		if not gear.is_source_connecting:
			continue
		if not all_unique_gear.has(gear):
			all_unique_gear.append(gear)
	for i in all_unique_gear:
		for j in get_neighbor_gears(i):
			if is_gear_conflict(i, j):
				has_gear_conflict = true
				i.is_conflicting = true
				j.is_conflicting = true

#helper
func get_selected_gear_count() -> int:
	return remaining_gear_counts.get(selected_data, 0)

func get_unique_parts() -> Array[Part]:
	var parts: Array[Part] = []

	for part in gears.values():
		if not parts.has(part):
			parts.append(part)

	return parts

func all_passed(targets: Array[Part]) -> bool:
	# A level must have at least one objective
	if targets.is_empty():
		return false

	# Check gear conflict state
	if has_gear_conflict:
		return false

	# Check every objective
	for target in targets:
		if get_objective_status(target) != ObjectiveStatus.PASSED_SPEC:
			return false

	return true

func check_level_completion() -> void:
	var targets: Array[Part] = get_objective_parts()

	is_level_completed = all_passed(targets)

	if is_level_completed and not was_level_completed:
		print("just won!")

	was_level_completed = is_level_completed

func initialize_gear_system() -> void:
	has_gear_conflict = false
	reset_all()
	setup_source()
	propagate_gear_motion()
	check_gears_conflict()
	check_level_completion()

func _process(delta: float) -> void:
	highlight_grid()
