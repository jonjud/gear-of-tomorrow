extends Node2D
# จอเกม: รับเมาส์ -> แก้ Board -> คำนวณใหม่ (_refresh) -> วาด (_draw)
# หลักออกแบบ: เป้าหมายและวิธีทำงานต้อง "เห็น" ได้ ไม่ต้องอ่านคู่มือ

const CELL := 80.0
const ORIGIN := Vector2(162, 70)
const SOURCE := Vector2i(0, 2)
const NONE := Vector2i(-1, -1)
const CYCLE := 4.0
const BEAT := CYCLE / 24
# ไทม์ไลน์ล่าง: เป้าหมายกับกระบอกหมุดใช้ 24 ช่องเดียวกัน
const TL := Vector2(162, 566)
const BW := 32.0
const RH := 28.0
const PREV := Rect2(820, 14, 36, 34)
const FORWARD := Rect2(1000, 14, 36, 34)
const LANG := Rect2(1202, 14, 62, 34)
const STATUS := Rect2(820, 70, 444, 74)
const TABLE := Rect2(820, 152, 444, 138)
const CARD := Rect2(820, 298, 444, 252)
const PLAY := Rect2(946, 566, 100, 38)
const SLOW := Rect2(1052, 566, 100, 38)
const BACK := Rect2(1158, 566, 50, 38)
const STEP := Rect2(1214, 566, 50, 38)
const UNDO := Rect2(946, 610, 154, 38)
const RESTART := Rect2(1110, 610, 154, 38)
const NEXT := Rect2(946, 656, 318, 56)
const PROGRESS := "user://progress.cfg"
const MACHINES := "user://machines.cfg"  # เครื่องของผู้เล่น: ล่าสุด + ดีสุดแต่ละแกน
const DRAGS := [&"pulley", &"drum", &"bevel", &"sprocket", &"dynamo"]

var board: Board
var level := 0
var reached := 0
var lang := 0  # 0 ไทย 1 อังกฤษ
var data: Dictionary
var locked: Array = []
var pins: Array = []
var tool: StringName
var rot := 0
var drag_from := NONE
var painting := -1  # กำลังลากปักหมุด: 1 ปัก 0 ถอน
var timeline := {}
var speeds := {}
var hits := {}
var ghost := {}     # เฉลยของด่านใบพัด ไว้วาดเงาตัวอย่าง
var status := ""
var now_score := {}   # คะแนนของเครื่องที่ชนะอยู่ตอนนี้
var record := false
var saved_slots := {}  # แกนที่มีเครื่องสถิติเก็บไว้
var won := false
var time := 0.0
var last_beat := -1
var playing := true
var slow := false
var sounds := {}
var demos := {}
var undo: Array = []
var press := NONE     # กดค้างบนชิ้นของตัวเอง: ลาก = ย้าย, ปล่อยที่เดิม = หมุน
var erasing := false
var problem_cell := NONE  # ช่องที่ต้องแก้ ไว้ตีกรอบบนกระดาน

func _ready() -> void:
	var file := ConfigFile.new()
	file.load(PROGRESS)
	lang = file.get_value("p", "lang", 0 if OS.get_locale_language() == "th" else 1)
	reached = clampi(file.get_value("p", "reached", 0), 0, Levels.ALL.size() - 1)
	_add_sound("bell", Sound.bell(), 0.0)
	_add_sound("hammer", Sound.hammer(), 0.0)
	_add_sound("tick", Sound.tick(), -8.0)
	for name in ["place", "remove", "complete", "jam"]:
		_add_sound(name, load("res://assets/audio/%s.wav" % name), -6.0)
	var bgm: AudioStreamOggVorbis = load("res://assets/audio/bgm.ogg")
	bgm.loop = true
	_add_sound("bgm", bgm, -18.0)
	sounds.bgm.play()
	_load_level(clampi(file.get_value("p", "level", 0), 0, reached))

