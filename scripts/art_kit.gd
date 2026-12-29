class_name ArtKit
extends RefCounted
# วาดชิ้นส่วนทั้งหมด ใช้ร่วมกันระหว่างกระดานจริง การ์ดสาธิต และถาดชิ้นส่วน

const INK := Color("1f3a5f")
const PAPER := Color("f3e9d2")
const BRASS := Color("c8a24a")
const GOLD := Color("d99a00")
const GREY := Color("b5ad9c")
const WOOD := Color("7a4a1f")
const RED := Color("a83232")
const GREEN := Color("2f8f46")

static var font: Font = preload("res://assets/fonts/Trirong-SemiBold.ttf")

static func text(ci: CanvasItem, pos: Vector2, s: String, size := 16, color := INK, center := false) -> void:
	if center:
		var w := 0.0
		for line in s.split("\n"):
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		ci.draw_multiline_string(font, pos - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w + 1, size, -1, color)
	else:
		ci.draw_multiline_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, -1, color)

static func gear(ci: CanvasItem, c: Vector2, r: float, teeth: int, angle: float, fill: Color, a := 1.0) -> void:
	var pts := PackedVector2Array()
	var step := TAU / teeth
	for i in teeth:
		for k: Array in [[-0.3, 0.86], [-0.17, 1.09], [0.17, 1.09], [0.3, 0.86]]:
			pts.append(c + Vector2.from_angle(angle + (i + k[0]) * step) * r * k[1])
	ci.draw_colored_polygon(pts, Color(fill, a))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(INK, a), 1.5, true)
	ci.draw_arc(c, r * 0.62, 0, TAU, 40, Color(INK, 0.45 * a), 1.5, true)

# c = กลางชิ้น, s = ขนาดช่อง, turned = มุมสะสม (24 = 1 รอบ)
static func part(ci: CanvasItem, c: Vector2, s: float, type: StringName, rot: int, turned := 0.0,
		powered := true, engaged := true, phase := 0.0, a := 1.0) -> void:
	var color := RED if type == &"source" else (BRASS if powered else GREY)
	var axis := Vector2.RIGHT if rot % 2 == 0 else Vector2.DOWN
	var size: int = {&"gear2": 2, &"gear3": 3}.get(type, 1)
	var spin := TAU * turned / 24
	match type:
		&"rod":
			var p := axis * s * 0.5
			var tail := c - p * 1.16  # ยื่นไปแตะลูกเบี้ยว
			ci.draw_line(tail, c + p, Color(INK, a), s * 0.2)
			ci.draw_line(tail, c + p, Color(BRASS, a), s * 0.12)
			ci.draw_circle(c + p * 0.8, s * 0.12, Color(WOOD, a))
		&"clutch", &"rev", &"two":
			var gap := 0.0 if engaged or type != &"clutch" else s * 0.14
			var side := axis.orthogonal() * s * 0.3
			for d: float in [-1.0, 1.0]:
				var mid := c + axis * d * (s * 0.09 + gap)
				ci.draw_line(c + axis * d * s * 0.5, mid, Color(color, a), s * 0.16)
				ci.draw_line(mid - side, mid + side, Color(color, a), s * 0.13)
				ci.draw_line(mid - side, mid + side, Color(INK, a), 1.5)
			if type != &"clutch":
				ci.draw_circle(c, s * 0.24, Color(PAPER, a))
				text(ci, c + Vector2(0, s * 0.09), "⇄" if type == &"rev" else "x2", int(s * 0.26), Color(INK, a), true)
		&"drum":
			ci.draw_circle(c, s * 0.42, Color(WOOD, a))
			ci.draw_arc(c, s * 0.42, 0, TAU, 40, Color(INK, a), 2.0, true)
			for i in 8:
				ci.draw_circle(c + Vector2.from_angle(i * TAU / 8 + TAU * phase / 24) * s * 0.27, s * 0.055, Color(PAPER, a))
			ci.draw_circle(c, s * 0.09, Color(BRASS, a))
		_:
			var r := s * size * 0.48
			gear(ci, c, r, 8 * size, spin, color, a)
			var tip := Vector2.from_angle(TAU * (rot * 6 + turned) / 24)
			if type == &"cam" or type == &"cam1":
				for d: float in ([1.0, -1.0] if type == &"cam" else [1.0]):
					var t: Vector2 = tip * d
					var n := t.orthogonal() * s * 0.2
					ci.draw_colored_polygon(PackedVector2Array([c + n, c + t * s * 0.5 + n * 0.45,
							c + t * s * 0.56, c + t * s * 0.5 - n * 0.45, c - n]), Color(RED, a))
				ci.draw_circle(c, s * 0.2, Color(RED, a))
			elif type == &"geneva":
				ci.draw_arc(c, s * 0.3, 0, TAU, 32, Color(WOOD, a), s * 0.06)
				ci.draw_circle(c + tip * s * 0.3, s * 0.12, Color(RED, a))
			elif type == &"pulley":
				ci.draw_circle(c, s * 0.3, Color(WOOD, a))
				ci.draw_circle(c, s * 0.18, Color(color, a))
			elif type == &"comp" or type == &"worm":
				var out := Vector2.from_angle(rot * PI / 2) * s * 0.4
				ci.draw_line(c, c + out, Color(RED, a), s * 0.12)
				ci.draw_circle(c + out, s * 0.1, Color(RED, a))
				text(ci, c + Vector2(0, -s * 0.1), "x2" if type == &"comp" else "1:8", int(s * 0.22), Color(INK, a), true)
			elif type == &"bevel":
				ci.draw_rect(Rect2(c - Vector2.ONE * s * 0.2, Vector2.ONE * s * 0.4), Color(WOOD, a))
			elif type == &"sprocket":
				gear(ci, c, s * 0.24, 6, spin, WOOD, a)
			elif type in [&"dynamo", &"motor", &"diff"]:
				ci.draw_circle(c, s * 0.29, Color(PAPER, a))
				text(ci, c + Vector2(0, s * 0.08), {&"dynamo": "GEN", &"motor": "MOT", &"diff": "AVG"}[type], int(s * 0.2), Color(INK, a), true)
			if type in [&"dynamo", &"motor", &"diff"]:
				return  # ไม่ให้เข็มทับตัวอักษร
			if type != &"cam" and type != &"cam1":
				ci.draw_line(c, c + Vector2.from_angle(spin) * s * size * 0.27, Color(INK, a), 3.0)
			ci.draw_circle(c, s * 0.07, Color(INK, a))

