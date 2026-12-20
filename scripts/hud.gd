# หน้าจอทั้งหมด: แถบบน, การ์ดเป้าหมาย, การ์ด "ถืออยู่", ถาดชิ้นส่วน
class_name Hud
extends Control

signal reset_pressed
signal next_pressed
signal language_pressed
signal journal_pressed
signal menu_pressed
signal hint_pressed
signal sandbox_pressed
signal speed_pressed
signal direction_pressed

const INK := Color("1f3a5f")
const PAPER := Color("fbf5e6")
const BRASS := Color("c9a24b")
const RED := Color("a8322a")
const GREEN := Color("3f7a58")
const PANEL_X := 832.0
const PANEL_W := 424.0
const SEPIA := Color("7a5c3a")
const CARD := Color("fdf9ee")
const BLUE := Color("2f6fd0")

var board
var level_text := ""
var hint_text := "" # คำใบ้รายด่านในการ์ด TIP
var has_next := false
var tray_buttons : Dictionary = {}
var remove_button : Button
var rotate_button : Button
var next_button : Button
var serif : Font
var run_text := ""
var best_text := ""
var sandbox_buttons : Array[Button] = []
var hint_button : Button
var hint_tickets := 0
var hint_state := "ready" # ready = กดได้, shown = เปิดเงาแล้ว, empty = ตั๋วหมด, none = ด่านนี้ยังไม่มีเฉลย
var bonus_text := "" # ข้อความโบนัสตอนผ่านด่าน เช่น ได้ตั๋วเฉลย

func setup(p_board) -> void:
	board = p_board
	mouse_filter = Control.MOUSE_FILTER_IGNORE # ให้แตะทะลุไปถึงกระดานได้
	serif = preload("res://assets/fonts/Trirong-Bold.ttf")
	ThemeDB.fallback_font = preload("res://assets/fonts/Trirong-Regular.ttf")
	theme = _make_theme()
	var toggle := _button(self, Rect2(838, 14, 126, 52), "Sandbox")
	toggle.pressed.connect(func(): sandbox_pressed.emit())
	var speed := _button(self, Rect2(PANEL_X, 230, 200, 56), "Target RPM +")
	speed.pressed.connect(func(): speed_pressed.emit())
	var direction := _button(self, Rect2(PANEL_X + 224, 230, 200, 56), "Target direction")
	direction.pressed.connect(func(): direction_pressed.emit())
	sandbox_buttons = [speed, direction]
	
	var reset := _button(self, Rect2(976, 14, 130, 52), "Reset")
	reset.pressed.connect(func(): reset_pressed.emit())
	next_button = _button(self, Rect2(1118, 14, 138, 52), "Next >")
	next_button.pressed.connect(func(): next_pressed.emit())
	
	var tray := HBoxContainer.new()
	tray.position = Vector2(24, 616)
	tray.add_theme_constant_override("separation", 6) # 7 ปุ่ม (sandbox) ต้องจบก่อน x=720 ที่ปุ่มภาษา
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tray)
	for data in [board.small, board.medium, board.big, board.compound, board.compound15, board.compound3]:
		var button := _button(tray, Rect2(0, 0, 92, 92), "")
		button.pressed.connect(func():
			board.selected_data = data
			board.remove_mode = false
			board.inspected = null)
		button.draw.connect(_draw_tray_card.bind(button, data))
		tray_buttons[data] = button
	remove_button = _button(tray, Rect2(0, 0, 92, 92), "Remove")
	remove_button.pressed.connect(func(): board.remove_mode = not board.remove_mode)
	_set_icon(remove_button, "icon_remove")

	# ปุ่มเฉลย: การ์ดรูปตั๋ว (ซ่อนใน sandbox) ท้ายถาด จึงไม่ชนปุ่มข้างขวา
	hint_button = _button(tray, Rect2(0, 0, 92, 92), "")
	hint_button.pressed.connect(func(): hint_pressed.emit())
	hint_button.draw.connect(_draw_hint_card)

	rotate_button = _button(self, Rect2(PANEL_X + 308, 484, 100, 48), "Rotate (R)")
	rotate_button.add_theme_font_size_override("font_size", 15)
	rotate_button.pressed.connect(func(): board.selected_rot = (board.selected_rot + 1) % 4)
	_set_icon(rotate_button, "icon_rotate")
	
	# กลุ่มปุ่มมุมขวาล่าง: ภาษา / สมุด / เมนู (แถวละ 30px)
	var cluster := [["TH / EN", 616, language_pressed], ["Journal", 652, journal_pressed], ["Menu", 688, menu_pressed]]
	for entry in cluster:
		var b := _button(self, Rect2(720, entry[1], 96, 30), entry[0])
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func(): entry[2].emit())

