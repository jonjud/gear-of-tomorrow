extends Node2D

@onready var board = $board
var info := Label.new()
var next_button := Button.new()
var level_index := 0
var banner := Label.new() # ข้อความใหญ่ ผ่าน/ติดขัด
var tray_buttons : Dictionary = {} # PartData -> Button
var remove_button := Button.new()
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

	banner.position = Vector2(140, 20)
	banner.add_theme_font_size_override("font_size", 36)
	ui.add_child(banner)
	build_tray(ui)
	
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

# ถาดปุ่มใต้กระดาน
func build_tray(ui: CanvasLayer) -> void:
	var tray := HBoxContainer.new()
	tray.position = Vector2(140, 610)
	tray.add_theme_constant_override("separation", 12)
	ui.add_child(tray)

	for data in [board.small, board.medium, board.big, board.compound]:
		var button := add_tray_button(tray, Button.new())
		button.pressed.connect(func():
			board.selected_data = data
			board.remove_mode = false)
		tray_buttons[data] = button

	var rotate_button := add_tray_button(tray, Button.new())
	rotate_button.text = "Rotate"
	rotate_button.pressed.connect(func(): board.selected_rot = (board.selected_rot + 1) % 4)

	add_tray_button(tray, remove_button)
	remove_button.pressed.connect(func(): board.remove_mode = not board.remove_mode)

func add_tray_button(tray: HBoxContainer, button: Button) -> Button:
	button.custom_minimum_size = Vector2(120, 70) # ใหญ่พอให้นิ้วกด
	button.focus_mode = Control.FOCUS_NONE
	tray.add_child(button)
	return button

func update_tray() -> void:
	for data in tray_buttons:
		var mark := "> " if data == board.selected_data and not board.remove_mode else ""
		tray_buttons[data].text = "%s%s\nx%d" % [mark, data.name, board.remaining_gear_counts.get(data, 0)]
	remove_button.text = "> Remove" if board.remove_mode else "Remove"

func _process(_delta: float) -> void:
	update_tray()
	var text := ""
	for target in board.get_objective_parts():  # ต้องการ เทียบ ปัจจุบัน
		var want = target.objective_data
		var want_dir := "CW" if want.obj_req_is_cw else "CCW"
		var now_dir := "-"
		if target.is_source_connecting:
			now_dir = "CW" if target.is_cw else "CCW"
		text += "Need: %s %.1f RPM\n" % [want_dir, want.obj_req_velocity]
		text += "Now:  %s %.1f RPM\n\n" % [now_dir, target.rotating_velocity]
	text += "Rotation: %d" % board.selected_rot
	if board.has_gear_conflict:
		banner.text = "JAMMED!"
		banner.modulate = Color.TOMATO
	elif board.is_level_completed:
		banner.text = "LEVEL COMPLETE!"
		banner.modulate = Color.GOLD
	else:
		banner.text = ""
	info.text = text
	next_button.visible = board.is_level_completed and level_index < levels.size() - 1
