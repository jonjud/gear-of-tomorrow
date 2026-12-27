extends Node2D

const CELL := 72
const SOURCE := Vector2i(0, 2)
const NONE := Vector2i(-1, -1)
const SECONDS_PER_CYCLE := 4.0
const TOOLS := {KEY_1: &"gear", KEY_2: &"cam", KEY_3: &"pulley", KEY_4: &"clutch", KEY_5: &"rod"}
const DRUM_Y := 545
var targets := {}
var pins: Array = []
const INK := Color("1f3a5f")
const BEAT_SECONDS := SECONDS_PER_CYCLE / 24

var board := Board.new()
var time := 0.0
var tool: StringName = &"gear"
var rot := 0
var drag_from := NONE
var timeline := {}
var hits := {}
var won := false
var playing := true
var players := {} #Audio player
var last_beat := -1
var level := 0
var slow := false
const NEXT := {0: 10, 10: 11, 11: 12, 12: 1, 1: 3, 3: 0}
var locked: Array = []
const GUIDE := {
	0: ["TUTORIAL: Ring the bell!",
		"Pass the power from the red gear to the bell.",
		"Ring it on the beats with thick boxes.",
		"",
		"1) Press 1, place gears from B3 to E3",
		"2) Press 2, place a cam on F3 (it pushes the rod)",
		"3) Press 5, place a rod on G3",
		"",
		"Right click: remove    L: next level"],
	1: ["LEVEL 1: Two sounds, taking turns",
		"Ring the bell and the hammer on the thick boxes.",
		"",
		"1-5: pick a part    R: rotate before placing",
		"Belt: place 2 pulleys (3), drag one to the other",
		"Right click: remove    L: next level"],
	3: ["LEVEL 2: Play once",
		"Hammer first, then bell. Once per turn.",
		"",
		"Clutch (4): connects or cuts the power",
		"Click the drum row: when the clutch is connected",
		"Right click: remove    L: back to tutorial"],
	10: ["LESSON: Belt",
		"Gears can't pass the wall. A belt can.",
		"Using X+Number as column+row",
		"1) Press 3, place pulleys on B3 and E3",
		"2) hold left mouse one of them and Drag from one pulley to the other"],
	11: ["LESSON: Cam timing",
		"The cam decides WHEN the bell rings.",
		"Press 2, then R to turn it. Place it on F3.",
		"Wrong timing? Right click it and try again."],
	12: ["LESSON: Clutch",
		"Ring only ONCE per turn.",
		"1) Press 4, place the clutch on C3",
		"2) Click the first 12 boxes of the drum row"],
}

func _ready() -> void:
	position = Vector2(40, 40)
	for type: StringName in [&"bell", &"hammer"]:
		var p := AudioStreamPlayer.new()
		p.stream = Sound.bell() if type == &"bell" else Sound.hammer()
		add_child(p)
		players[type] = p
	_load_level(0)

func _fix(cell: Vector2i, type: StringName) -> void:
	board.place(cell, type)
	locked.append(cell)

func _load_level(n: int) -> void:
	level = n
	board = Board.new()
	pins.clear()
	locked.clear()
	drag_from = NONE
	time = 0.0
	rot = 0
	last_beat = -1
	_fix(SOURCE, &"source")
	targets = {Vector2i(7, 2): [0, 12]}
	if n == 1:
		targets = {Vector2i(7, 0): [0, 12], Vector2i(7, 5): [6, 18]}
		for y in range(1, 5):
			board.blocked[Vector2i(3, y)] = &"wall"
	elif n == 3:
		targets = {Vector2i(7, 0): [12], Vector2i(7, 5): [6]}
	elif n == 10:
		for y in 6:
			board.blocked[Vector2i(3, y)] = &"wall"
		_fix(Vector2i(5, 2), &"cam")
		_fix(Vector2i(6, 2), &"rod")
	elif n == 11:
		targets = {Vector2i(7, 2): [6, 18]}
		for x in range(1, 5):
			_fix(Vector2i(x, 2), &"gear")
		_fix(Vector2i(6, 2), &"rod")
	elif n == 12:
		targets = {Vector2i(7, 2): [12]}
		for x in [1, 3, 4]:
			_fix(Vector2i(x, 2), &"gear")
		_fix(Vector2i(5, 2), &"cam")
		_fix(Vector2i(6, 2), &"rod")
	for cell: Vector2i in targets:
		board.blocked[cell] = &"bell" if cell.y < 3 else &"hammer"
	_refresh()