func _add_sound(key: String, stream: AudioStream, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	sounds[key] = p

func _save_progress() -> void:
	var file := ConfigFile.new()
	file.set_value("p", "lang", lang)
	file.set_value("p", "reached", reached)
	file.set_value("p", "level", level)
	file.save(PROGRESS)

func t(key: String) -> String:
	return GuideText.UI[key][lang]

# ---------- ด่าน ----------
func _load_level(n: int) -> void:
	level = n
	reached = maxi(reached, n)
	data = Levels.ALL[n]
	pins = [[], [], [], []]
	locked = []
	board = _fresh_board(locked)
	tool = data.tools[0]
	rot = 0
	time = 0.0
	last_beat = -1
	drag_from = NONE
	painting = -1
	playing = true
	won = false
	record = false
	timeline = {}
	undo.clear()
	press = NONE
	erasing = false
	_restore("last")
	_make_ghost()
	_refresh()
	_save_progress()

func _fresh_board(fixed_cells: Array) -> Board:
	var b := Board.new()
	b.place(SOURCE, &"source")
	fixed_cells.append(SOURCE)
	for f: Array in data.get("fixed", []):
		b.place(Vector2i(f[0], f[1]), f[2])
		fixed_cells.append(Vector2i(f[0], f[1]))
	for y: int in data.get("wall", []):
		b.blocked[Vector2i(3, y)] = &"wall"
	for cell: Vector2i in data.targets:
		b.blocked[cell] = &"fan" if data.get("fans", {}).has(cell) else &"dial" if cell in data.get("dials", []) else (&"bell" if cell.y < 3 else &"hammer")
	return b

func _make_ghost() -> void:
	ghost = {}
	if not data.has("fans"):
		return
	var b := _fresh_board([])
	var p := [[], [], [], []]
	for s: Array in data.get("steps", []):
		match s[0]:
			"put": b.place(s[2], s[1], s[3])
			"belt": b.add_belt(s[1], s[2])
			"lever": b.add_lever(s[2])
			"pins": p[0] = range(12)
	ghost = Timeline.run(SOURCE, b.links(), p)

# ---------- บันทึกเครื่อง (เฉพาะด่านปริศนา) ----------
func _machine_file() -> ConfigFile:
	var file := ConfigFile.new()
	file.load(MACHINES)
	return file

func _snapshot() -> Dictionary:
	var parts := []
	for cell: Vector2i in board.parts:
		if not cell in locked:
			var p: Dictionary = board.parts[cell]
			parts.append([cell, p.type, p.rot])
	var rows: Array = board.levers.map(func(l): return board.parts[l.clutch].row)
	return {"parts": parts, "belts": board.belts.duplicate(true), "levers": board.levers.duplicate(true),
		"rows": rows, "pins": pins.duplicate(true), "score": now_score.duplicate()}

func _store(slot: String) -> void:
	if not data.has("par"):
		return
	var file := _machine_file()
	file.set_value(data.title, slot, _snapshot())
	file.save(MACHINES)

func _store_best() -> void:
	var file := _machine_file()
	for key: String in ["cost", "area", "friction"]:
		var old: Dictionary = file.get_value(data.title, key, {})
		if old.is_empty() or now_score[key] < old.score[key] - 0.001:
			_store(key)

func _clear_last() -> void:
	var file := _machine_file()
	if file.has_section_key(data.title, "last"):
		file.erase_section_key(data.title, "last")
		file.save(MACHINES)

# แทนเครื่องบนกระดานด้วยเครื่องที่บันทึกไว้
func _restore(slot: String) -> bool:
	if not data.has("par"):
		return false
	var saved: Dictionary = _machine_file().get_value(data.title, slot, {})
	if saved.is_empty():
		return false
	_apply(saved)
	return true

func _apply(saved: Dictionary) -> void:
	locked = []
	board = _fresh_board(locked)
	for p: Array in saved.parts:
		board.place(p[0], p[1], p[2])
	board.belts = saved.belts.duplicate(true)
	board.levers = saved.levers.duplicate(true)
	for i in board.levers.size():
		board.parts[board.levers[i].clutch].row = saved.rows[i]
	pins = saved.pins.duplicate(true)
	won = false

func _remember() -> void:
	undo.append(_snapshot())
	if undo.size() > 100:
		undo.pop_front()

func _undo() -> void:
	if not undo.is_empty():
		_apply(undo.pop_back())
		_refresh()

# ปุ่ม "เปิด" ของเครื่องสถิติในตารางคะแนน
func _open_rect(i: int) -> Rect2:
	return Rect2(TABLE.end.x - 66, TABLE.position.y + 34 + i * 34, 56, 28)

func _best_row(m: Vector2) -> String:
	for i in 3:
		if _open_rect(i).has_point(m):
			return ["cost", "area", "friction"][i]
	return ""

# ---------- คำนวณ ----------
func _refresh() -> void:
	var was_won := won
	var was_jammed: bool = not timeline.is_empty() and not timeline.jam_beats.is_empty()
	var links := board.links()
	timeline = Timeline.run(SOURCE, links, pins)
	speeds = Simulator.solve(SOURCE, links).speeds
	hits.clear()
	var list := []
	var problems: Array[String] = []
	var spots: Array[Vector2i] = []  # คู่กับ problems
	for target: Vector2i in data.targets:
		var kind: StringName = board.blocked[target]
		var label := t(kind)
		var rod := target + Vector2i.LEFT
		var cam := rod + Vector2i.LEFT
		var r: Dictionary = board.parts.get(rod, {})
		var c: Dictionary = board.parts.get(cam, {})
		if kind == &"fan":  # วัดว่าหมุนรวมกี่หน่วยต่อรอบ (24 = 1 รอบ)
			var end: Array = timeline.history[24].get(rod, [0, 1])
			if not speeds.has(rod):
				problems.append(t("fan_power"))
				spots.append(rod)
			elif float(end[0]) / end[1] != data.fans[target]:
				problems.append(t("fan_wrong"))
				spots.append(rod)
		elif kind == &"dial":  # เจนีวาติดหน้าปัดเลย ไม่ใช้ก้าน
			if r.get("type") != &"geneva" or not speeds.has(rod):
				problems.append(t("dial_need"))
				spots.append(rod)
				continue
			var g := {"cam": rod, "offset": r.rot * 6, "lobes": 1, "want": data.targets[target]}
			list.append(g)
			hits[target] = Cam.strikes(timeline.history, rod, g.offset, 1)
			if hits[target] != g.want:
				problems.append(t("wrong") % label)
				spots.append(target)
		elif r.get("type") != &"rod" or r.rot % 2 != 0:
			problems.append(t("need_rod") % label)
			spots.append(rod)
		elif c.get("type") not in [&"cam", &"cam1"]:
			problems.append(t("need_cam") % label)
			spots.append(cam)
		elif not speeds.has(cam) or not timeline.history[0].has(cam):
			problems.append(t("no_power") % label)
			spots.append(cam)
		else:
			var lobes := 1 if c.type == &"cam1" else 2
			var goal := {"cam": cam, "offset": c.rot * 6, "lobes": lobes, "want": data.targets[target]}
			list.append(goal)
			hits[target] = Cam.strikes(timeline.history, cam, goal.offset, lobes)
			var got: Array = hits[target].duplicate()
			got.sort()
			if got != data.targets[target]:
				var extra := got.any(func(b): return not b in data.targets[target])
				problems.append(t("wrong" if extra else "missed") % label)
				spots.append(target)
	won = problems.is_empty() and timeline.jam_beats.is_empty() and Contract.check(timeline, list).win
	for cell: Vector2i in board.parts:
		if board.parts[cell].type in [&"clutch", &"rev", &"two"] and board.parts[cell].row == Board.NO_LEVER:
			problems.push_front(t("no_lever"))
			spots.push_front(cell)
	problem_cell = NONE
	if won:
		status = t("won")
	elif not timeline.jam_beats.is_empty():
		status = t("jam") % (timeline.jam_beats[0] + 1)
	elif problems.is_empty():
		status = t("open_loop")
	else:
		status = problems[0]
		problem_cell = spots[0]
	if not timeline.jam_beats.is_empty() and not was_jammed:
		_play("jam")
	now_score = {}
	if not was_won:
		record = false
	now_score = Score.of(board, locked, speeds)  # โชว์ราคาสดระหว่างต่อ
	_store("last")
	if won:
		_store_best()
	saved_slots = {}
	var file := _machine_file()
	for key: String in ["cost", "area", "friction"]:
		if data.has("par") and file.has_section_key(data.title, key):
			saved_slots[key] = true
	if won:
		var old := Score.load_best(data.title)
		for key: String in old:
			if now_score[key] < old[key] - 0.001:
				record = true
		Score.save_best(data.title, now_score)
		if not was_won:
			_play("complete")
			reached = maxi(reached, mini(level + 1, Levels.ALL.size() - 1))
			_save_progress()
	var i := _current_step()
	if i >= 0:  # ด่านสอน: เลือกชิ้นและมุมให้เลย
		var s: Array = data.steps[i]
		if s[0] in ["put", "turn"]:
			tool = s[1]
			rot = s[3] if s[0] == "put" else 0
		elif s[0] != "pins":
			tool = board.parts.get(s[1], {}).get("type", tool)

func _play(key: String) -> void:
	if sounds.has(key):
		sounds[key].play()

# ---------- อินพุต ----------
func _process(delta: float) -> void:
	if playing:
		time += delta * (0.25 if slow else 1.0)
	var beat := int(fposmod(time, CYCLE) / BEAT)
	if beat != last_beat:
		last_beat = beat
		for cell: Vector2i in data.targets:
			if beat in hits.get(cell, []):
				_play("hammer" if board.blocked[cell] == &"hammer" else "bell")
			elif beat in data.targets[cell]:
				_play("tick")  # เสียงเบาบอกจังหวะที่ "ควร" ดัง
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Z: _undo()
			KEY_R: _rotate_tool()
			KEY_SPACE: playing = not playing
			KEY_S: slow = not slow
			KEY_M: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
			KEY_RIGHT: _step(1)
			KEY_LEFT: _step(-1)
			KEY_L:
				if OS.is_debug_build():
					_load_level((level + 1) % Levels.ALL.size())
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < data.tools.size():
					tool = data.tools[i]
	elif event is InputEventMouseButton:
		_mouse(event)
	elif event is InputEventMouseMotion:
		var m := get_local_mouse_position()
		if painting >= 0:
			_paint(m)
		elif erasing:
			_erase(_cell_at(m))

func _rotate_tool() -> void:
	rot = (rot + 1) % 4

func _cell_at(m: Vector2) -> Vector2i:
	var cell := Vector2i(((m - ORIGIN) / CELL).floor())
	return cell if Rect2i(Vector2i.ZERO, Board.SIZE).has_point(cell) else NONE

func _erase(cell: Vector2i) -> void:
	var owned := board.owner_of(cell)
	if owned != NONE and not owned in locked:
		_remember()
		board.remove(owned)
		_play("remove")
		_refresh()

func _rotate_part(cell: Vector2i) -> void:
	if not cell in locked and _turns(board.parts[cell].type) > 1:
		_remember()
		board.parts[cell].rot = (board.parts[cell].rot + 1) % 4
		_play("place")
		_refresh()

# ย้ายชิ้นที่ไม่มีสายหรือก้านผูกอยู่
func _move(from: Vector2i, to: Vector2i) -> void:
	var p: Dictionary = board.parts[from]
	if p.type == &"clutch" and p.row != Board.NO_LEVER:
		return
	var before := _snapshot()
	var type: StringName = p.type
	var turn: int = p.rot
	board.remove(from)
	if board.place(to, type, turn):
		undo.append(before)
		_play("place")
	else:
		_apply(before)
	_refresh()

func _mouse(event: InputEventMouseButton) -> void:
	var m := get_local_mouse_position()
	var cell := _cell_at(m)
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			var at := board.owner_of(cell)
			if at != NONE and at != SOURCE and _current_step() < 0:
				_rotate_part(at)
			else:
				_rotate_tool()
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		erasing = event.pressed
		if event.pressed:
			_erase(cell)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:  # ปล่อยเมาส์ = จบการลาก
		painting = -1
		if drag_from != NONE and cell != NONE and cell != drag_from:
			_remember()
			var ok := board.add_lever(cell) if board.parts.get(drag_from, {}).get("type") == &"drum" else board.add_belt(drag_from, cell)
			if ok:
				_play("place")
				_refresh()
			else:
				undo.pop_back()
		elif press != NONE and board.parts.has(press) and cell != NONE:
			if board.owner_of(cell) == press:
				_rotate_part(press)
			else:
				_move(press, cell)
		drag_from = NONE
		press = NONE
		return
	if LANG.has_point(m):
		lang = 1 - lang
		_refresh()
		_save_progress()
	elif PREV.has_point(m) and level > 0:
		_load_level(level - 1)
	elif FORWARD.has_point(m) and level < reached:
		_load_level(level + 1)
	elif won and NEXT.has_point(m):
		_load_level((level + 1) % Levels.ALL.size())
	elif RESTART.has_point(m):
		var keep := undo.duplicate()
		keep.append(_snapshot())
		_clear_last()
		_load_level(level)
		undo = keep
	elif UNDO.has_point(m):
		_undo()
	elif PLAY.has_point(m):
		playing = not playing
	elif SLOW.has_point(m):
		slow = not slow
	elif BACK.has_point(m):
		_step(-1)
	elif STEP.has_point(m):
		_step(1)
	elif _best_row(m) != "" and saved_slots.has(_best_row(m)):
		_remember()
		_restore(_best_row(m))
		_play("place")
		_refresh()
	elif _has_drum() and _drum_area().has_point(m):
		var row := int((m.y - _drum_area().position.y) / RH)
		var b := int((m.x - TL.x) / BW)
		_remember()
		painting = 0 if b in pins[row] else 1
		_paint(m)
	else:
		for i in data.tools.size():
			if _tool_rect(i).has_point(m):
				tool = data.tools[i]
				return
		if cell != NONE:
			_click_cell(cell)

func _click_cell(cell: Vector2i) -> void:
	var owned := board.owner_of(cell)
	var i := _current_step()
	if owned != NONE and board.parts[owned].type in DRAGS:
		drag_from = owned
	elif i >= 0:  # ด่านสอน วางได้เฉพาะตรงเงา กันหลงทาง
		var s: Array = data.steps[i]
		if s[0] == "put" and cell == s[2] and board.place(cell, s[1], s[3]):
			_play("place")
			_refresh()
		elif s[0] == "turn" and cell == s[2]:  # วางก่อน แล้วคลิกซ้ำให้หมุนเอง
			if not board.place(cell, s[1]):
				board.parts[cell].rot = (board.parts[cell].rot + 1) % 4
			_play("place")
			_refresh()
	elif owned != NONE:
		if not owned in locked:
			press = owned
	else:
		_remember()
		if board.place(cell, tool, rot):
			_play("place")
			_refresh()
		else:
			undo.pop_back()

func _paint(m: Vector2) -> void:
	if not _drum_area().has_point(m):
		return
	var row: Array = pins[int((m.y - _drum_area().position.y) / RH)]
	var b := int((m.x - TL.x) / BW)
	if painting == 1 and not b in row:
		row.append(b)
	elif painting == 0 and b in row:
		row.erase(b)
	else:
		return
	_refresh()

func _step(dir: int) -> void:
	playing = false
	time = maxi(int(time / BEAT) + dir, 0) * BEAT + 0.001

func _has_drum() -> bool:
	return &"drum" in data.tools or board.drum_cell() != NONE

func _drum_rows() -> int:
	var rows := 1
	for l: Dictionary in board.levers:
		rows = maxi(rows, board.parts[l.clutch].row + 1)
	return rows

func _drum_area() -> Rect2:
	return Rect2(TL + Vector2(0, data.targets.size() * RH), Vector2(24 * BW, _drum_rows() * RH))

func _tool_rect(i: int) -> Rect2:
	var step := minf(81.0, 486.0 / data.tools.size())
	return Rect2(16, 70 + i * step, 132, step - 6)

# ชิ้นที่หมุนแล้วมีผล: มีกี่ท่าที่ต่างกัน
func _turns(type: StringName) -> int:
	if type in [&"cam1", &"geneva", &"comp", &"worm"]:
		return 4
	return 2 if type in [&"cam", &"rod", &"clutch", &"rev", &"two"] else 1

# ---------- tutorial แบบวางตามเงา ----------
func _current_step() -> int:
	var steps: Array = data.get("steps", [])
	for i in steps.size():
		if not _step_done(steps[i]):
			return i
	return -1

func _step_done(s: Array) -> bool:
	match s[0]:
		"belt":
			return [s[1], s[2]] in board.belts or [s[2], s[1]] in board.belts
		"lever":
			return board.parts.get(s[2], {}).get("row", Board.NO_LEVER) != Board.NO_LEVER
		"pins":
			var p: Array = pins[0].duplicate()
			p.sort()
			return p == range(12)
	var part: Dictionary = board.parts.get(s[2], {})
	return part.get("type") == s[1] and part.rot % _turns(s[1]) == s[3] % _turns(s[1])

# ---------- วาด ----------
func _center(cell: Vector2i) -> Vector2:
	return ORIGIN + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL

func _text(pos: Vector2, s: String, size := 16, color := ArtKit.INK, center := false) -> void:
	ArtKit.text(self, pos, s, size, color, center)

func _button(r: Rect2, label: String, fill: Color, size := 17, color := ArtKit.INK) -> void:
	draw_rect(r, fill)
	draw_rect(r, ArtKit.INK, false, 2.0)
	_text(r.get_center() + Vector2(0, size * 0.4), label, size, color, true)

func _wrapped(pos: Vector2, text: String, width: float, size: int, color := ArtKit.INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_multiline_string(ArtKit.font, pos, text, align, width, size, -1, color)

func _panel(r: Rect2) -> void:
	draw_rect(r, Color("faf3e0"))
	draw_rect(r, Color(ArtKit.INK, 0.5), false, 1.5)

func _draw() -> void:
	var beat_f := fposmod(time, CYCLE) / BEAT
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), ArtKit.PAPER)
	_draw_header()
	_draw_board(int(beat_f))
	draw_set_transform(ORIGIN)
	ArtKit.machine(self, board, timeline, speeds, pins, time, CYCLE, CELL)
	draw_set_transform(Vector2.ZERO)
	_text(_center(SOURCE) + Vector2(0, 58), t("source"), 14, ArtKit.RED, true)
	_draw_status()
	_draw_stars()
	_draw_card()
	_draw_tray()
	_draw_timeline(beat_f)
	_draw_controls()
	_draw_problem()
	_draw_hover()
	_draw_guide()

