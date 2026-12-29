extends Node2D
# จอเกม: รับเมาส์ -> แก้ Board -> คำนวณใหม่ (_refresh) -> วาด (_draw)

const CELL := 72
const SOURCE := Vector2i(0, 2)
const NONE := Vector2i(-1, -1)
const CYCLE := 4.0
const BEAT := CYCLE / 24
const INK := Color("1f3a5f")
const BRASS := Color("c8a24a")
const GREY := Color("8a8a8a")
const WOOD := Color("7a4a1f")
const DRUM_Y := 575
const RESTART := Rect2(620, 390, 130, 34)
const NEXT := Rect2(760, 390, 130, 34)
const BIG := Rect2(168, 250, 240, 70)  # ปุ่มไปต่อของด่านเปิดเกม

var board: Board
var level := 0
var data: Dictionary
var locked: Array = []
var pins: Array = []
var tool: StringName
var rot := 0
var drag_from := NONE
var timeline := {}
var speeds := {}
var hits := {}
var status := ""
var score_text := ""
var won := false
var time := 0.0
var last_beat := -1
var playing := true
var slow := false
var players := {}

func _ready() -> void:
	position = Vector2(40, 40)
	for type: StringName in [&"bell", &"hammer"]:
		var p := AudioStreamPlayer.new()
		p.stream = Sound.bell() if type == &"bell" else Sound.hammer()
		add_child(p)
		players[type] = p
	_load_level(0)

# ---------- ด่าน ----------
func _load_level(n: int) -> void:
	level = n
	data = Levels.ALL[n]
	board = Board.new()
	pins = [[], [], [], []]
	locked = []
	tool = data.tools[0]
	rot = 0
	time = 0.0
	last_beat = -1
	drag_from = NONE
	playing = true
	_fix(SOURCE, &"source")
	for f: Array in data.get("fixed", []):
		_fix(Vector2i(f[0], f[1]), f[2])
	for y: int in data.get("wall", []):
		board.blocked[Vector2i(3, y)] = &"wall"
	for cell: Vector2i in data.targets:
		board.blocked[cell] = &"fan" if data.get("fans", {}).has(cell) else &"dial" if cell in data.get("dials", []) else (&"bell" if cell.y < 3 else &"hammer")
	_refresh()

func _fix(cell: Vector2i, type: StringName) -> void:
	board.place(cell, type)
	locked.append(cell)