static func target(ci: CanvasItem, kind: StringName, c: Vector2, s: float, struck: bool, angle := 0.0) -> void:
	var k := s / 72.0
	var tone := GOLD if struck else WOOD
	match kind:
		&"bell":
			ci.draw_set_transform(c, sin(Time.get_ticks_msec() / 18.0) * 0.3 if struck else 0.0, Vector2.ONE * k)
			var pts := PackedVector2Array([Vector2(-28, 20), Vector2(-20, 10), Vector2(-17, -14), Vector2(-8, -24),
					Vector2(8, -24), Vector2(17, -14), Vector2(20, 10), Vector2(28, 20)])
			ci.draw_colored_polygon(pts, tone)
			ci.draw_circle(Vector2(0, 24), 6, tone)
			ci.draw_circle(Vector2(0, -26), 5, tone)
		&"hammer":
			ci.draw_set_transform(c, -0.8 if struck else 0.0, Vector2.ONE * k)
			ci.draw_rect(Rect2(-4, -10, 8, 36), tone)
			ci.draw_rect(Rect2(-22, -24, 44, 18), tone)
		&"fan":
			ci.draw_set_transform(c, angle, Vector2.ONE * k)
			for i in 3:
				var d := Vector2.from_angle(i * TAU / 3)
				ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, d * 30 + d.orthogonal() * 12, d * 32 - d.orthogonal() * 4]), WOOD)
			ci.draw_circle(Vector2.ZERO, 7, BRASS)
		&"dial":
			ci.draw_set_transform(c, angle, Vector2.ONE * k)
			ci.draw_arc(Vector2.ZERO, 30, 0, TAU, 32, INK, 3.0, true)
			ci.draw_line(Vector2.ZERO, Vector2(0, -26), RED, 6.0)
			ci.draw_circle(Vector2.ZERO, 6, INK)
	ci.draw_set_transform(Vector2.ZERO)