func _draw_header() -> void:
	var names: Array[String] = []
	for cell: Vector2i in data.targets:
		names.append(t(board.blocked[cell]) if lang == 0 else t(board.blocked[cell]).to_lower())
	var kind: StringName = board.blocked[data.targets.keys()[0]]
	var goal := t("goal_fan") if kind == &"fan" else t("goal_dial") if kind == &"dial" else t("goal_strike") % t("and").join(names)
	_wrapped(Vector2(16, 34), goal, 790, 23)
	_text(Vector2(16, 58), t("how_fan" if kind == &"fan" else "how"), 14, Color(ArtKit.INK, 0.8))
	_button(PREV, "◀", ArtKit.PAPER, 16, ArtKit.INK if level > 0 else ArtKit.GREY)
	_text(Vector2(928, 38), "%d / %d" % [level + 1, Levels.ALL.size()], 22, ArtKit.INK, true)
	_button(FORWARD, "▶", ArtKit.PAPER, 16, ArtKit.INK if level < reached else ArtKit.GREY)
	var total := 0
	var have := 0
	for d: Dictionary in Levels.ALL:
		if d.has("par"):
			total += 3
			have += Score.stars(Score.load_best(d.title), d.par).count(true)
	_star(Vector2(1075, 31), true)
	_text(Vector2(1090, 38), "%d / %d" % [have, total], 18)
	_button(LANG, "EN" if lang == 0 else "ไทย", ArtKit.PAPER, 15)