# การ์ดปุ่มเฉลย: ตั๋วทองเหลืองมีรอยปรุ + ป้ายจำนวนตั๋ว
func _draw_hint_card() -> void:
	var b := hint_button
	var c := Vector2(b.size.x / 2.0, 34)
	var ticket := Rect2(c - Vector2(25, 15), Vector2(50, 30))
	b.draw_rect(ticket, BRASS)
	b.draw_rect(ticket, INK, false, 2.0)
	b.draw_circle(Vector2(ticket.position.x, c.y), 6, CARD) # รอยบากข้างตั๋ว
	b.draw_circle(Vector2(ticket.end.x, c.y), 6, CARD)
	b.draw_arc(Vector2(ticket.position.x, c.y), 6, -PI / 2, PI / 2, 12, INK, 2.0)
	b.draw_arc(Vector2(ticket.end.x, c.y), 6, PI / 2, PI * 1.5, 12, INK, 2.0)
	b.draw_dashed_line(Vector2(c.x - 12, ticket.position.y + 3), Vector2(c.x - 12, ticket.end.y - 3), INK, 1.5, 3.0)
	b.draw_string(serif, Vector2(c.x - 4, c.y + 8), "?", HORIZONTAL_ALIGNMENT_LEFT, 20, 22, INK)
	var label := tr("Hint")
	match hint_state:
		"shown": label = tr("Shown")
		"empty": label = tr("No ticket")
		"none": label = tr("No hint")
	b.draw_string(serif, Vector2(0, b.size.y - 10), label, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 16, INK)
	var badge := Vector2(b.size.x - 14, 14)
	b.draw_circle(badge, 12, INK if hint_tickets > 0 else SEPIA)
	b.draw_string(serif, badge + Vector2(-12, 5), str(hint_tickets), HORIZONTAL_ALIGNMENT_CENTER, 24, 15, PAPER)

func _draw_tray_card(button : Button, data : PartData) -> void:
	var footprint := data.get_footprint(0)
	var size_px := 46.0 / footprint.y if not data.is_compound else 36.0
	var origin := Vector2(button.size.x / 2.0, 36) - Vector2(footprint) * size_px / 2.0
	draw_piece(button, data, 0, origin, size_px, 1.0)
	var label : String = "%d : %d" % [data.teeth_a, data.teeth_b] if data.is_compound else tr(["Small", "Medium", "Large"][data.size - 1])
	button.draw_string(serif, Vector2(0, button.size.y - 10), label, HORIZONTAL_ALIGNMENT_CENTER, button.size.x, 16, INK)
	var badge := Vector2(button.size.x - 14, 14)
	button.draw_circle(badge, 12, INK)
	button.draw_string(serif, badge + Vector2(-12, 5), str(board.remaining_gear_counts.get(data, 0)), HORIZONTAL_ALIGNMENT_CENTER, 24, 15, PAPER)

func _button(parent : Node, rect : Rect2, label : String) -> Button:
	var button := Button.new()
	button.text = label
	button.position = rect.position
	button.custom_minimum_size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _set_icon(button : Button, file_name : String) -> void:
	var icon := Art.get_texture(file_name)
	if icon:
		button.icon = icon
		button.add_theme_constant_override("icon_max_width", 32)

func piece_name(data : PartData) -> String:
	if data.is_compound:
		return "%s %d:%d" % [tr("Double"), data.teeth_a, data.teeth_b]
	return "%s (%d)" % [tr(["Small", "Medium", "Large"][data.size - 1]), data.teeth]

