extends Resource
class_name LevelData

@export var level_key : StringName
@export var level_description_key : StringName
@export var grid_size : Vector2i = Vector2i(12,8)
@export var source_data : Array[SourceData] = []
@export var objective_data : Array[ObjectiveData] = []
@export var restricted_cells : Array[Vector2i] =[]
#for lkimit gear couts
@export var gear_limits : Array[GearLimitData] = []