# กรอบกะพริบบนช่องที่ต้องแก้ ให้ข้อความกับกระดานชี้ที่เดียวกัน
func _draw_problem() -> void:
	if won or problem_cell == NONE or _current_step() >= 0:
		return
	var owned := board.owner_of(problem_cell)
	var n: int = board.parts[owned].size if owned != NONE else 1
	var at := owned if owned != NONE else problem_cell
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 180.0)
	draw_rect(Rect2(ORIGIN + Vector2(at) * CELL, Vector2.ONE * CELL * n).grow(-2), Color(ArtKit.RED, pulse), false, 4.0)

func _draw_status() -> void:
	var i := _current_step()
	var msg := status
	if i >= 0 and not won:
		var s: Array = data.steps[i]
		var key: String = s[0]
		if key == "lever":
			key = "belt"
		elif key == "turn":
			key = "put" if board.owner_of(s[2]) == NONE else "turn"
		elif key == "put" and board.owner_of(s[2]) != NONE:
			key = "remove"
		msg = t(key)
		if key == "put":
			msg = msg % GuideText.PARTS[s[1]][lang]
	var bad: bool = not timeline.jam_beats.is_empty()
	var color := ArtKit.GREEN if won else ArtKit.RED if bad else ArtKit.INK
	_panel(STATUS)
	draw_rect(Rect2(STATUS.position, Vector2(7, STATUS.size.y)), ArtKit.GREEN if won else ArtKit.RED if bad else ArtKit.BRASS)
	_wrapped(STATUS.position + Vector2(18, 30), msg, STATUS.size.x - 26, 18, color)