func _process(_delta : float) -> void:
	for button in sandbox_buttons:
		button.visible = level_text == tr("SANDBOX")
	for data in tray_buttons:
		var button : Button = tray_buttons[data]
		var count : int = board.remaining_gear_counts.get(data, 0)
		button.visible = board.remaining_gear_counts.has(data)
		button.queue_redraw()
		_highlight(button, data == board.selected_data and not board.remove_mode)
		button.modulate.a = 1.0 if count > 0 else 0.45
	_highlight(remove_button, board.remove_mode)
	hint_button.visible = level_text != tr("SANDBOX")
	hint_button.disabled = hint_state != "ready"
	hint_button.modulate.a = 1.0 if hint_state == "ready" else 0.5
	hint_button.queue_redraw()
	rotate_button.visible = board.selected_data.is_compound and not board.remove_mode
	next_button.visible = board.is_level_completed and has_next
	queue_redraw()

func _highlight(button : Button, on : bool) -> void:
	if on:
		button.add_theme_stylebox_override("normal", _box(Color("ead59a"), 4))
		button.add_theme_stylebox_override("hover", _box(Color("ead59a"), 4))
	else:
		button.remove_theme_stylebox_override("normal")
		button.remove_theme_stylebox_override("hover")

# ---------- ส่วนที่วาดเอง ----------
func _draw() -> void:
	_draw_header()
	_draw_goals()
	_draw_tip()
	_draw_holding()
	_draw_why()

func _draw_header() -> void:
	_card(Rect2(24, 14, 200, 56), INK)
	_text_center(Rect2(24, 14, 200, 56), level_text, 24, INK)
	var message : String = tr("Drive every numbered target to its goal")
	var color := INK
	if board.has_gear_conflict:
		message = tr("JAMMED! Gears fight each other - remove one")
		color = RED
	elif board.is_level_completed:
		message = tr("LEVEL COMPLETE!")
		color = GREEN
	_text(Vector2(244, 49 if bonus_text.is_empty() or not board.is_level_completed else 38), message, 21, color, serif)
	if board.is_level_completed and not bonus_text.is_empty():
		_text(Vector2(244, 62), bonus_text, 15, SEPIA, serif)
	# คะแนนชิดขวาก่อนปุ่ม Sandbox (ซ่อนตอนติดขัด เพราะข้อความเตือนยาวกว่า)
	if not board.has_gear_conflict:
		draw_string(ThemeDB.fallback_font, Vector2(628, 36), run_text, HORIZONTAL_ALIGNMENT_RIGHT, 200, 13, INK)
		draw_string(ThemeDB.fallback_font, Vector2(628, 58), best_text, HORIZONTAL_ALIGNMENT_RIGHT, 200, 13, INK)

func _draw_goals() -> void:
	_text(Vector2(PANEL_X, 104), tr("GOALS"), 22, INK, serif)
	var source = board.check_source()
	if not source.is_empty():
		var s = source[0]
		var info := "%s  %s %s RPM" % [tr("Source:"), _dir_name(s.source_initial_is_cw), _num(s.source_initial_velocity)]
		draw_string(serif, Vector2(PANEL_X, 104), info, HORIZONTAL_ALIGNMENT_RIGHT, PANEL_W, 16, SEPIA)
	draw_line(Vector2(PANEL_X, 112), Vector2(PANEL_X + PANEL_W, 112), SEPIA, 1.0)

	var targets = board.get_objective_parts()
	if targets.is_empty():
		return
	# แบ่งความสูงให้พอดีทุกใบ ไม่ล้นไปทับการ์ดล่าง
	var gap := 8.0
	var h := minf(84.0, (344.0 - gap * (targets.size() - 1)) / targets.size())
	var y := 120.0
	var number := 1
	for target in targets:
		_draw_goal(Rect2(PANEL_X, y, PANEL_W, h), number, target)
		y += h + gap
		number += 1

