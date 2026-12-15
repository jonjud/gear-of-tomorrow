extends Resource
class_name ObjectiveData

@export var obj_part : PartData
@export var obj_placed_cell : Vector2i
@export var obj_req_is_cw : bool = false
@export var obj_req_velocity : float

#Absolur velocity diff allowed (+ and - the same numeber)
@export var obj_tolerance : float = 0.05 
