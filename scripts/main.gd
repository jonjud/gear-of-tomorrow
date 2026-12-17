extends Node2D

@onready var board = $board
var hud := Hud.new()
var level_index := 0
var journal : Panel = Journal.new()
var levels: Array[LevelData] = [
	preload("res://resources/level/level_1.tres"),
	preload("res://resources/level/level_2.tres"),
	preload("res://resources/level/level_3.tres"),
	preload("res://resources/level/level_4.tres"),
	preload("res://resources/level/level_5.tres"),
	preload("res://resources/level/level_6.tres"),
	preload("res://resources/level/level_7.tres"),
	preload("res://resources/level/level_8.tres"),
	preload("res://resources/level/level_9.tres"),
	preload("res://resources/level/level_10.tres"),
	preload("res://resources/level/level_11.tres"),
	preload("res://resources/level/level_12.tres"),
	preload("res://resources/level/level_13.tres"),
]

func _ready() -> void:
	board.position = Vector2(32, 88)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.setup(board)
	journal.theme = hud.theme
	layer.add_child(journal)
	hud.journal_pressed.connect(func(): journal.show_page(1))
	hud.reset_pressed.connect(load_current)
	hud.next_pressed.connect(func():
		level_index += 1
		load_current())
	load_current()
	board.level_completed.connect(_on_level_completed)
	hud.language_pressed.connect(func():
		var thai := TranslationServer.get_locale().begins_with("th")
		TranslationServer.set_locale("en" if thai else "th")
		load_current())

func load_current() -> void:
	board.load_level(levels[level_index])
	board.remove_mode = false
	board.selected_rot = 0
	board.selected_data = levels[level_index].gear_limits[0].gear_part # ถือชิ้นแรกของด่าน
	hud.level_text = "%s %d / %d" % [tr("LEVEL"), level_index + 1, levels.size()]
	hud.has_next = level_index < levels.size() - 1
	hud.run_text = "" 
	var best := Score.load_best(String(levels[level_index].level_key))
	if best == Vector2i.ZERO: 
		hud.best_text = ""
	else:
		hud.best_text = tr("Best %d p. / %d slots") % [best.x, best.y]

func _on_level_completed() ->void:
	var key := String(levels[level_index].level_key)
	if key.is_empty():
		push_warning("This level has no level_key")
		return
	var pieces := 0
	var area := 0
	for i in board.get_unique_parts():
		if not i.is_locked:
			pieces += 1
			var footprint : Vector2i = i.data.get_footprint(i.rot)
			area += footprint.x * footprint.y
	Score.save_best(key, pieces, area)
	var best := Score.load_best(key)
	hud.run_text = tr("This round %d p. / %d slots") % [pieces, area]
	hud.best_text = tr("Best %d p. / %d slots") % [best.x, best.y]