# ---------- คำนวณ ----------
func _refresh() -> void:
	var links := board.links()
	timeline = Timeline.run(SOURCE, links, pins)
	speeds = Simulator.solve(SOURCE, links).speeds
	hits.clear()
	var list := []
	var problems: Array[String] = []
	for target: Vector2i in data.targets:
		var label := String(board.blocked[target]).capitalize()
		var rod := target + Vector2i.LEFT
		var cam := rod + Vector2i.LEFT
		var r: Dictionary = board.parts.get(rod, {})
		var c: Dictionary = board.parts.get(cam, {})
		if board.blocked[target] == &"fan":  # วัดว่าหมุนรวมกี่หน่วยต่อรอบ (24 = 1 รอบ)
			var end: Array = timeline.history[24].get(rod, [0, 1])
			var got_turn: float = float(end[0]) / end[1]
			if not speeds.has(rod):
				problems.append("Fan: the part on its left gets no power.")
			elif got_turn != data.fans[target]:
				problems.append("Fan: turns %s per cycle, wanted %s." % [got_turn / 24.0, data.fans[target] / 24.0])
		elif board.blocked[target] == &"dial":  # เจนีวาติดหน้าปัดเลย ไม่ใช้ก้าน
			cam = rod
			if board.parts.get(cam, {}).get("type") != &"geneva" or not speeds.has(cam):
				problems.append("Dial: needs a powered geneva on its left.")
				continue
			var g := {"cam": cam, "offset": board.parts[cam].rot * 6, "lobes": 1, "want": data.targets[target]}
			list.append(g)
			hits[target] = Cam.strikes(timeline.history, cam, g.offset, 1)
			if hits[target] != g.want:
				problems.append("Dial: steps on %s, wanted %s." % [hits[target], g.want])
		elif r.get("type") != &"rod" or r.rot % 2 != 0:
			problems.append(label + ": needs a flat rod on its left.")
		elif c.get("type") not in [&"cam", &"cam1"]:
			problems.append(label + ": needs a cam left of the rod.")
		elif not speeds.has(cam) or not timeline.history[0].has(cam):
			problems.append(label + ": the cam gets no power.")
		else:
			var lobes := 1 if c.type == &"cam1" else 2
			var t := {"cam": cam, "offset": c.rot * 6, "lobes": lobes, "want": data.targets[target]}
			list.append(t)
			hits[target] = Cam.strikes(timeline.history, cam, t.offset, lobes)
			var got: Array = hits[target].duplicate()
			got.sort()
			if got != data.targets[target]:
				problems.append("%s: hits on %s, wanted %s." % [label, got, data.targets[target]])
	won = problems.is_empty() and Contract.check(timeline, list).win
	for cell: Vector2i in board.parts:
		if board.parts[cell].type == &"clutch" and board.parts[cell].row == Board.NO_LEVER:
			problems.push_front("A clutch has no control rod: drag from the drum to it.")
	if not timeline.jam_beats.is_empty():
		won = false
	if won:
		status = "SOLVED!"
	elif not timeline.jam_beats.is_empty():
		status = "Jammed: two paths disagree."
	elif problems.is_empty():
		status = "The cam does not end where it started."
	else:
		status = problems[0]
	score_text = ""
	if won:
		var now := Score.of(board, locked, speeds)
		var best := Score.save_best(data.title, now)
		score_text = "Cost %d (best %d)   Area %d (best %d)   Friction %.1f (best %.1f)" % [
				now.cost, best.cost, now.area, best.area, now.friction, best.friction]

	var i := _current_step()
	if data.has("say") and i >= 0:  # ด่านเปิดเกม: เลือกชิ้นให้เลย ไม่ต้องกดคีย์
		tool = data.steps[i][1]
		rot = data.steps[i][3]

# ---------- อินพุต ----------
func _process(delta: float) -> void:
	if playing:
		time += delta * (0.25 if slow else 1.0)
	var beat := int(fposmod(time, CYCLE) / BEAT)
	if beat != last_beat:
		last_beat = beat
		for cell: Vector2i in hits:
			if beat in hits[cell]:
				players.get(board.blocked[cell], players[&"hammer"]).play()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: rot = (rot + 1) % 4
			KEY_SPACE: playing = not playing
			KEY_S: slow = not slow
			KEY_RIGHT: _step(1)
			KEY_LEFT: _step(-1)
			KEY_L: _load_level((level + 1) % Levels.ALL.size())
			_:
				var i: int = event.keycode - KEY_1
				if i >= 0 and i < data.tools.size():
					tool = data.tools[i]
	elif event is InputEventMouseButton:
		_mouse(event)

func _mouse(event: InputEventMouseButton) -> void:
	var m := get_local_mouse_position()
	var cell := Vector2i((m / CELL).floor())
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var owned := board.owner_of(cell)
		if owned != NONE and not owned in locked:
			board.remove(owned)
			_refresh()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:  # ปล่อยเมาส์ = จบการลาก
		if drag_from != NONE and cell != drag_from:
			if board.parts.get(drag_from, {}).get("type") == &"drum":
				board.add_lever(cell)
			else:
				board.add_belt(drag_from, cell)
			_refresh()
		drag_from = NONE
		return
	if data.has("say"):
		if won and BIG.has_point(m):
			_load_level(level + 1)
		elif not won:
			board.place(cell, tool, rot)
			_refresh()
		return
	for i in data.tools.size():
		if _tool_rect(i).has_point(m):
			tool = data.tools[i]
			return
	if RESTART.has_point(m):
		_load_level(level)
	elif NEXT.has_point(m) and won:
		_load_level((level + 1) % Levels.ALL.size())
	elif _has_drum() and Rect2(0, DRUM_Y, 576, 66).has_point(m):
		var row: Array = pins[int((m.y - DRUM_Y) / 22)]
		var b := int(m.x / 24)
		if b in row:
			row.erase(b)
		else:
			row.append(b)
		_refresh()
	elif board.parts.get(cell, {}).get("type") in [&"pulley", &"drum", &"bevel", &"sprocket", &"dynamo"]:
		drag_from = cell
	else:
		board.place(cell, tool, rot)
		_refresh()

