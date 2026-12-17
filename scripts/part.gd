extends Node2D
class_name Part

var data : PartData
var origin_cell : Vector2i
var cell_size : int
var rot : int = 0


# Initial values actually purpos is not to get delete
var source_initial_velocity: float = 0.0
var source_initial_is_cw: bool = true

var is_source : bool = false
#To lock player from delete it 
var is_locked : bool = false

#Objectivius
var objective_data: ObjectiveData


#runtime values
var is_source_connecting : bool = false
var is_cw : bool = false
var rotating_velocity : float #RPM
var is_conflicting : bool = false


func reset() -> void:
	is_source_connecting = false
	rotating_velocity = 0.0
	is_conflicting = false


#origin cell represent thee top-left cell , cause odd can easily find middle but even can't 

func setup(d : PartData, ori_cell : Vector2i,p_cell_size : int, p_rot : int = 0) -> void:
	assert(d != null , "The part data an't be nully")
	
	data = d
	rot = p_rot
	origin_cell = ori_cell
	cell_size = p_cell_size
	
	position = Vector2(
		origin_cell.x * cell_size,
		origin_cell.y * cell_size
	)
	queue_redraw()

func teeth_at(board_cell : Vector2i) -> int:
	return data.get_teeth_at(board_cell - origin_cell, rot)

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(data.get_footprint(rot) * cell_size))
	var color := Color.ORANGE
	if is_source:
		color = Color.SIENNA
	if objective_data != null:  # เป้าหมาย = สีเขียว
		color = Color.SEA_GREEN
	if is_conflicting:
		color = Color.FIREBRICK
	draw_rect(rect, color)
	draw_rect(rect, Color.BLACK, false, 2.0)
	if data.is_compound:  # เขียนจำนวนฟันของแต่ละฝั่ง
		var second := Vector2i(1, 0) if rot % 2 == 0 else Vector2i(0, 1)
		for offset in [Vector2i.ZERO, second]:
			draw_string(ThemeDB.fallback_font,
				Vector2(offset * cell_size) + Vector2(20, cell_size / 2.0 + 6),
				str(data.get_teeth_at(offset, rot)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.BLACK)
