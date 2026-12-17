extends Node2D
class_name Part

var data : PartData
var origin_cell : Vector2i
var cell_size : int
var rot : int = 0
const INK := Color("1f3a5f") # หมึกน้ำเงิน
var angle : float = 0.0 # มุมที่ใช้วาด (เรเดียน)


# Initial values actually purpos is not to get delete
var source_initial_velocity: float = 0.0
var source_initial_is_cw: bool = true

var is_source : bool = false
#To lock player from delete it 
var is_locked : bool = false

#Objectivius
var objective_data: ObjectiveData
var badge : String = "" # เลขเป้าหมาย
var driver : Part = null # เฟืองที่ส่งแรงมาให้ (ใช้อธิบายผล)
var driver_teeth : int = 0 # ฟันฝั่งที่ขับ
var in_teeth : int = 0 # ฟันฝั่งที่รับแรง


#runtime values
var is_source_connecting : bool = false
var is_cw : bool = false
var rotating_velocity : float #RPM
var is_conflicting : bool = false


func reset() -> void:
	is_source_connecting = false
	rotating_velocity = 0.0
	is_conflicting = false
	driver = null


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

# หมุนภาพตามค่าที่คำนวณได้ (ไม่มีฟิสิกส์)
func _process(delta: float) -> void:
	if is_conflicting or rotating_velocity == 0.0:
		return
	var direction := 1.0 if is_cw else -1.0 # จอ Godot แกน y ชี้ลง มุมบวก = ตามเข็ม
	angle = wrapf(angle + direction * rotating_velocity * TAU / 60.0 * delta, 0.0, TAU)
	queue_redraw()

func _draw() -> void:
	# สีแบบแปลน: ทองเหลือง = กำลังหมุน, หมึกแดง = ติดขัด
	var color := Color("b9ae93") # เฟืองที่ยังไม่มีแรง
	if rotating_velocity != 0.0:
		color = Color("c9a24b")
	if is_source:
		color = Color("8a5a2b")
	if objective_data != null:
		color = Color("4f8a6b") if rotating_velocity != 0.0 else Color("7d93b2")
	if is_conflicting:
		color = Color("a8322a")

	if data.is_compound:
		var second := Vector2i(1, 0) if rot % 2 == 0 else Vector2i(0, 1)
		var half := Vector2.ONE * cell_size / 2.0
		draw_line(half, Vector2(second * cell_size) + half, INK, 12.0) # แกนร่วม
		for offset in [Vector2i.ZERO, second]:
			var teeth := data.get_teeth_at(offset, rot)
			var center := Vector2(offset * cell_size) + half
			_draw_gear(center, cell_size / 2.0, teeth, color)
			draw_circle(center, 12.0, Color("fbf5e6"))
			draw_string(ThemeDB.fallback_font, center + Vector2(-12, 5), str(teeth),
				HORIZONTAL_ALIGNMENT_CENTER, 24, 14, INK)
	else:
		var radius := data.size * cell_size / 2.0
		_draw_gear(Vector2.ONE * radius, radius, data.teeth, color)
		# จำนวนฟันตรงกลาง (ไม่หมุนตามเฟือง)
		draw_circle(Vector2.ONE * radius, 12.0, Color("fbf5e6"))
		draw_string(ThemeDB.fallback_font, Vector2.ONE * radius + Vector2(-12, 5), str(data.teeth),
			HORIZONTAL_ALIGNMENT_CENTER, 24, 14, INK)
	if badge != "":
		draw_circle(Vector2(12, 12), 12.0, INK)
		draw_string(ThemeDB.fallback_font, Vector2(0, 18), badge,
			HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Color("fbf5e6"))

func _draw_gear(center : Vector2, radius : float, teeth : int, color : Color) -> void:
	draw_set_transform(center, angle)
	var texture := _gear_texture(teeth)
	if texture:
		var tint := Color("e0584c") if is_conflicting else Color.WHITE
		draw_texture_rect(texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)
		draw_set_transform(Vector2.ZERO)
		return
	for i in range(teeth):
		var dir := Vector2.from_angle(TAU * i / teeth)
		draw_line(dir * radius * 0.75, dir * radius, color, 5.0)
	draw_circle(Vector2.ZERO, radius * 0.8, color)
	draw_arc(Vector2.ZERO, radius * 0.8, 0.0, TAU, 48, INK, 1.5, true)
	for i in range(4):
		draw_line(Vector2.ZERO, Vector2.from_angle(TAU * i / 4) * radius * 0.65, INK, 3.0)
	draw_circle(Vector2.ZERO, radius * 0.15, INK)
	draw_set_transform(Vector2.ZERO)


func _gear_texture(teeth : int) -> Texture2D:
	if is_source:
		return Art.get_texture("gear_source")
	if objective_data != null:
		return Art.get_texture("gear_target")
	var sizes := {8: "gear_small", 16: "gear_medium", 24: "gear_large"}
	return Art.get_texture(sizes.get(teeth, "gear_small"))