func _step(dir: int) -> void:
	playing = false
	time = maxi(int(time / BEAT) + dir, 0) * BEAT + 0.001

func _has_drum() -> bool:
	return &"drum" in data.tools or board.drum_cell() != NONE

func _tool_rect(i: int) -> Rect2:
	return Rect2(i * 82, 442, 78, 32)

# ---------- วาด ----------
func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL

func _turned(beat: int, cell: Vector2i) -> float:
	var a: Array = timeline.history[beat].get(cell, [0, 1])
	return float(a[0]) / a[1]

func _draw() -> void:
	var beat_f := fposmod(time, CYCLE) / BEAT
	draw_rect(Rect2(-position, get_viewport_rect().size), Color("23272e"))  # พื้นเข้ม ตัวหนังสืออ่านออก
	_draw_board(int(beat_f))
	for cell: Vector2i in board.parts:
		_draw_part(cell, beat_f)
	_draw_links()
	_text(Vector2(SOURCE) * CELL + Vector2(10, CELL + 18), "POWER", Color("7a2e2e"), 16)
	if data.has("say"):
		if data.has("timeline"):
			_draw_timeline(beat_f)
		_draw_guide()
		_draw_intro()
		return
	_draw_tools()
	_draw_timeline(beat_f)
	_draw_panel()
	_draw_guide()

func _draw_board(beat: int) -> void:
	draw_rect(Rect2(Vector2.ZERO, Board.SIZE * CELL), Color("f3e9d2"))
	for x in Board.SIZE.x:
		if not data.has("say"):
			_text(Vector2(x * CELL + 32, -8), "ABCDEFGH"[x], Color.WHITE)
		for y in Board.SIZE.y:
			draw_rect(Rect2(x * CELL, y * CELL, CELL, CELL), INK, false, 1.0)
	for y in Board.SIZE.y:
		if not data.has("say"):
			_text(Vector2(-18, y * CELL + 42), str(y + 1), Color.WHITE)
	for cell: Vector2i in board.blocked:
		var pos := Vector2(cell) * CELL
		if board.blocked[cell] == &"wall":
			draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("5b4a3a"))
			continue
		var struck: bool = beat in hits.get(cell, [])
		if board.blocked[cell] == &"fan":
			var left := cell + Vector2i.LEFT
			var spin := TAU * (int(time / CYCLE) * _turned(24, left) + _turned(beat, left)) / 24
			for i in 3:
				draw_line(_center(cell), _center(cell) + Vector2.from_angle(spin + i * TAU / 3) * 30, WOOD, 12.0)
			_text(pos + Vector2(4, CELL - 4), "fan x%s" % (data.fans[cell] / 24.0))
			continue
		if board.blocked[cell] == &"dial":
			var turn: float = int(time / CYCLE) * hits.get(cell, []).size()
			for h: int in hits.get(cell, []):
				turn += clampf((fposmod(time, CYCLE) / BEAT - h) / 6.0, 0.0, 1.0)
			for i in 4:
				var arm := Vector2.from_angle((turn + i) * PI / 2) * 30
				draw_line(_center(cell), _center(cell) + arm, WOOD, 8.0)
			_text(pos + Vector2(8, CELL - 4), "dial")
			continue
		var c := _center(cell)
		var tone := Color("e0a800") if struck else WOOD
		if board.blocked[cell] == &"bell":
			var shake := sin(time * 60) * 0.25 if struck else 0.0
			draw_set_transform(c, shake)
			draw_colored_polygon(PackedVector2Array([Vector2(-28, 20), Vector2(-20, 10), Vector2(-17, -14),
					Vector2(-8, -24), Vector2(8, -24), Vector2(17, -14), Vector2(20, 10), Vector2(28, 20)]), tone)
			draw_circle(Vector2(0, 24), 6, tone)
			draw_circle(Vector2(0, -26), 5, tone)
			draw_set_transform(Vector2.ZERO)
		else:  # ค้อน
			var angle := -0.7 if struck else 0.0
			draw_set_transform(c, angle)
			draw_rect(Rect2(-4, -10, 8, 36), tone)
			draw_rect(Rect2(-22, -24, 44, 18), tone)
			draw_set_transform(Vector2.ZERO)
		_text(pos + Vector2(8, CELL - 4), board.blocked[cell])
		if struck:
			_text(pos + Vector2(0, -6), "DING!" if board.blocked[cell] == &"bell" else "BANG!", Color("b03a3a"), 28)

