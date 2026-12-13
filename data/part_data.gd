extends Resource
class_name PartData

@export var name : String = "small gear"
@export var size : int = 1 #square so it'll ne 1x1 , 2x2
@export var source_rotate_speed : float = 5.0
@export var is_source_cw : bool = true
const TEETH_PER_SIZE : int = 8
var teeth: int:
	get:
		return TEETH_PER_SIZE * size
@export var is_source : bool = false

#gear ratio = driven/driver
func get_gear_ratio(other: PartData) -> float:
	return float(other.teeth) / float(teeth)