func _draw_board(beat: int) -> void:
	var frame := Rect2(ORIGIN, Vector2(Board.SIZE) * CELL)
	draw_rect(frame, Color("faf3e0"))
	for x in Board.SIZE.x + 1:
		draw_line(ORIGIN + Vector2(x * CELL, 0), ORIGIN + Vector2(x * CELL, frame.size.y), Color(ArtKit.INK, 0.18), 1.0)
	for y in Board.SIZE.y + 1:
		draw_line(ORIGIN + Vector2(0, y * CELL), ORIGIN + Vector2(frame.size.x, y * CELL), Color(ArtKit.INK, 0.18), 1.0)
	draw_rect(frame.grow(4), ArtKit.INK, false, 3.0)
	for cell: Vector2i in board.blocked:
		var pos := ORIGIN + Vector2(cell) * CELL
		var kind: StringName = board.blocked[cell]
		if kind == &"wall":
			draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("6b5844"))
			for k in 4:
				draw_line(pos + Vector2(0, k * 19), pos + Vector2(CELL, k * 19), Color("4f4032"), 2.0)
				var x := 20.0 if k % 2 == 0 else 52.0
				draw_line(pos + Vector2(x, k * 19), pos + Vector2(x, (k + 1) * 19), Color("4f4032"), 2.0)
			continue
		var struck: bool = beat in hits.get(cell, [])
		if struck:
			draw_circle(_center(cell), 46, Color(ArtKit.GOLD, 0.3))
		ArtKit.target(self, kind, _center(cell), CELL, struck, _target_angle(cell, kind, timeline))
		if not won:
			_draw_slots(cell, kind)