func _draw_part(cell: Vector2i, beat_f: float) -> void:
	var part: Dictionary = board.parts[cell]
	var size: int = part.size
	var c := (Vector2(cell) + Vector2.ONE * size / 2.0) * CELL
	var beat := int(beat_f)
	var color := Color("7a2e2e") if cell == SOURCE else (BRASS if speeds.has(cell) else GREY)
	var turned := int(time / CYCLE) * _turned(24, cell) + lerpf(_turned(beat, cell), _turned(beat + 1, cell), beat_f - beat)
	var axis := Vector2.RIGHT if part.rot % 2 == 0 else Vector2.DOWN
	match part.type:
		&"rod":
			draw_line(c - axis * 36, c + axis * 36, WOOD, 10.0)
		&"clutch", &"rev", &"two":
			if part.type == &"clutch" and not beat in pins[part.row]:
				color = GREY
			draw_line(c - axis * 36, c + axis * 36, color, 14.0)
			draw_rect(Rect2(c - Vector2(20, 20), Vector2(40, 40)), color)
			if part.type == &"rev":
				_text(c + Vector2(-8, 6), "<>", INK, 18)
			elif part.type == &"two":
				_text(c + Vector2(-8, 6), "x2", INK, 18)
		&"drum":
			draw_circle(c, 29, WOOD)
			for i in 6:
				draw_circle(c + Vector2.from_angle(i * TAU / 6 + TAU * beat_f / 24) * 18, 4, Color.WHITE)
		_:
			var angle := (cell.x + cell.y) % 2 * PI / 8 + TAU * turned / 24
			for i in 8 * size:
				draw_line(c, c + Vector2.from_angle(angle + i * TAU / (8 * size)) * (36 * size + 4), color, 9.0)
			draw_circle(c, 36 * size - 5, color)
			draw_line(c, c + Vector2.from_angle(angle) * (36 * size - 8), INK, 3.0)
			var tip := Vector2.from_angle(TAU * (part.rot * 6 + turned) / 24) * 32
			if part.type == &"cam":
				draw_line(c - tip, c + tip, WOOD, 16.0)
			elif part.type == &"cam1":
				draw_line(c, c + tip, WOOD, 16.0)
			elif part.type == &"geneva":
				draw_arc(c, 24, 0, TAU, 32, WOOD, 4.0)
				draw_circle(c + tip * 0.75, 9, WOOD)
			elif part.type == &"pulley":
				draw_arc(c, 18, 0, TAU, 32, INK, 6.0)
			if part.type in [&"comp", &"worm"]:  # ลูกศร = ด้านออกพิเศษ
				var out := Vector2.from_angle(part.rot * PI / 2) * 30
				draw_line(c, c + out, Color("7a2e2e"), 8.0)
				draw_circle(c + out, 7, Color("7a2e2e"))
				_text(c + Vector2(-16, -12), "x2" if part.type == &"comp" else "1:8")
			elif part.type == &"bevel":
				draw_rect(Rect2(c - Vector2(13, 13), Vector2(26, 26)), INK, false, 5.0)
			elif part.type == &"sprocket":
				draw_arc(c, 16, 0, TAU, 8, INK, 6.0)
			if part.type in [&"diff", &"dynamo", &"motor"]:
				draw_circle(c, 17, Color("f3e9d2"))
				_text(c + Vector2(-13, 6), {&"diff": "AVG", &"dynamo": "GEN", &"motor": "MOT"}[part.type])
			draw_circle(c, 5, INK)