# หนึ่งเป้าหมาย = หนึ่งแถว: เลข | ต้องการ | ตอนนี้ | ตราประทับ
func _draw_goal(rect : Rect2, number : int, target) -> void:
	var want = target.objective_data
	var connected : bool = target.is_source_connecting and not board.has_gear_conflict
	var dir_ok : bool = connected and target.is_cw == want.obj_req_is_cw
	var speed_ok : bool = connected and absf(target.rotating_velocity - want.obj_req_velocity) <= want.obj_tolerance
	var done := dir_ok and speed_ok
	_card(rect, GREEN if done else (RED if connected else INK))
	var mid := rect.position.y + rect.size.y / 2.0
	var x := rect.position.x
	draw_circle(Vector2(x + 34, mid), 18, BRASS)
	draw_circle(Vector2(x + 34, mid), 15, INK)
	_text_center(Rect2(x + 16, mid - 18, 36, 36), str(number), 19, PAPER)

	_text(Vector2(x + 66, mid - 12), tr("Need"), 13, SEPIA)
	_draw_reading(Vector2(x + 66, mid + 16), want.obj_req_is_cw, want.obj_req_velocity, INK, INK)

	draw_line(Vector2(x + 216, rect.position.y + 12), Vector2(x + 216, rect.end.y - 12), Color(SEPIA, 0.5), 1.0)
	_text(Vector2(x + 230, mid - 12), tr("Now"), 13, SEPIA)
	if connected:
		_draw_reading(Vector2(x + 230, mid + 16), target.is_cw, target.rotating_velocity,
			GREEN if dir_ok else RED, GREEN if speed_ok else RED)
	else:
		_text(Vector2(x + 230, mid + 15), tr("stopped"), 17, Color(INK, 0.55), serif)

	# ตราประทับ: ถูก = เครื่องหมายถูก, ผิด = กากบาท, ยังไม่มีแรง = ขีด
	var c := Vector2(x + rect.size.x - 30, mid)
	var color := GREEN if done else (RED if connected else Color(SEPIA, 0.6))
	draw_arc(c, 14, 0, TAU, 32, color, 2.0, true)
	if done:
		draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), color, 3.0, true)
	elif connected:
		draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), color, 3.0, true)
		draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), color, 3.0, true)
	else:
		draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), color, 3.0, true)

# ลูกศรทิศ + ความเร็ว + CW/CCW
func _draw_reading(pos : Vector2, cw : bool, speed : float, dir_color : Color, speed_color : Color) -> void:
	_draw_direction(pos + Vector2(11, -8), 10, cw, dir_color)
	var value := _num(speed)
	_text(pos + Vector2(32, 0), value, 24, speed_color, serif)
	var w := serif.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_text(pos + Vector2(38 + w, 0), _dir_name(cw), 14, dir_color)

# การ์ดวิธีเล่น: คำใบ้ของด่าน + ปุ่มควบคุม (แสดงเมื่อมีที่ว่าง คือด่านที่มีเป้าหมายไม่เกิน 2)
func _draw_tip() -> void:
	if board.get_objective_parts().size() > 2 or hint_text.is_empty():
		return
	var rect := Rect2(PANEL_X, 336, PANEL_W, 128)
	_card(rect, SEPIA)
	_text(rect.position + Vector2(16, 26), tr("TIP"), 16, SEPIA, serif)
	draw_line(rect.position + Vector2(16, 34), rect.position + Vector2(PANEL_W - 16, 34), Color(SEPIA, 0.4), 1.0)
	draw_line(rect.position + Vector2(16, 96), rect.position + Vector2(PANEL_W - 16, 96), Color(SEPIA, 0.25), 1.0)
	draw_multiline_string(ThemeDB.fallback_font, rect.position + Vector2(16, 58), tr(hint_text),
		HORIZONTAL_ALIGNMENT_LEFT, PANEL_W - 32, 15, 2, INK)
	draw_multiline_string(ThemeDB.fallback_font, rect.position + Vector2(16, 114), tr("Left-click: place   Right-click: remove   R: rotate   M: sound"),
		HORIZONTAL_ALIGNMENT_LEFT, PANEL_W - 32, 13, 1, SEPIA)