# เส้นประบอกว่าก้าน/ลูกเบี้ยว ต้องอยู่ตรงไหน (ไม่ต้องจำกฎ)
func _draw_slots(cell: Vector2i, kind: StringName) -> void:
	if kind == &"fan":
		return
	var slots: Array = [&"geneva"] if kind == &"dial" else [&"rod", &"cam"]
	for i in slots.size():
		var at := cell + Vector2i.LEFT * (i + 1)
		if board.owner_of(at) != NONE or board.blocked.has(at):
			continue
		var c := _center(at)
		ArtKit.part(self, c, CELL, slots[i], 0, 0.0, false, true, 0.0, 0.25)
		var h := CELL * 0.46
		var corners := [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)]
		for k in 4:
			draw_dashed_line(corners[k], corners[(k + 1) % 4], Color(ArtKit.INK, 0.6), 2.0, 7.0)

func _target_angle(cell: Vector2i, kind: StringName, run: Dictionary) -> float:
	if kind == &"fan":
		return TAU * ArtKit.turned(run, cell + Vector2i.LEFT, time, CYCLE) / 24
	if kind == &"dial":
		var turn := float(int(time / CYCLE) * hits.get(cell, []).size())
		for h: int in hits.get(cell, []):
			turn += clampf((fposmod(time, CYCLE) / BEAT - h) / 3.0, 0.0, 1.0)
		return turn * PI / 2
	return 0.0

# การ์ด "ชิ้นนี้ทำอะไร" เล่นด้วยตัวจำลองจริง
func _demo(type: StringName) -> Dictionary:
	if demos.has(type):
		return demos[type]
	var spec := GuideText.demo(type)
	var b := Board.new()
	var size := Vector2i(1, 1)
	for p: Array in spec.p:
		var cell := Vector2i(p[0], p[1])
		b.place(cell, p[2], p[3] if p.size() > 3 else 0)
		size = size.max(cell + Vector2i.ONE * b.parts[cell].size)
	for l: Array in spec.get("belts", []):
		b.add_belt(Vector2i(l[0][0], l[0][1]), Vector2i(l[1][0], l[1][1]))
	var p := [[], [], [], []]
	if spec.has("lever"):
		b.add_lever(Vector2i(spec.lever[1][0], spec.lever[1][1]))
		p[0] = range(12)
	var run := Timeline.run(Vector2i(spec.p[0][0], spec.p[0][1]), b.links(), p)
	var moving: Dictionary = Simulator.solve(Vector2i(spec.p[0][0], spec.p[0][1]), b.links()).speeds
	if spec.has("target"):
		size = size.max(Vector2i(spec.target[0] + 1, spec.target[1] + 1))
	demos[type] = {"board": b, "pins": p, "run": run, "speeds": moving, "size": size, "spec": spec}
	return demos[type]

# ชี้ชิ้นไหน (บนกระดานหรือในถาด) การ์ดอธิบายชิ้นนั้น
func _card_type() -> StringName:
	var m := get_local_mouse_position()
	for i in data.tools.size():
		if _tool_rect(i).has_point(m):
			return data.tools[i]
	var owned := board.owner_of(_cell_at(m))
	if owned != NONE and owned != SOURCE:
		return board.parts[owned].type
	return tool

func _draw_card() -> void:
	var type := _card_type()
	var info: Array = GuideText.PARTS[type]
	_panel(CARD)
	_text(Vector2(CARD.get_center().x, 324), info[lang], 20, ArtKit.INK, true)
	var d := _demo(type)
	var s := minf(52.0, minf(400.0 / d.size.x, 112.0 / d.size.y))
	var at := Vector2(CARD.get_center().x - d.size.x * s / 2, 390 - d.size.y * s / 2)
	var beat := int(fposmod(time, CYCLE) / BEAT)
	draw_set_transform(at)
	for w: Array in d.spec.get("wall", []):
		draw_rect(Rect2(Vector2(w[0], w[1]) * s, Vector2(s, s)), Color("6b5844"))
	ArtKit.machine(self, d.board, d.run, d.speeds, d.pins, time, CYCLE, s)
	draw_set_transform(Vector2.ZERO)
	if d.spec.has("target"):
		var cell := Vector2i(d.spec.target[0], d.spec.target[1])
		var kind: StringName = d.spec.target[2]
		var v := ArtKit.turned(d.run, cell + Vector2i.LEFT, time, CYCLE)
		var period := 24.0 if type == &"cam1" else 12.0
		var struck := kind == &"bell" and fposmod(v, period) < 2.0
		ArtKit.target(self, kind, at + (Vector2(cell) + Vector2(0.5, 0.5)) * s, s, struck, floorf(v / 24) * PI / 2)
	if not d.board.levers.is_empty():  # ครึ่งรอบแรกมีหมุด
		for b in 24:
			var r := Rect2(CARD.position.x + 78 + b * 12, 450, 10, 8)
			draw_rect(r, ArtKit.BRASS if b < 12 else Color(ArtKit.GREY, 0.4))
			if b == beat:
				draw_rect(r.grow(2), ArtKit.RED, false, 2.0)
	_text(Vector2(CARD.get_center().x, 482), info[lang + 2], 16, ArtKit.INK, true)
	if data.has("par"):
		_text(Vector2(CARD.get_center().x, 540), _price_line(type), 13, ArtKit.RED, true)