func _draw_links() -> void:
	for belt in board.belts:
		var a := _center(belt[0])
		var b := _center(belt[1])
		var side := (b - a).normalized().orthogonal() * 18
		for s: Vector2 in [side, -side]:
			draw_line(a + s, b + s, Color(0.3, 0.18, 0.1, 0.7), 5.0)
	for l in board.levers:
		var at := _center(board.drum_cell())
		for cell: Vector2i in l.cells:
			draw_line(at, _center(cell), Color(0.1, 0.4, 0.4, 0.8), 4.0)
			at = _center(cell)
		_text(at + Vector2(8, -8), str(board.parts[l.clutch].row + 1))
	if drag_from != NONE:
		draw_line(_center(drag_from), get_local_mouse_position(), INK, 2.0)

func _draw_tools() -> void:
	for i in data.tools.size():
		var r := _tool_rect(i)
		var on: bool = tool == data.tools[i]
		draw_rect(r, BRASS if on else Color("f3e9d2"))
		draw_rect(r, INK, false, 2.0)
		_text(r.position + Vector2(8, 21), "%d %s" % [i + 1, data.tools[i]])

func _draw_timeline(beat_f: float) -> void:
	var y := 490
	for target: Vector2i in data.targets:
		if board.blocked[target] == &"fan":
			continue
		for b in 24:
			var box := Rect2(b * 24, y, 22, 22)
			var wanted: bool = b in data.targets[target]
			if b in hits.get(target, []):
				draw_rect(box, Color("4f8a4f") if wanted else Color("b03a3a"))
			draw_rect(box, Color.WHITE if wanted else GREY, false, 3.0 if wanted else 1.0)
		_text(Vector2(584, y + 16), board.blocked[target], Color.WHITE)
		y += 30
	draw_line(Vector2(beat_f * 24, 486), Vector2(beat_f * 24, y), Color("ff5050"), 2.0)
	if _has_drum():
		for row in 3:
			for b in 24:
				draw_rect(Rect2(b * 24, DRUM_Y + row * 22, 22, 20), BRASS, b in pins[row])
			_text(Vector2(584, DRUM_Y + row * 22 + 15), "drum row %d" % (row + 1), Color.WHITE)

func _draw_panel() -> void:
	_text(Vector2(620, 434), score_text, Color("7fd07f"))
	_text(Vector2(620, 16), "%s   (%d/%d)" % [data.title, level + 1, Levels.ALL.size()], Color.WHITE, 22)
	draw_multiline_string(ThemeDB.fallback_font, Vector2(620, 56), data.text,
			HORIZONTAL_ALIGNMENT_LEFT, 540, 16, -1)
	_text(Vector2(620, 300), "Goal: hit on the white boxes.", Color.WHITE)
	var i := _current_step()
	var msg := status
	if i >= 0 and not won:
		msg = "STEP %d/%d: %s" % [i + 1, data.steps.size(), _hint(data.steps[i])]
	draw_multiline_string(ThemeDB.fallback_font, Vector2(620, 340), msg,
			HORIZONTAL_ALIGNMENT_LEFT, 540, 20, -1, Color("7fd07f") if won else Color("ffd966"))
	_text(Vector2(620, 276), data.zone, Color("ffd966"), 18)
	for pair: Array in [[RESTART, "Restart", true], [NEXT, "Next level", won]]:
		draw_rect(pair[0], BRASS if pair[2] else GREY)
		_text(pair[0].position + Vector2(20, 23), pair[1])
	_text(Vector2(620, 460), "Left click: place   Right click: remove   R: turn (now %d)\nSpace: pause   S: slow   Arrows: step   L: skip" % (rot * 90), Color.WHITE)

