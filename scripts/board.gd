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
var compound : PartData = preload("res://resources/compound_gear.tres")
var compound15 : PartData = preload("res://resources/compound_15_gear.tres")
var compound3 : PartData = preload("res://resources/compound_3_gear.tres")
var inspected : Part = null # ชิ้นที่กำลังดูคำอธิบาย
var jam_pair : Array = [] # สองชิ้นที่ขัดกันเอง
var remove_mode : bool = false # สำหรับแท็บเล็ตที่ไม่มีคลิกขวา
var selected_rot : int = 0 # 0-3 กด R เพื่อหมุน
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

signal level_completed
signal part_placed
signal part_removed
signal jam_started # เฟืองเพิ่งเปลี่ยนจากหมุนได้เป็นติดขัด

# กรอบแบบแปลน (พิกัดในบอร์ด) ใหญ่กว่ากริด เพื่อไม่ให้ช่องกับเฟืองทับเส้นขอบและหมุดมุม
var frame_rect := Rect2()

var input_blocked := false # เมนู/สมุดบันทึกเปิดอยู่ ห้ามวางหรือรื้อเฟืองทะลุไปข้างหลัง
var hint_pieces : Array = [] # เฉลยที่เปิดแล้ว: {data, cell, rot} (วาดเป็นเงาโดย overlay)

# ชิ้นเฉลยนี้ถูกวางตรงตำแหน่งแล้วหรือยัง (ชิ้นเดียวกัน ช่องซ้ายบนเดียวกัน หันเหมือนกัน)
func hint_piece_done(hint : Dictionary) -> bool:
	var part = gears.get(hint["cell"])
	return part != null and part.data == hint["data"] and part.origin_cell == hint["cell"] and part.rot == hint["rot"]

func _ready() -> void:
	var overlay := preload("res://scripts/overlay.gd").new()
	overlay.board = self
	overlay.z_index = 10
	add_child(overlay)
	selected_data = small
	load_level(preload("res://resources/level/level_3.tres"))  

func _draw() -> void:
	var paper := Art.get_texture("background")
	if paper:
		draw_texture_rect(paper, frame_rect if frame_rect.size != Vector2.ZERO else Rect2(0, 0, columns * cell, rows * cell), false)
	#draw a vertical line
	for c in range(columns + 1):
		draw_line(Vector2(c * cell,0),Vector2(c*cell,cell * rows),Color("1f3a5f", 0.25))
	#Draw a Horizontal Line 
	for r in range(rows + 1):
		draw_line(Vector2(0,r*cell),Vector2(columns * cell,r*cell),Color("1f3a5f", 0.25))
	for board_cell in board_restricted_cells:
		_draw_restricted(Vector2(board_cell * cell))
	draw_rect(Rect2(0, 0, columns * cell, rows * cell), Color("1f3a5f"), false, 2.0)
	_draw_ghost()

# เงาของชิ้นที่ถือ: เขียว = วางได้, แดง = วางไม่ได้
func _draw_ghost() -> void:
	if hover_cell == Vector2i(-1, -1):
		return
	if remove_mode:
		draw_rect(Rect2(hover_cell * cell, Vector2(cell, cell)), Color("a8322a"), false, 4.0)
		return
	if gears.has(hover_cell):
		return
	var footprint := selected_data.get_footprint(selected_rot)
	var area := Rect2(hover_cell * cell, footprint * cell)
	var ok := can_place(hover_cell, selected_data)
	draw_rect(area, Color("3f7a58" if ok else "a8322a", 0.25))
	Hud.draw_piece(self, selected_data, selected_rot, area.position, cell, 0.55)

func can_place(c : Vector2i, data : PartData) -> bool:
	var footprint := data.get_footprint(selected_rot)
	if not Rect2i(0, 0, columns, rows).encloses(Rect2i(c, footprint)):
		return false
	if remaining_gear_counts.get(data, 0) <= 0:
		return false
	for check_cell in get_occupied_cells(c, footprint):
		if gears.has(check_cell) or board_restricted_cells.has(check_cell):
			return false
	return true