func _price(type: StringName) -> String:
	if Score.LINK_PRICE.has(type):
		return "$%d" % Score.LINK_PRICE[type]
	return "$%d" % Score.PRICE[type] if Score.PRICE.has(type) else ""

func _price_line(type: StringName) -> String:
	if type == &"drum":
		return t("price_drum")
	if type == &"pulley":
		return t("price_belt") % Score.LINK_PRICE[type]
	if not Score.PRICE.has(type):
		return ""
	var n: int = {&"gear2": 2, &"gear3": 3}.get(type, 1)
	return t("price_part") % [Score.PRICE[type], n * n, _num(Score.FRICTION.get(type, 1.0))]

func _draw_tray() -> void:
	for i in data.tools.size():
		var r := _tool_rect(i)
		var type: StringName = data.tools[i]
		var on: bool = tool == type
		draw_rect(r, Color("ffe9a8") if on else Color("faf3e0"))
		draw_rect(r, ArtKit.INK, false, 4.0 if on else 1.5)
		var k := minf(34.0, r.size.y - 31) / float({&"gear2": 2, &"gear3": 3}.get(type, 1))
		ArtKit.part(self, r.position + Vector2(66, r.size.y * 0.39), k, type, rot if on else 0)
		_text(r.position + Vector2(6, 17), str(i + 1), 13)
		var price := _price(type)
		if price != "" and data.has("par"):
			_text(r.position + Vector2(110, 18), price, 13, ArtKit.RED, true)
		_text(r.position + Vector2(66, r.size.y - 8), GuideText.PARTS[type][lang], 13, ArtKit.INK, true)

# ไทม์ไลน์: แถวเป้าหมาย (ต้องการ vs ได้จริง) ตามด้วยแถวหมุด
func _draw_timeline(beat_f: float) -> void:
	var y := TL.y
	for cell: Vector2i in data.targets:
		var kind: StringName = board.blocked[cell]
		var got: Array = hits.get(cell, [])
		var sorted := got.duplicate()
		sorted.sort()
		var done: bool = kind != &"fan" and sorted == data.targets[cell]
		var label := t(kind)
		if kind != &"fan":
			label += "  %d/%d" % [data.targets[cell].filter(func(b): return b in got).size(), data.targets[cell].size()]
		_text(Vector2(16, y + 19), label + ("  ✓" if done else ""), 15, ArtKit.GREEN if done else ArtKit.INK)
		if kind == &"fan":
			var end: Array = timeline.history[24].get(cell + Vector2i.LEFT, [0, 1])
			_text(Vector2(TL.x + 8, y + 19), t("fan_row") % [_num(data.fans[cell] / 24.0), _num(float(end[0]) / end[1] / 24.0)], 15)
		else:
			for b in 24:
				var box := Rect2(TL.x + b * BW, y, BW - 2, RH - 3)
				var c := box.get_center()
				draw_rect(box, Color("faf3e0"))
				draw_rect(box, Color(ArtKit.INK, 0.5 if b % 6 == 0 else 0.15), false, 1.0)
				var want: bool = b in data.targets[cell]
				if b % 6 == 0 and not want and not b in got:
					_text(c + Vector2(0, 4), str(b + 1), 11, Color(ArtKit.INK, 0.55), true)
				if want and b in got:
					draw_rect(box.grow(-2), ArtKit.GREEN)
					draw_polyline([c + Vector2(-6, 0), c + Vector2(-2, 4), c + Vector2(6, -4)], Color.WHITE, 3.0)
				elif want:
					draw_arc(c, 8, 0, TAU, 20, ArtKit.GOLD, 3.5, true)
				elif b in got:
					draw_line(c - Vector2(6, 6), c + Vector2(6, 6), ArtKit.RED, 3.5)
					draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), ArtKit.RED, 3.5)
		y += RH
	if _has_drum():
		for row in _drum_rows():
			_text(Vector2(16, y + 19), t("lever_row") % (row + 1), 15)
			for b in 24:
				var box := Rect2(TL.x + b * BW, y, BW - 2, RH - 3)
				draw_rect(box, ArtKit.BRASS if b in pins[row] else Color("faf3e0"))
				draw_rect(box, Color(ArtKit.INK, 0.6 if b % 6 == 0 else 0.3), false, 1.0)
			y += RH
	for b: int in timeline.jam_beats:
		draw_rect(Rect2(TL.x + b * BW, TL.y, BW - 2, y - TL.y), Color(ArtKit.RED, 0.25))
	if y + 18 <= 720:
		_text(Vector2(TL.x, y + 14), t("legend_fan" if board.blocked[data.targets.keys()[0]] == &"fan" else "legend"), 12, Color(ArtKit.INK, 0.8))
	if board.blocked[data.targets.keys()[0]] == &"fan":  # ไม่มีช่องจังหวะ ไม่ต้องมีเข็ม
		return
	var x := TL.x + beat_f * BW
	draw_line(Vector2(x, TL.y - 6), Vector2(x, y), ArtKit.RED, 2.0)

