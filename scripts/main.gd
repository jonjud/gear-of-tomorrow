extends Node2D

@onready var board = $board
var info := Label.new()
var next_button := Button.new()
var level_index := 0
var levels: Array[LevelData] = [
	preload("res://resources/level/level_1.tres"),
	preload("res://resources/level/level_2.tres"),
	preload("res://resources/level/level_3.tres"),
	preload("res://resources/level/level_4.tres"),
]

func _ready() -> void:
	var ui := CanvasLayer.new()  # ชั้น UI
	add_child(ui)
	info.position = Vector2(930, 80)  # ทางขวาของกริด
	ui.add_child(info)
	
	var reset_button := Button.new()
	reset_button.text = "Reset"
	reset_button.position = Vector2(930, 450)
	reset_button.pressed.connect(func(): board.load_level(levels[level_index]))  # โหลดด่านเดิม
	ui.add_child(reset_button)

	next_button.text = "Next Level"
	next_button.position = Vector2(930, 500)
	next_button.pressed.connect(func():
		level_index += 1
		board.load_level(levels[level_index]))  # ไปด่านต่อไป
	ui.add_child(next_button)
	board.load_level(levels[level_index])  # เริ่มด่าน 1

func _process(_delta: float) -> void:
	var text := ""
	for target in board.get_objective_parts():  # ต้องการ เทียบ ปัจจุบัน
		var want = target.objective_data
		var want_dir := "CW" if want.obj_req_is_cw else "CCW"
		var now_dir := "-"
		if target.is_source_connecting:
			now_dir = "CW" if target.is_cw else "CCW"
		text += "Need: %s %.1f RPM\n" % [want_dir, want.obj_req_velocity]
		text += "Now:  %s %.1f RPM\n\n" % [now_dir, target.rotating_velocity]
	text += "Selected: %s\n" % board.selected_data.name
	text += "Rotation (R): %d\n" % board.selected_rot
	for part in board.remaining_gear_counts:  
		text += "%s: %d\n" % [part.name, board.remaining_gear_counts[part]]
	if board.has_gear_conflict:
		text += "\nJAMMED!"
	elif board.is_level_completed:
		text += "\nYOU WIN!"
	info.text = text
	next_button.visible = board.is_level_completed and level_index < levels.size() - 1
