extends Node2D
class_name Part

var data : PartData
var origin_cell : Vector2i
var cell_size : int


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

func setup(d : PartData, ori_cell : Vector2i,p_cell_size : int) -> void:
	assert(d != null , "The part data an't be nully")
	
	data = d
	origin_cell = ori_cell
	cell_size = p_cell_size
	
	position = Vector2(
		origin_cell.x * cell_size,
		origin_cell.y * cell_size
	)
	queue_redraw()

func _draw() -> void:
	var size_px := data.size * cell_size
	draw_rect(
		Rect2(Vector2.ZERO, Vector2(size_px, size_px)),
		Color.ORANGE
	)
	if is_source:
		draw_rect(
		Rect2(Vector2.ZERO, Vector2(size_px, size_px)),
		Color.SIENNA
		)
	if objective_data != null:  # เป้าหมาย = สีเขียว
		draw_rect(Rect2(Vector2.ZERO, Vector2(size_px, size_px)), Color.SEA_GREEN)