func _process(delta: float) -> void:
	if playing:
		time += delta * (0.25 if slow else 1.0)
	var beat := int(fposmod(time, SECONDS_PER_CYCLE) / SECONDS_PER_CYCLE * 24)
	if playing and beat != last_beat:
		last_beat = beat
		for cell: Vector2i in targets:
			if beat in hits.get(cell, []):
				players[board.blocked[cell]].play()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if TOOLS.has(event.keycode):
			tool = TOOLS[event.keycode]
		elif event.keycode == KEY_R:
			rot = (rot + 1) % 4
		elif event.keycode == KEY_SPACE:
			playing = not playing
		elif event.keycode == KEY_L:
			_load_level(NEXT[level])
		elif event.keycode == KEY_S:
			slow = not slow
		elif event.keycode == KEY_RIGHT:
			_step(1)
		elif event.keycode == KEY_LEFT:
			_step(-1)
	elif event is InputEventMouseButton:
		var cell := Vector2i((get_local_mouse_position() / CELL).floor())
		var m := get_local_mouse_position()
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Rect2(0, DRUM_Y, 576, 22).has_point(m):
			var b := int(m.x / 24)
			if b in pins:
				pins.erase(b)
			else:
				pins.append(b)
			_refresh()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				if drag_from != NONE:
					board.add_belt(drag_from, cell)
				drag_from = NONE
			elif board.parts.get(cell, {}).get("type") == &"pulley":
				drag_from = cell
			else:
				board.place(cell, tool, rot, 0 if tool == &"clutch" else -1)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not cell in locked:
			board.remove(cell)
		_refresh()

# คำนวณใหม่ทุกครั้งที่กระดานเปลี่ยน
func _refresh() -> void:
	timeline = Timeline.run(SOURCE, board.links(), [pins])
	hits.clear()
	var list := []
	for target: Vector2i in targets:
		var rod := target + Vector2i.LEFT
		var cam := rod + Vector2i.LEFT
		var r: Dictionary = board.parts.get(rod, {})
		var c: Dictionary = board.parts.get(cam, {})
		if r.get("type") != &"rod" or r.rot % 2 != 0:
			continue
		if c.get("type") != &"cam" or not timeline.history[0].has(cam):
			continue
		var t := {"cam": cam, "offset": c.rot * 6, "lobes": 2, "want": targets[target]}
		list.append(t)
		hits[target] = Cam.strikes(timeline.history, cam, t.offset, 2)
	won = list.size() == targets.size() and Contract.check(timeline, list).win
	

func _turned(beat: int, cell: Vector2i) -> float:
	var a: Array = timeline.history[beat].get(cell, [0, 1])
	return float(a[0]) / a[1]

func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL

