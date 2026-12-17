extends Resource
class_name PartData

@export var name : String = "small gear"
@export var size : int = 1 #square so it'll ne 1x1 , 2x2
const TEETH_PER_SIZE : int = 8
var teeth: int:
	get:
		return TEETH_PER_SIZE * size


@export var is_compound : bool = false # 2 ช่อง แกนเดียวกัน ฟันคนละค่า
@export var teeth_a : int = 16
@export var teeth_b : int = 8

# rot: 0 = A|B, 1 = A บน B ล่าง, 2 = B|A, 3 = B บน A ล่าง
func get_footprint(rot : int = 0) -> Vector2i:
	if not is_compound:
		return Vector2i(size, size)
	return Vector2i(2, 1) if rot % 2 == 0 else Vector2i(1, 2)

# offset = ตำแหน่งช่องเทียบกับช่องซ้ายบนของชิ้น
func get_teeth_at(offset : Vector2i, rot : int = 0) -> int:
	if not is_compound:
		return teeth
	var is_first := offset == Vector2i.ZERO
	return teeth_a if is_first == (rot < 2) else teeth_b
