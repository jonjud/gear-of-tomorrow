extends Node2D
# จอเกม: รับเมาส์ -> แก้ Board -> คำนวณใหม่ (_refresh) -> วาด (_draw)
# หลักออกแบบ: เป้าหมายและวิธีทำงานต้อง "เห็น" ได้ ไม่ต้องอ่านคู่มือ

const CELL := 76.0
const ORIGIN := Vector2(40, 96)
const SOURCE := Vector2i(0, 2)
const NONE := Vector2i(-1, -1)
const CYCLE := 4.0
const BEAT := CYCLE / 24
const TRAY_Y := 564.0
const DRUM := Rect2(40, 642, 528, 66)
const NEXT := Rect2(1010, 626, 230, 70)
const RESTART := Rect2(680, 640, 100, 40)
const PLAY := Rect2(790, 640, 90, 40)
const SLOW := Rect2(890, 640, 90, 40)
const LANG := Rect2(1180, 22, 62, 34)
const CARD := Rect2(884, 100, 356, 420)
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
	return true

# แถวคะแนนที่คลิกเพื่อเปิดเครื่องสถิติ
func _best_row(m: Vector2) -> String:
	for i in 3:
		if Rect2(680, 580 + i * 18, 320, 18).has_point(m):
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
			elif float(end[0]) / end[1] != data.fans[target]:
				problems.append(t("fan_wrong"))
		elif kind == &"dial":  # เจนีวาติดหน้าปัดเลย ไม่ใช้ก้าน
			if r.get("type") != &"geneva" or not speeds.has(rod):
				problems.append(t("dial_need"))
				continue
			var g := {"cam": rod, "offset": r.rot * 6, "lobes": 1, "want": data.targets[target]}
			list.append(g)
			hits[target] = Cam.strikes(timeline.history, rod, g.offset, 1)
			if hits[target] != g.want:
				problems.append(t("wrong") % label)
		elif r.get("type") != &"rod" or r.rot % 2 != 0:
			problems.append(t("need_rod") % label)
		elif c.get("type") not in [&"cam", &"cam1"]:
			problems.append(t("need_cam") % label)
		elif not speeds.has(cam) or not timeline.history[0].has(cam):
			problems.append(t("no_power") % label)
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
	won = problems.is_empty() and timeline.jam_beats.is_empty() and Contract.check(timeline, list).win
	for cell: Vector2i in board.parts:
		if board.parts[cell].type in [&"clutch", &"rev", &"two"] and board.parts[cell].row == Board.NO_LEVER:
			problems.push_front(t("no_lever"))
	if won:
		status = t("won")
	elif not timeline.jam_beats.is_empty():
		status = t("jam")
	elif problems.is_empty():
		status = t("open_loop")
	else:
		status = problems[0]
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
	elif event is InputEventMouseMotion and painting >= 0:
		_paint(get_local_mouse_position())

func _rotate_tool() -> void:
	rot = (rot + 1) % 4

func _cell_at(m: Vector2) -> Vector2i:
	var cell := Vector2i(((m - ORIGIN) / CELL).floor())
	return cell if Rect2i(Vector2i.ZERO, Board.SIZE).has_point(cell) else NONE