func _draw_holding() -> void:
	var rect := Rect2(PANEL_X, 472, PANEL_W, 124)
	var x := rect.position.x
	var y := rect.position.y
	if board.remove_mode:
		_card(rect, RED)
		_text_center(Rect2(x, y + 26, PANEL_W, 36), tr("REMOVE MODE"), 24, RED)
		_text_center(Rect2(x, y + 68, PANEL_W, 30), tr("Tap a gear to take it back"), 16, INK)
		return
	_card(rect, INK)
	var data : PartData = board.selected_data
	# ภาพตัวอย่าง: หันตามทิศที่จะวางจริง
	var rot : int = board.selected_rot
	var footprint := data.get_footprint(rot)
	var size_px := minf(48.0, 96.0 / maxi(footprint.x, footprint.y))
	var origin := Vector2(x + 64, y + 62) - Vector2(footprint) * size_px / 2.0
	draw_piece(self, data, rot, origin, size_px, 1.0)

	var tx := x + 132
	_text(Vector2(tx, y + 28), tr("HOLDING"), 12, SEPIA)
	_text(Vector2(tx, y + 54), piece_name(data), 20, INK, serif)
	if data.is_compound:
		var big := maxi(data.teeth_a, data.teeth_b)
		var small := mini(data.teeth_a, data.teeth_b)
		# บอกผลเป็นคำ "ช้าลง/เร็วขึ้น" ผู้เล่นไม่ต้องตีความ in/out เอง
		for line in [[big, float(small) / big], [small, float(big) / small]]:
			var key := "Feed the %d side: speed x%s (slower)" if line[1] < 1.0 else "Feed the %d side: speed x%s (faster)"
			_text(Vector2(tx, y + (84 if line == [big, float(small) / big] else 106)), tr(key) % [line[0], _num(line[1])], 15)
	else:
		_text(Vector2(tx, y + 84), "%d %s" % [data.teeth, tr("teeth")], 15)
		_text(Vector2(tx, y + 106), "%d x %d %s" % [data.size, data.size, tr("cells")], 15)

# การ์ด "ทำไม": อธิบายความเร็วและทิศของชิ้นที่แตะ
func _draw_why() -> void:
	var rect := Rect2(PANEL_X, 604, PANEL_W, 108)
	var accent := RED if board.has_gear_conflict else BLUE
	_card(rect, accent)
	var lines : Array = why_lines()
	draw_rect(Rect2(rect.position + Vector2(6, 6), Vector2(rect.size.x - 12, 24)), Color(accent, 0.14))
	_text(rect.position + Vector2(16, 24), lines[0], 16, accent, serif)
	for i in range(1, lines.size()):
		_text(rect.position + Vector2(16, 28 + i * 22), lines[i], 14)

func why_lines() -> Array:
	if board.has_gear_conflict and board.jam_pair.size() == 2:
		var a = board.jam_pair[0]
		var b = board.jam_pair[1]
		var reason : String = tr("both want to turn the same way") if a.is_cw == b.is_cw else tr("their speeds do not match")
		return [tr("WHY IT JAMS (red boxes)"), tr("These two gears touch, but"), reason + ".", tr("Break that loop to free the machine.")]
	var part = board.inspected
	if not is_instance_valid(part):
		return [tr("WHY?"), tr("Tap any gear to see how it gets"), tr("its speed and direction.")]
	if part.is_source:
		return [tr("SOURCE"), "%s %s RPM" % [_dir_name(part.is_cw), _num(part.rotating_velocity)], tr("The engine. Everything starts here.")]
	if not part.is_source_connecting or not is_instance_valid(part.driver):
		return [tr("STOPPED"), tr("It touches no powered gear."), tr("Gears connect side by side, not diagonally.")]
	var d = part.driver
	var lines : Array = [
		"%s %s RPM" % [_dir_name(part.is_cw), _num(part.rotating_velocity)],
		"%s: %s %s RPM" % [tr("Pushed by"), _dir_name(d.is_cw), _num(d.rotating_velocity)],
		"%s: %s x %d / %d = %s RPM" % [tr("Speed"), _num(d.rotating_velocity), part.driver_teeth, part.in_teeth, _num(part.rotating_velocity)],
	]
	if part.data.is_compound:
		lines.append(tr("Double: both ends spin together."))
	else:
		lines.append(tr("Touching gears turn opposite ways."))
	return lines