func _text(pos: Vector2, text: String, color := INK, size := 14) -> void:
	draw_multiline_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, -1, color)

# ---------- tutorial แบบวางตามเงา ----------
func _current_step() -> int:
	var steps: Array = data.get("steps", [])
	for i in steps.size():
		if not _step_done(steps[i]):
			return i
	return -1

# ชิ้นที่หมุนแล้วมีผล: มีกี่ท่าที่ต่างกัน
func _turns(type: StringName) -> int:
	if type in [&"cam1", &"geneva", &"comp", &"worm"]:
		return 4
	return 2 if type in [&"cam", &"rod", &"clutch", &"rev", &"two"] else 1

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

func _name(cell: Vector2i) -> String:
	return "ABCDEFGH"[cell.x] + str(cell.y + 1)

func _hint(s: Array) -> String:
	match s[0]:
		"belt", "lever":
			return "Hold the mouse on %s and drag to %s." % [_name(s[1]), _name(s[2])]
		"pins":
			return "Fill only the first 12 boxes of drum row 1."
	if board.parts.has(s[2]):
		return "Right click %s to remove it." % _name(s[2])
	if tool != s[1]:
		return "Press %d to pick the %s." % [data.tools.find(s[1]) + 1, s[1]]
	if rot % _turns(s[1]) != s[3] % _turns(s[1]):
		return "Press R until turn shows %d." % (s[3] * 90)
	return "Click %s to place the %s." % [_name(s[2]), s[1]]

func _draw_guide() -> void:
	var i := _current_step()
	if i < 0 or won:
		return
	var s: Array = data.steps[i]
	var glow := Color(0.2, 0.8, 0.3, 0.35 + 0.25 * sin(Time.get_ticks_msec() / 150.0))
	match s[0]:
		"belt", "lever":
			draw_line(_center(s[1]), _center(s[2]), glow, 10.0)
			for cell: Vector2i in [s[1], s[2]]:
				draw_circle(_center(cell), 30, glow)
		"pins":
			draw_rect(Rect2(0, DRUM_Y, 288, 22), glow)
		_:
			var n: int = {&"gear2": 2, &"gear3": 3}.get(s[1], 1)
			draw_rect(Rect2(Vector2(s[2]) * CELL, Vector2.ONE * CELL * n), glow)
			_text(Vector2(s[2]) * CELL + Vector2(8, 40), s[1], INK, 18)
			if tool != s[1]:
				draw_rect(_tool_rect(data.tools.find(s[1])), glow)

# ---------- ด่านเปิดเกม: ข้อความใหญ่ ทีละอย่าง ----------
func _draw_intro() -> void:
	_text(Vector2(620, 100), data.head, Color.WHITE, 40)
	var i := _current_step()
	if i >= 0:
		_text(Vector2(620, 190), data.say[i], Color("ffd966"), 26)
		var tip := Vector2(data.steps[i][2]) * CELL + Vector2(36, -6 - 8 * absf(sin(Time.get_ticks_msec() / 200.0)))
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-18, -28), tip + Vector2(18, -28)]), Color("2f9e44"))
	elif won:
		_text(Vector2(620, 190), "You did it!", Color("7fd07f"), 32)
		draw_rect(BIG, Color("2f9e44"))
		draw_rect(BIG, Color.WHITE, false, 4.0)
		_text(BIG.position + Vector2(68, 46), "NEXT  >", Color.WHITE, 30)