func _draw_restricted(p : Vector2) -> void:
	var art := Art.get_texture("restricted")
	if art:
		draw_texture_rect(art, Rect2(p, Vector2(cell, cell)), false, Color(1, 1, 1, 0.45)) # จางลงให้เฟืองเด่น
		return
	var ink := Color("1f3a5f")
	draw_rect(Rect2(p, Vector2(cell, cell)), Color(ink, 0.15))
	for d in range(16, cell * 2, 16):
		draw_line(p + Vector2(min(d, cell), max(d - cell, 0)), p + Vector2(max(d - cell, 0), min(d, cell)), ink, 1.5)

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
func get_occupied_cells(origin_cell: Vector2i, footprint: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(footprint.x):
		for y in range(footprint.y):
			cells.append(origin_cell + Vector2i(x, y))
	return cells


func try_place(c: Vector2i, data: PartData) -> void:
	if gears.has(c): # แตะเฟืองที่มีอยู่ = ดูคำอธิบาย
		inspected = gears[c]
		return
	if not can_place(c, data):
		return
	inspected = create_part(c, data, selected_rot)
	remaining_gear_counts[data] -= 1
	initialize_gear_system()
	part_placed.emit()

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
func create_part(c : Vector2i, data : PartData, rot : int = 0) -> Part:
	var part : Part = Part.new()
	part.setup(data, c, cell, rot)
	for check_cell in get_occupied_cells(c, data.get_footprint(rot)):
		gears[check_cell] = part
	add_child(part)
	return part

func clear_level() -> void:
	inspected = null
	jam_pair = []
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
	var number := 1
	for objective in level_data.objective_data:
		create_objective(objective).badge = str(number) # เลขตรงกับการ์ดเป้าหมาย
		number += 1
	# Calculate gear system
	initialize_gear_system()


func get_contacts(p : Part) -> Array[Dictionary]:
	var contacts : Array[Dictionary] = []
	for my_cell in get_occupied_cells(p.origin_cell, p.data.get_footprint(p.rot)):
		for direction in DIRECTIONS:
			var other_cell := my_cell + direction
			if gears.has(other_cell) and gears[other_cell] != p:
				contacts.append({"gear": gears[other_cell], "my_cell": my_cell, "other_cell": other_cell})
	return contacts

func operating(driver : Part, driven : Part, driver_cell : Vector2i, driven_cell : Vector2i) -> void:
	# N1 * T1 = N2 * T2 โดย T คือฟันของฝั่งที่แตะกัน
	driven.is_cw = not driver.is_cw
	driven.rotating_velocity = driver.rotating_velocity * driver.teeth_at(driver_cell) / driven.teeth_at(driven_cell)
	driven.is_source_connecting = driver.is_source_connecting

func check_source() -> Array[Part]:
	var source_array : Array[Part]
	if gears.is_empty():
		return []
	for gear in gears:
		if gears[gear].is_source == true and not source_array.has(gears[gear]):
			source_array.append(gears[gear])
	return source_array

func _input(event: InputEvent) -> void:
	if input_blocked:
		return
	if event.is_action_pressed("small_gear"):
		selected_data = small
	elif event.is_action_pressed("medium_gear"):
		selected_data = medium
	elif event.is_action_pressed("big_gear"):
		selected_data = big
	elif event.is_action_pressed("compound_gear"):
		selected_data = compound
	elif event.is_action_pressed("rotate_part"):
		selected_rot = (selected_rot + 1) % 4

func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		return
	if event is InputEventMouseButton and event.is_pressed():
		var c := pos_to_cell(get_local_mouse_position())
		if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and remove_mode):
			try_remove(c)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			try_place(c, selected_data)

func try_remove(c : Vector2i) -> void:
	if not gears.has(c):
		return
	var part : Part = gears[c]
	if part.is_locked:
		return
	for occupied in get_occupied_cells(part.origin_cell, part.data.get_footprint(part.rot)):
		gears.erase(occupied)
	remaining_gear_counts[part.data] = remaining_gear_counts.get(part.data, 0) + 1
	if inspected == part:
		inspected = null
	part.queue_free()
	initialize_gear_system()
	part_removed.emit()

# ติดขัดที่ไหนก็ตาม ทั้งขบวนที่ต่อกับต้นทางล็อกหมด
func lock_jammed_train() -> void:
	if not has_gear_conflict:
		return
	for part in get_unique_parts():
		if part.is_source_connecting:
			part.is_conflicting = true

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
	var queue: Array[Part] = check_source()
	var visited: Array[Part] = queue.duplicate()
	while not queue.is_empty():
		var current: Part = queue.pop_front()
		for contact in get_contacts(current):
			var neighbor: Part = contact["gear"]
			if visited.has(neighbor):
				continue
			visited.append(neighbor)
			operating(current, neighbor, contact["my_cell"], contact["other_cell"])
			neighbor.driver = current
			neighbor.driver_teeth = current.teeth_at(contact["my_cell"])
			neighbor.in_teeth = neighbor.teeth_at(contact["other_cell"])
			queue.append(neighbor)

func is_gear_conflict(a : Part, b : Part, a_cell : Vector2i, b_cell : Vector2i) -> bool:
	if a.is_cw == b.is_cw:
		return true
	return not is_equal_approx(
		a.rotating_velocity * a.teeth_at(a_cell),
		b.rotating_velocity * b.teeth_at(b_cell))

#Check the whole grid
func check_gears_conflict() -> void:
	for part in get_unique_parts():
		if not part.is_source_connecting:
			continue
		for contact in get_contacts(part):
			var other: Part = contact["gear"]
			if is_gear_conflict(part, other, contact["my_cell"], contact["other_cell"]):
				has_gear_conflict = true
				if jam_pair.is_empty():
					jam_pair = [part, other]
				part.is_conflicting = true
				other.is_conflicting = true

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
		level_completed.emit()
	was_level_completed = is_level_completed
	

func count_score() -> void:
	var piece_score : int = 0
	var area_score : int = 0
	for i in get_unique_parts():
		if i.is_locked == false:
			piece_score += 1
			var fp : Vector2i = i.data.get_footprint(i.rot)
			area_score += fp.x * fp.y
			
	


func initialize_gear_system() -> void:
	var was_jammed := has_gear_conflict
	jam_pair = []
	has_gear_conflict = false
	reset_all()
	setup_source()
	propagate_gear_motion()
	check_gears_conflict()
	lock_jammed_train()
	check_level_completion()
	if has_gear_conflict and not was_jammed:
		jam_started.emit()
	for part in get_unique_parts():
		part.queue_redraw()


func _process(_delta: float) -> void:
	highlight_grid()
	queue_redraw() # เงาต้องเปลี่ยนตามชิ้นและทิศที่เลือก