func _mouse(event: InputEventMouseButton) -> void:
	var m := get_local_mouse_position()
	var cell := _cell_at(m)
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_rotate_tool()
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var owned := board.owner_of(cell)
		if owned != NONE and not owned in locked:
			board.remove(owned)
			_play("remove")
			_refresh()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:  # ปล่อยเมาส์ = จบการลาก
		painting = -1
		if drag_from != NONE and cell != NONE and cell != drag_from:
			var ok := board.add_lever(cell) if board.parts.get(drag_from, {}).get("type") == &"drum" else board.add_belt(drag_from, cell)
			if ok:
				_play("place")
				_refresh()
		drag_from = NONE
		return
	if LANG.has_point(m):
		lang = 1 - lang
		_refresh()
		_save_progress()
		return
	for i in Levels.ALL.size():
		if i <= reached and _pip(i).grow(3).has_point(m):
			_load_level(i)
			return
	if won and NEXT.has_point(m):
		_load_level((level + 1) % Levels.ALL.size())
	elif RESTART.has_point(m):
		_clear_last()
		_load_level(level)
	elif _best_row(m) != "":
		if _restore(_best_row(m)):
			_play("place")
			_refresh()
	elif PLAY.has_point(m):
		playing = not playing
	elif SLOW.has_point(m):
		slow = not slow
	elif _has_drum() and _drum_area().has_point(m):
		var row := int((m.y - DRUM.position.y) / 22)
		var b := int((m.x - DRUM.position.x) / 22)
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
		# คลิกชิ้นที่ตัวเองวางไว้ = หมุนมัน
		if not owned in locked and _turns(board.parts[owned].type) > 1:
			board.parts[owned].rot = (board.parts[owned].rot + 1) % 4
			_play("place")
			_refresh()
	elif board.place(cell, tool, rot):
		_play("place")
		_refresh()

func _paint(m: Vector2) -> void:
	if not _drum_area().has_point(m):
		return
	var row: Array = pins[int((m.y - DRUM.position.y) / 22)]
	var b := int((m.x - DRUM.position.x) / 22)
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
	return Rect2(DRUM.position, Vector2(DRUM.size.x, _drum_rows() * 22))

func _tool_rect(i: int) -> Rect2:
	return Rect2(40 + i * 80, TRAY_Y, 74, 72)

func _pip(i: int) -> Rect2:
	return Rect2(680 + i * 17, 64, 13, 10)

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

func _draw() -> void:
	var beat_f := fposmod(time, CYCLE) / BEAT
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), ArtKit.PAPER)
	_draw_header()
	_draw_board(int(beat_f))
	draw_set_transform(ORIGIN)
	ArtKit.machine(self, board, timeline, speeds, pins, time, CYCLE, CELL)
	draw_set_transform(Vector2.ZERO)
	_text(_center(SOURCE) + Vector2(0, 58), t("source"), 15, ArtKit.RED, true)
	for i in data.targets.size():
		_draw_goal(i, data.targets.keys()[i], beat_f)
	_draw_card()
	_draw_tray()
	_draw_drum(beat_f)
	_draw_footer()
	_draw_hover()
	_draw_guide()

func _draw_header() -> void:
	var names: Array[String] = []
	for cell: Vector2i in data.targets:
		names.append(t(board.blocked[cell]) if lang == 0 else t(board.blocked[cell]).to_lower())
	var kind: StringName = board.blocked[data.targets.keys()[0]]
	var goal := t("goal_fan") if kind == &"fan" else t("goal_dial") if kind == &"dial" else t("goal_strike") % t("and").join(names)
	_text(Vector2(40, 58), goal, 30)
	_text(Vector2(680, 44), "%d / %d  ·  %s" % [level + 1, Levels.ALL.size(), t(data.zone)], 20)
	for i in Levels.ALL.size():
		draw_rect(_pip(i), ArtKit.BRASS if i == level else ArtKit.INK if i <= reached else ArtKit.GREY)
		var p: Dictionary = Levels.ALL[i]
		if p.has("par"):  # จุดดาวใต้ด่านปริศนา
			var got := Score.stars(Score.load_best(p.title), p.par)
			for k in 3:
				draw_circle(_pip(i).position + Vector2(2 + k * 4.5, 14), 2.0, ArtKit.GOLD if got[k] else Color(ArtKit.GREY, 0.6))
	_button(LANG, "EN" if lang == 0 else "ไทย", ArtKit.PAPER, 15)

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