func _draw_controls() -> void:
	_button(PLAY, t("pause" if playing else "play"), ArtKit.PAPER, 15)
	_button(SLOW, t("slow"), ArtKit.BRASS if slow else ArtKit.PAPER, 15)
	_button(BACK, "◀", ArtKit.PAPER, 14)
	_button(STEP, "▶", ArtKit.PAPER, 14)
	_button(UNDO, t("undo"), ArtKit.PAPER, 15, ArtKit.INK if not undo.is_empty() else ArtKit.GREY)
	_button(RESTART, t("again"), ArtKit.PAPER, 15)
	if won:
		var pulse := 2.0 + 2.0 * sin(Time.get_ticks_msec() / 200.0)
		draw_rect(NEXT.grow(pulse), Color(ArtKit.GREEN, 0.35))
		_button(NEXT, t("next" if level < Levels.ALL.size() - 1 else "first"), ArtKit.GREEN, 24, Color.WHITE)
	else:
		_wrapped(Vector2(NEXT.position.x, NEXT.position.y + 18), t("help"), NEXT.size.x, 13, Color(ArtKit.INK, 0.75))

# ตารางดาว 3 แกน: ตอนนี้ / ดีสุด / เป้า
func _draw_stars() -> void:
	if not data.has("par"):
		return
	_panel(TABLE)
	var x := TABLE.position.x
	var y := TABLE.position.y
	for c: Array in [["now", 170], ["best", 240], ["target", 310]]:
		_text(Vector2(x + c[1], y + 24), t(c[0]), 13, ArtKit.INK, true)
	var best := Score.load_best(data.title)
	var got: Array = Score.stars(best, data.par) if data.has("par") else [false, false, false]
	for i in 3:
		var key: String = ["cost", "area", "friction"][i]
		var at := y + 54 + i * 34
		if data.has("par"):
			_star(Vector2(x + 18, at - 6), got[i])
		_text(Vector2(x + 34, at), t(key), 15)
		_text(Vector2(x + 170, at), _num(now_score.get(key)), 20, ArtKit.INK, true)
		if data.has("par"):
			_text(Vector2(x + 240, at), _num(best.get(key)), 18, ArtKit.GREEN if got[i] else ArtKit.INK, true)
			_text(Vector2(x + 310, at), "≤ " + _num(data.par[i]), 18, ArtKit.GOLD, true)
			if saved_slots.has(key):
				_button(_open_rect(i), t("open"), ArtKit.PAPER, 13)
	if won and record:
		_text(Vector2(x + 396, y + 24), t("record"), 13, ArtKit.RED, true)

func _num(v: Variant) -> String:
	if v == null:
		return "-"
	return str(snappedf(float(v), 0.01)).trim_suffix(".0")

func _star(at: Vector2, on: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + Vector2.from_angle(TAU * i / 10 - PI / 2) * (7.0 if i % 2 == 0 else 3.0))
	if on:
		draw_colored_polygon(pts, ArtKit.GOLD)
	pts.append(pts[0])
	draw_polyline(pts, ArtKit.INK, 1.0, true)

# เงาของชิ้นที่ถืออยู่ ตามเมาส์ (เฉพาะด่านปริศนา)
func _draw_hover() -> void:
	var cell := _cell_at(get_local_mouse_position())
	if drag_from != NONE:
		draw_line(_center(drag_from), get_local_mouse_position(), ArtKit.GOLD, 5.0)
	elif cell != NONE and not won and _current_step() < 0 and board.owner_of(cell) == NONE and not board.blocked.has(cell):
		var size: int = {&"gear2": 2, &"gear3": 3}.get(tool, 1)
		ArtKit.part(self, ORIGIN + (Vector2(cell) + Vector2.ONE * size / 2.0) * CELL, CELL, tool, rot, 0.0, true, true, 0.0, 0.5)

func _pointer(at: Vector2, down: bool) -> void:
	var k := 0.85 if down else 1.0
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2.ZERO, Vector2(0, 34), Vector2(8, 27), Vector2(14, 40), Vector2(21, 37), Vector2(15, 24), Vector2(26, 23)]:
		pts.append(at + p * k * 1.2)
	draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	draw_polyline(pts, ArtKit.INK, 3.0, true)

func _draw_guide() -> void:
	var i := _current_step()
	if i < 0 or won:
		return
	var s: Array = data.steps[i]
	var clock := Time.get_ticks_msec() / 1000.0
	var glow := Color(ArtKit.GREEN, 0.3 + 0.2 * sin(clock * 6))
	match s[0]:
		"belt", "lever":
			var a := _center(s[1])
			var b := _center(s[2])
			draw_dashed_line(a, b, ArtKit.GREEN, 6.0, 14.0)
			draw_arc(a, 34, 0, TAU, 32, glow, 7.0)
			draw_arc(b, 34, 0, TAU, 32, glow, 7.0)
			var k := fposmod(clock / 1.6, 1.0)
			_pointer(a.lerp(b, smoothstep(0.15, 0.85, k)), k > 0.1 and k < 0.9)
		"pins":
			var row := _drum_area().position
			draw_rect(Rect2(row, Vector2(12 * BW, RH)).grow(3), glow, false, 5.0)
			_pointer(row + Vector2(10 + fposmod(clock / 2.0, 1.0) * 11 * BW, 10), true)
		_:
			var n: int = {&"gear2": 2, &"gear3": 3}.get(s[1], 1)
			var box := Rect2(ORIGIN + Vector2(s[2]) * CELL, Vector2.ONE * CELL * n)
			if board.owner_of(s[2]) == NONE:
				draw_rect(box, glow)
				ArtKit.part(self, box.get_center(), CELL, s[1], s[3], 0.0, true, true, 0.0, 0.55)
			draw_rect(box, ArtKit.GREEN, false, 4.0)
			var bob := absf(sin(clock * 4))
			_pointer(box.get_center() + Vector2(8, 10) + Vector2(14, 14) * bob, bob < 0.2)
