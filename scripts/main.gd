extends Node2D

@onready var board = $board
var hud := Hud.new()
var level_index := 0
var journal : Panel = Journal.new()
var audio := Audio.new()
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

var sandbox := false
const SPEEDS := [2.0, 3.0, 4.0, 6.0, 9.0, 12.0, 18.0, 24.0, 36.0]
var sandbox_speed := 5
var sandbox_cw := true

func _ready() -> void:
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
	add_child(audio)
	board.part_placed.connect(audio.play_sfx.bind("place"))
	board.part_removed.connect(audio.play_sfx.bind("remove"))
	board.jam_started.connect(audio.play_sfx.bind("jam"))
	board.level_completed.connect(audio.play_sfx.bind("complete"))
	hud.language_pressed.connect(func():
		var thai := TranslationServer.get_locale().begins_with("th")
		TranslationServer.set_locale("en" if thai else "th")
		load_current())
	hud.sandbox_pressed.connect(func():
		sandbox = not sandbox
		load_current())
	hud.speed_pressed.connect(func():
		sandbox_speed = (sandbox_speed + 1) % SPEEDS.size()
		load_current())
	hud.direction_pressed.connect(func():
		sandbox_cw = not sandbox_cw
		load_current())

# กรอบแบบแปลนอยู่ที่เดิม กริดอยู่ข้างในและเว้นขอบ 32px (พ้นเส้นคู่และหมุดมุม)
const FRAME := Rect2(32, 88, 768, 512)
const FRAME_MARGIN := 32.0

func fit_board(grid : Vector2i) -> void:
	var inner := FRAME.grow(-FRAME_MARGIN)
	# ย่อช่องเฉพาะด่านที่กริดใหญ่เกินกรอบ ด่านเล็กคงขนาด 64
	board.cell = mini(64, floori(minf(inner.size.x / grid.x, inner.size.y / grid.y)))
	board.position = (inner.position + (inner.size - Vector2(grid * board.cell)) / 2.0).round()
	board.frame_rect = Rect2(FRAME.position - board.position, FRAME.size)

func load_current() -> void:
	var level : LevelData = make_sandbox() if sandbox else levels[level_index]
	fit_board(level.grid_size) # ใช้ขนาดกริดของด่านที่โหลดจริง รวมถึง sandbox
	board.load_level(level)
	board.remove_mode = false
	board.selected_rot = 0
	board.selected_data = level.gear_limits[0].gear_part # ถือชิ้นแรกของด่าน
	hud.level_text = "%s %d / %d" % [tr("LEVEL"), level_index + 1, levels.size()]
	hud.has_next = level_index < levels.size() - 1
	hud.hint_text = "HINT_%d" % (level_index + 1) if level_index < 8 else "HINT_GENERIC"
	hud.run_text = "" 
	var best := Score.load_best(String(level.level_key))
	if best == Vector2i.ZERO: 
		hud.best_text = ""
	else:
		hud.best_text = tr("Best %d p. / %d slots") % [best.x, best.y]
	if sandbox:
		hud.level_text = tr("SANDBOX")
		hud.hint_text = "HINT_SANDBOX"
		hud.has_next = false

func _on_level_completed() ->void:
	if sandbox:
		return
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

func make_sandbox() -> LevelData:
	var level := LevelData.new()
	var source := SourceData.new()
	source.s_part = board.small
	source.s_placed_cell = Vector2i(1, 3)
	source.s_is_cw = true
	level.source_data.append(source)
	var target := ObjectiveData.new()
	target.obj_part = board.small
	target.obj_placed_cell = Vector2i(10, 3)
	target.obj_req_is_cw = sandbox_cw
	target.obj_req_velocity = SPEEDS[sandbox_speed]
	level.objective_data.append(target)
	for data in [board.small, board.medium, board.big, board.compound, board.compound15, board.compound3]:
		var limit := GearLimitData.new()
		limit.gear_part = data
		limit.gear_amount = 99
		level.gear_limits.append(limit)
	return level
