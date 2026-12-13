extends Node2D
class_name Part

var data : PartData
var origin_cell : Vector2i

#origin cell represent thee top-left cell , cause odd can easily find middle but even can't 

func setup(d : PartData, ori_cell : Vector2i) -> void:
	assert(d != null , "The part data an't be nully")
	
	data = d
	origin_cell = ori_cell
