extends Node2D

@onready var board = $board
var hud := Hud.new()
var level_index := 0
var journal : Panel = Journal.new()
var audio := Audio.new()
var menu := MainMenu.new()
var started := false # เริ่มเล่นจริงแล้วหรือยัง (เมนูตอนเปิดเกมจะยังไม่ใช่ Resume)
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
	menu.hud = hud
	menu.audio = audio
	menu.serif = hud.serif
	menu.theme = hud.theme
	for level in levels:
		menu.level_keys.append(String(level.level_key))
	layer.add_child(menu) # เมนูอยู่เหนือ HUD แต่ใต้สมุดบันทึก
	journal.theme = hud.theme
	layer.add_child(journal)
	menu.visibility_changed.connect(_sync_input_block)
	journal.visibility_changed.connect(_sync_input_block)
	menu.play_pressed.connect(_on_menu_play)
	menu.level_chosen.connect(_start_level)
	menu.sandbox_pressed.connect(func():
		started = true
		sandbox = true
		load_current()
		menu.hide())
	menu.journal_pressed.connect(func(): journal.show_page(1))
	menu.language_pressed.connect(_toggle_language)
	menu.quit_pressed.connect(func(): get_tree().quit())
	menu.reset_progress_pressed.connect(_reset_progress)
	hud.menu_pressed.connect(open_menu)
	hud.hint_pressed.connect(_on_hint_pressed)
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
	hud.language_pressed.connect(_toggle_language)
	hud.sandbox_pressed.connect(func():
		sandbox = not sandbox
		load_current())
	hud.speed_pressed.connect(func():
		sandbox_speed = (sandbox_speed + 1) % SPEEDS.size()
		load_current())
	hud.direction_pressed.connect(func():
		sandbox_cw = not sandbox_cw
		load_current())
	audio.attach_click_sounds(self)
	open_menu()

func _toggle_language() -> void:
	var thai := TranslationServer.get_locale().begins_with("th")
	TranslationServer.set_locale("en" if thai else "th")
	load_current()
	menu.refresh()

func _sync_input_block() -> void:
	board.input_blocked = menu.visible or journal.visible

func open_menu() -> void:
	menu.in_game = started
	menu.set_mode("main")
	menu.show()

func _start_level(index : int) -> void:
	started = true
	sandbox = false
	level_index = index
	load_current()
	menu.hide()

# ปุ่มแรกของเมนู: Resume ถ้าเปิดระหว่างเล่น ไม่งั้นเริ่ม/เล่นต่อที่ด่านแรกที่ยังไม่ผ่าน
func _on_menu_play() -> void:
	if started:
		menu.hide()
		return
	var next := levels.size() - 1
	for i in levels.size():
		if Score.load_best(String(levels[i].level_key)) == Vector2i.ZERO:
			next = i
			break
	_start_level(next)

func _unhandled_key_input(event : InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE:
		if journal.visible:
			journal.hide()
		elif menu.visible:
			if started:
				menu.hide()
		else:
			open_menu()
	elif event.keycode == KEY_F9 and OS.is_debug_build():
		export_solution() # เครื่องมือผู้พัฒนา ไม่เปิดในเกมที่ export แล้ว
	elif event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

# F9: ส่งออกการวางเฟืองปัจจุบันเป็น JSON (ลง Output และคลิปบอร์ด) เอาไปวางใน data/solutions.json เป็นเฉลยของด่านนี้
func export_solution() -> void:
	if sandbox:
		return
	var items := []
	for part in board.get_unique_parts():
		if not part.is_locked:
			items.append({"part": HintBook.part_key(part.data), "rot": part.rot, "cell": [part.origin_cell.x, part.origin_cell.y]})
	var text := JSON.stringify({_level_key(): items})
	DisplayServer.clipboard_set(text)
	print("SOLUTION ", text)

# ล้างคะแนน สมุดบันทึก ตั๋ว และเฉลยที่เปิดไว้ (ไม่แตะการตั้งค่าเสียง)
func _reset_progress() -> void:
	for path in [Score.PATH, HintBook.PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	started = false
	level_index = 0
	sandbox = false
	load_current()
	menu.refresh()

func _level_key() -> String:
	return String(levels[level_index].level_key)

func _parts_by_key() -> Dictionary:
	var out := {}
	for data in [board.small, board.medium, board.big, board.compound, board.compound15, board.compound3]:
		out[HintBook.part_key(data)] = data
	return out

# เฉลยที่เปิดแล้วจะโชว์เงาเสมอ จึงไม่ต้องจ่ายซ้ำแม้กด Reset หรือกลับมาเล่นใหม่
func _refresh_hint() -> void:
	hud.hint_tickets = HintBook.tickets()
	if sandbox:
		board.hint_pieces = []
		return
	var key := _level_key()
	if not HintBook.has_solution(key):
		hud.hint_state = "none"
		board.hint_pieces = []
	elif HintBook.is_revealed(key):
		hud.hint_state = "shown"
		board.hint_pieces = HintBook.pieces(key, _parts_by_key())
	else:
		hud.hint_state = "ready" if hud.hint_tickets > 0 else "empty"
		board.hint_pieces = []

func _on_hint_pressed() -> void:
	if sandbox or hud.hint_state != "ready":
		return
	if HintBook.spend():
		HintBook.mark_revealed(_level_key())
	_refresh_hint()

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
	hud.bonus_text = ""
	var best := Score.load_best(String(level.level_key))
	if best == Vector2i.ZERO: 
		hud.best_text = ""
	else:
		hud.best_text = tr("Best %d p. / %d slots") % [best.x, best.y]
	if sandbox:
		hud.level_text = tr("SANDBOX")
		hud.hint_text = "HINT_SANDBOX"
		hud.has_next = false
	_refresh_hint()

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
	var first_clear := Score.load_best(key) == Vector2i.ZERO # ต้องเช็กก่อน save_best
	Score.save_best(key, pieces, area)
	if first_clear:
		HintBook.add_ticket(1)
		hud.bonus_text = tr("+1 hint ticket!")
	_refresh_hint()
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