# ใช้ทั้งในการ์ด "ถืออยู่" และเงาบนกระดาน
static func draw_piece(canvas : CanvasItem, data : PartData, rot : int, origin : Vector2, size_px : float, alpha : float) -> void:
	var footprint := data.get_footprint(rot)
	var discs : Array = []
	if data.is_compound:
		var second := Vector2i(1, 0) if rot % 2 == 0 else Vector2i(0, 1)
		for offset in [Vector2i.ZERO, second]:
			discs.append([Vector2(offset) * size_px + Vector2.ONE * size_px / 2.0, size_px / 2.0, data.get_teeth_at(offset, rot)])
		canvas.draw_line(origin + discs[0][0], origin + discs[1][0], Color(INK, alpha), 8.0)
	else:
		var radius := footprint.x * size_px / 2.0
		discs.append([Vector2.ONE * radius, radius, data.teeth])
	for disc in discs:
		var center : Vector2 = origin + disc[0]
		var radius : float = disc[1]
		var names := {8: "gear_small", 16: "gear_medium", 24: "gear_large"}
		var texture := Art.get_texture(names.get(disc[2], "gear_small"))
		if texture:
			canvas.draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(1, 1, 1, alpha))
		else:
			canvas.draw_circle(center, radius * 0.85, Color(BRASS, alpha))
		if true: # ทุกชิ้นมีเลขฟันตรงกลาง
			canvas.draw_circle(center, 12.0, Color(PAPER, alpha))
			canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-12, 5), str(disc[2]),
				HORIZONTAL_ALIGNMENT_CENTER, 24, 14, Color(INK, alpha))

# ลูกศรวงกลมบอกทิศ (วาดเอง ไม่ต้องพึ่งฟอนต์)
func _draw_direction(center : Vector2, radius : float, cw : bool, color : Color) -> void:
	var sweep := TAU * 0.72 * (1.0 if cw else -1.0)
	var start := -PI / 2.0
	draw_arc(center, radius, start, start + sweep, 24, color, 3.0, true)
	var end_angle := start + sweep
	var tip := center + Vector2.from_angle(end_angle) * radius
	var forward := Vector2.from_angle(end_angle + PI / 2.0 * signf(sweep))
	var side := forward.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + forward * 8, tip + side * 6, tip - side * 6]), color)

func _dir_name(cw : bool) -> String:
	return tr("CW") if cw else tr("CCW")

func _num(value : float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")

func _text(pos : Vector2, value : String, size_px : int, color : Color = INK, font : Font = null) -> void:
	draw_string(font if font else ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _text_center(rect : Rect2, value : String, size_px : int, color : Color) -> void:
	var baseline := rect.position.y + (rect.size.y + serif.get_ascent(size_px) - serif.get_descent(size_px)) / 2.0
	draw_string(serif, Vector2(rect.position.x, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size_px, color)

# กรอบแบบแบบแปลน: เงา, เส้นคู่, หมุดทองเหลืองสี่มุม
func _card(rect : Rect2, border : Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size), Color(SEPIA, 0.18))
	draw_rect(rect, CARD)
	draw_rect(rect, border, false, 2.0)
	draw_rect(rect.grow(-5), Color(border, 0.35), false, 1.0)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var inward : Vector2 = (rect.get_center() - corner).sign() * 5.0
		draw_circle(corner + inward, 3.0, BRASS)

func _box(fill : Color, border : int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = INK
	box.set_border_width_all(border)
	box.set_corner_radius_all(3)
	box.shadow_color = Color(SEPIA, 0.18)
	box.shadow_size = 1
	box.shadow_offset = Vector2(3, 3)
	return box

func _make_theme() -> Theme:
	var t := Theme.new()
	for state in ["normal", "hover", "disabled"]:
		t.set_stylebox(state, "Button", _box(CARD, 2))
	t.set_stylebox("pressed", "Button", _box(BRASS, 3))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(key, "Button", INK)
	t.set_font_size("font_size", "Button", 18)
	t.set_font("font", "Button", serif)
	return t