# มุมสะสมของช่อง ณ เวลา time (cycle = วินาทีต่อรอบ)
static func turned(run: Dictionary, cell: Vector2i, time: float, cycle: float) -> float:
	var beat_f := fposmod(time, cycle) / (cycle / 24)
	var beat := mini(int(beat_f), 23)
	return int(time / cycle) * _angle(run, 24, cell) + lerpf(_angle(run, beat, cell), _angle(run, beat + 1, cell), beat_f - beat)

static func _angle(run: Dictionary, beat: int, cell: Vector2i) -> float:
	var a: Array = run.history[beat].get(cell, [0, 1])
	return float(a[0]) / a[1]

# ชิ้นส่วน + สายพาน + ก้านสั่ง ของกระดานหนึ่ง (พิกัด 0,0 = มุมกระดาน)
static func machine(ci: CanvasItem, board: Board, run: Dictionary, speeds: Dictionary, pins: Array,
		time: float, cycle: float, s: float) -> void:
	var phase := fposmod(time, cycle) / (cycle / 24)
	var beat := int(phase)
	for cell: Vector2i in board.parts:
		var p: Dictionary = board.parts[cell]
		var c: Vector2 = (Vector2(cell) + Vector2.ONE * float(p.size) / 2.0) * s
		var type: StringName = p.type
		var engaged: bool = type != &"clutch" or (p.row < pins.size() and beat in pins[p.row])
		var powered := speeds.has(cell)
		if type == &"rod" and p.rot % 2 == 0:  # ลูกเบี้ยวดันก้านให้เห็น
			var cam := cell + Vector2i.LEFT
			var q: Dictionary = board.parts.get(cam, {})
			if q.get("type") in [&"cam", &"cam1"]:
				var v := cos(TAU * (q.rot * 6 + turned(run, cam, time, cycle)) / 24)
				c.x += pow(maxf(0.0, absf(v) if q.type == &"cam" else v), 12) * s * 0.16
				powered = speeds.has(cam)
		part(ci, c, s, type, p.rot, turned(run, cell, time, cycle), powered, engaged, phase)
	for belt: Array in board.belts:
		var a := (Vector2(belt[0]) + Vector2(0.5, 0.5)) * s
		var b := (Vector2(belt[1]) + Vector2(0.5, 0.5)) * s
		var kind: StringName = board.parts[belt[0]].type
		if kind == &"pulley":
			var side := (b - a).normalized().orthogonal() * s * 0.25
			var flow := 1.0 if speeds.get(belt[0], [1])[0] >= 0 else -1.0
			for d: float in [1.0, -1.0]:
				ci.draw_line(a + side * d, b + side * d, Color("4a2f18"), s * 0.08)
				if speeds.has(belt[0]):  # ขีดวิ่ง = สายพานกำลังเดิน
					var length := a.distance_to(b)
					var dir := (b - a) / length
					var at := fposmod(time * s * d * flow, s * 0.4)
					while at < length:
						ci.draw_line(a + side * d + dir * at, a + side * d + dir * minf(at + s * 0.12, length), BRASS, s * 0.035)
						at += s * 0.4
		elif kind == &"dynamo":
			ci.draw_dashed_line(a, b, GOLD, 4.0, 10.0)
		else:
			ci.draw_line(a, b, Color(INK, 0.75), s * (0.1 if kind == &"bevel" else 0.05))
	for l: Dictionary in board.levers:
		var at := (Vector2(board.drum_cell()) + Vector2(0.5, 0.5)) * s
		for cell: Vector2i in l.cells:
			var next := (Vector2(cell) + Vector2(0.5, 0.5)) * s
			ci.draw_line(at, next, Color(0.1, 0.45, 0.45, 0.85), s * 0.06)
			at = next
		ci.draw_circle(at + Vector2(s * 0.28, -s * 0.28), s * 0.15, Color(0.1, 0.45, 0.45))
		text(ci, at + Vector2(s * 0.28, -s * 0.22), str(board.parts[l.clutch].row + 1), int(s * 0.2), PAPER, true)