func _draw() -> void:
	var cycle := int(time / SECONDS_PER_CYCLE)
	var beat_f := fposmod(time, SECONDS_PER_CYCLE) / SECONDS_PER_CYCLE * 24
	var beat := int(beat_f)
	
	draw_rect(Rect2(Vector2.ZERO, Board.SIZE * CELL), Color("f3e9d2"))
	for x in Board.SIZE.x:
		for y in Board.SIZE.y:
			draw_rect(Rect2(Vector2(x, y) * CELL, Vector2(CELL, CELL)), INK, false, 1.0)
	for cell: Vector2i in board.blocked:
		var pos := Vector2(cell) * CELL
		if board.blocked[cell] == &"wall":
			draw_rect(Rect2(pos, Vector2(CELL, CELL)), Color("5b4a3a"))
			continue
		var struck: bool = beat in hits.get(cell, [])
		draw_circle(_center(cell), CELL * (0.45 if struck else 0.35), Color("ffd966") if struck else Color("a0703a"))
		draw_rect(Rect2(pos + Vector2(0, CELL * 0.25), Vector2(8, CELL * 0.5)), INK)
		_text(pos + Vector2(14, CELL - 6), board.blocked[cell])
	var speeds: Dictionary = Simulator.solve(SOURCE, board.links()).speeds
	for cell: Vector2i in board.parts:
		var part: Dictionary = board.parts[cell]
		var center := _center(cell)
		var color := Color("8a8a8a")
		if cell == SOURCE:
			color = Color("7a2e2e")
		elif speeds.has(cell):
			color = Color("c8a24a")
		var turned := cycle * _turned(24, cell) + lerpf(_turned(beat, cell), _turned(beat + 1, cell), beat_f - beat)
		var axis := Vector2.RIGHT if part.rot % 2 == 0 else Vector2.DOWN
		if part.type == &"clutch":
			if not beat in pins:
				color = Color("8a8a8a")
			draw_line(center - axis * CELL * 0.5, center + axis * CELL * 0.5, color, 14.0)
			draw_rect(Rect2(center - Vector2.ONE * CELL * 0.28, Vector2.ONE * CELL * 0.56), color)
		elif part.type == &"rod":
			draw_line(center - axis * CELL * 0.5, center + axis * CELL * 0.5, Color("7a4a1f"), 10.0)
		else:
			_draw_gear(center, (cell.x + cell.y) % 2 * PI / 8 + TAU * turned / 24, color)
			if part.type == &"cam":
				var lobe := Vector2.from_angle(TAU * (part.rot * 6 + turned) / 24) * CELL * 0.45
				draw_line(center - lobe, center + lobe, Color("7a4a1f"), 16.0)
			elif part.type == &"pulley":
				draw_arc(center, CELL * 0.25, 0, TAU, 32, INK, 6.0)
	_draw_timeline(beat_f)
	for b in 24:
		draw_rect(Rect2(b * 24, DRUM_Y, 22, 22), INK, b in pins)
	_text(Vector2(584, DRUM_Y + 16), "drum")
	for belt in board.belts:
		var a := _center(belt[0])
		var b := _center(belt[1])
		var side := (b - a).normalized().orthogonal() * CELL * 0.25
		for s in [side, -side]:
			draw_line(a + s, b + s, Color(0.3, 0.18, 0.1, 0.7), 5.0)
	if drag_from != NONE:
		draw_line(_center(drag_from), get_local_mouse_position(), INK, 2.0)

	_text(Vector2(0, Board.SIZE.y * CELL + 30),
		"1 gear  2 cam  3 pulley  4 clutch  5 rod  R rotate  S slow  Space pause  arrows step  |  %s  rot %d  |  beat %d" % [tool, rot, beat])
	if won:
		_text(Vector2(0, -12), "LEVEL COMPLETE!")
	for i in GUIDE[level].size():
		_text(Vector2(650, 20 + i * 26), GUIDE[level][i])

func _text(pos: Vector2, text: String) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)

func _draw_gear(center: Vector2, angle: float, color: Color) -> void:
	for i in 8:
		var a := angle + i * TAU / 8
		draw_colored_polygon(PackedVector2Array([
			center + Vector2.from_angle(a - 0.17) * CELL * 0.42,
			center + Vector2.from_angle(a - 0.09) * CELL * 0.57,
			center + Vector2.from_angle(a + 0.09) * CELL * 0.57,
			center + Vector2.from_angle(a + 0.17) * CELL * 0.42,
		]), color)
	draw_circle(center, CELL * 0.43, color)
	draw_line(center, center + Vector2.from_angle(angle) * CELL * 0.35, INK, 4.0)
	draw_circle(center, CELL * 0.08, INK)

func _draw_timeline(beat_f: float) -> void:
	var top := Board.SIZE.y * CELL + 45
	var y := top
	for target: Vector2i in targets:
		var got: Array = hits.get(target, [])
		for b in 24:
			var box := Rect2(b * 24, y, 22, 22)
			if b in got:
				draw_rect(box, Color("4f8a4f") if b in targets[target] else Color("b03a3a"))
			var wanted: bool = b in targets[target]
			draw_rect(box, INK, false, 4.0 if wanted else 1.0)
		_text(Vector2(584, y + 16), board.blocked[target])
		y += 30
	draw_line(Vector2(beat_f * 24, top - 4), Vector2(beat_f * 24, y), Color("b03a3a"), 2.0)

func _step(dir: int) -> void:
	playing = false
	var n := maxi(int(time / BEAT_SECONDS) + dir, 0)
	time = n * BEAT_SECONDS + 0.001  # กันทศนิยมตกไปจังหวะก่อน