# "นาฬิกาเป้าหมาย" อยู่ข้างของที่ต้องตี: วงทอง = ต้องโดน, เขียว = โดนแล้ว, ✕ แดง = ผิด
func _draw_goal(i: int, cell: Vector2i, beat_f: float) -> void:
	var kind: StringName = board.blocked[cell]
	var y := clampf(_center(cell).y, 190.0, 450.0)
	if data.targets.size() > 1:
		y = 186.0 + i * 222
	var c := Vector2(776, y)
	draw_line(_center(cell) + Vector2(38, 0), c + Vector2(-86, 0), Color(ArtKit.INK, 0.35), 3.0)
	var done := false
	draw_circle(c, 86, Color("faf3e0"))
	draw_arc(c, 86, 0, TAU, 64, ArtKit.INK, 2.0, true)
	if kind == &"fan":
		var end: Array = timeline.history[24].get(cell + Vector2i.LEFT, [0, 1])
		done = speeds.has(cell + Vector2i.LEFT) and float(end[0]) / end[1] == data.fans[cell]
		ArtKit.target(self, &"fan", c, 130, false, _target_angle(cell, &"fan", ghost))
		_text(c + Vector2(0, -96), t("wanted"), 17, ArtKit.GOLD, true)
	else:
		var want: Array = data.targets[cell]
		var got: Array = hits.get(cell, [])
		for b in 24:
			var at := c + Vector2.from_angle(TAU * b / 24 - PI / 2) * 66
			var near := absf(beat_f - b - 0.5) < 1.0
			if b in want:
				if b in got:
					draw_circle(at, 15 if near else 12, ArtKit.GREEN)
					draw_polyline([at + Vector2(-6, 0), at + Vector2(-2, 5), at + Vector2(7, -5)], Color.WHITE, 3.0)
				else:
					draw_arc(at, 15 if near else 11, 0, TAU, 24, ArtKit.GOLD, 4.0, true)
			elif b in got:
				draw_line(at - Vector2(7, 7), at + Vector2(7, 7), ArtKit.RED, 4.0)
				draw_line(at + Vector2(-7, 7), at + Vector2(7, -7), ArtKit.RED, 4.0)
			else:
				draw_circle(at, 2.5, Color(ArtKit.INK, 0.35))
		draw_line(c, c + Vector2.from_angle(TAU * beat_f / 24 - PI / 2) * 80, ArtKit.RED, 2.0)
		ArtKit.target(self, kind, c, 54, int(beat_f) in got)
		var sorted := got.duplicate()
		sorted.sort()
		done = sorted == want
	_text(c + Vector2(0, 110), t(kind) + ("  ✓" if done else ""), 18, ArtKit.GREEN if done else ArtKit.INK, true)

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
	draw_rect(CARD, Color("faf3e0"))
	draw_rect(CARD, ArtKit.INK, false, 2.0)
	_text(Vector2(CARD.get_center().x, 142), info[lang], 26, ArtKit.INK, true)
	var d := _demo(type)
	var s := minf(64.0, minf(320.0 / d.size.x, 200.0 / d.size.y))
	var at := Vector2(CARD.get_center().x - d.size.x * s / 2, 280 - d.size.y * s / 2)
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
			var r := Rect2(CARD.position.x + 34 + b * 12, 392, 10, 12)
			draw_rect(r, ArtKit.BRASS if b < 12 else Color(ArtKit.GREY, 0.4))
			if b == beat:
				draw_rect(r.grow(2), ArtKit.RED, false, 2.0)
	_text(Vector2(CARD.get_center().x, 444), info[lang + 2], 19, ArtKit.INK, true)
	_text(Vector2(CARD.get_center().x, 508), _price_line(type), 14, ArtKit.RED, true)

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
		var on: bool = tool == data.tools[i]
		draw_rect(r, Color("ffe9a8") if on else Color("faf3e0"))
		draw_rect(r, ArtKit.INK, false, 4.0 if on else 1.5)
		var type: StringName = data.tools[i]
		var s := 46.0 / float({&"gear2": 2, &"gear3": 3}.get(type, 1))
		ArtKit.part(self, r.get_center(), s, type, rot if on else 0)
		_text(r.position + Vector2(6, 17), str(i + 1), 13)
		var price := _price(type)
		if price != "":
			_text(r.position + Vector2(56, 68), price, 13, ArtKit.RED, true)

func _draw_drum(beat_f: float) -> void:
	if not _has_drum():
		return
	for row in _drum_rows():
		for b in 24:
			var box := Rect2(DRUM.position + Vector2(b * 22, row * 22), Vector2(20, 20))
			draw_rect(box, ArtKit.BRASS if b in pins[row] else Color("faf3e0"))
			draw_rect(box, Color(ArtKit.INK, 0.6 if b % 6 == 0 else 0.25), false, 1.0)
		_text(Vector2(DRUM.end.x + 8, DRUM.position.y + row * 22 + 16), str(row + 1), 14)
	var x := DRUM.position.x + beat_f * 22
	draw_line(Vector2(x, DRUM.position.y - 3), Vector2(x, _drum_area().end.y), ArtKit.RED, 2.0)

func _draw_footer() -> void:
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
	var owned := board.owner_of(_cell_at(get_local_mouse_position()))
	if i < 0 and not won and owned != NONE and not owned in locked:
		msg = t("yours")
	var color := ArtKit.GREEN if won else ArtKit.RED if not timeline.jam_beats.is_empty() else ArtKit.INK
	_text(Vector2(680, 572), msg, 26 if i >= 0 or won else 19, color)
	_draw_stars()
	if level >= 2:  # สองด่านแรกไม่มีปุ่มให้สับสน
		_button(RESTART, t("again"), ArtKit.PAPER)
		_button(PLAY, t("pause" if playing else "play"), ArtKit.PAPER)
		_button(SLOW, t("slow"), ArtKit.BRASS if slow else ArtKit.PAPER)
		_text(Vector2(680, 708), t("controls"), 12, Color(ArtKit.INK, 0.7))
	if won:
		var pulse := 3.0 + 3.0 * sin(Time.get_ticks_msec() / 200.0)
		draw_rect(NEXT.grow(pulse), Color(ArtKit.GREEN, 0.35))
		_button(NEXT, t("next" if level < Levels.ALL.size() - 1 else "first"), ArtKit.GREEN, 26, Color.WHITE)

# เป้าดาว 3 แกน โชว์ตั้งแต่ก่อนแก้ได้ ให้รู้ว่ายังทำได้ดีกว่านี้
func _draw_stars() -> void:
	if not data.has("par"):
		return
	var best := Score.load_best(data.title)
	var got := Score.stars(best, data.par)
	for i in 3:
		var key: String = ["cost", "area", "friction"][i]
		var y := 594.0 + i * 18
		_star(Vector2(687, y - 5), got[i])
		_text(Vector2(700, y), t("star_row") % [t(key), _num(now_score.get(key)), _num(best.get(key)), _num(data.par[i])] + ("  ▸" if saved_slots.has(key) else ""), 14,
			ArtKit.GREEN if got[i] else ArtKit.INK)
	if won and (record or not got.has(false)):
		_text(Vector2(1010, 614), t("all_stars" if not got.has(false) else "record"), 16, ArtKit.RED)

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
			draw_rect(Rect2(DRUM.position, Vector2(12 * 22, 22)).grow(3), glow, false, 5.0)
			_pointer(DRUM.position + Vector2(10 + fposmod(clock / 2.0, 1.0) * 250, 10), true)
		_:
			var n: int = {&"gear2": 2, &"gear3": 3}.get(s[1], 1)
			var box := Rect2(ORIGIN + Vector2(s[2]) * CELL, Vector2.ONE * CELL * n)
			if board.owner_of(s[2]) == NONE:
				draw_rect(box, glow)
				ArtKit.part(self, box.get_center(), CELL, s[1], s[3], 0.0, true, true, 0.0, 0.55)
			draw_rect(box, ArtKit.GREEN, false, 4.0)
			var bob := absf(sin(clock * 4))
			_pointer(box.get_center() + Vector2(8, 10) + Vector2(14, 14) * bob, bob < 0.2)
