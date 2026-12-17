# หน้าจอทั้งหมด: แถบบน, การ์ดเป้าหมาย, การ์ด "ถืออยู่", ถาดชิ้นส่วน
class_name Hud
extends Control

signal reset_pressed
signal next_pressed

const INK := Color("1f3a5f")
const PAPER := Color("fbf5e6")
const BRASS := Color("c9a24b")
const RED := Color("a8322a")
const GREEN := Color("3f7a58")
const PANEL_X := 832.0
const PANEL_W := 424.0

var board
var level_text := ""
var has_next := false
var tray_buttons : Dictionary = {}
var remove_button : Button
var rotate_button : Button
var next_button : Button

func setup(p_board) -> void:
	board = p_board
	mouse_filter = Control.MOUSE_FILTER_IGNORE # ให้แตะทะลุไปถึงกระดานได้
	theme = _make_theme()

	var reset := _button(self, Rect2(976, 14, 130, 52), tr("Reset"))
	reset.pressed.connect(func(): reset_pressed.emit())
	next_button = _button(self, Rect2(1118, 14, 138, 52), tr("Next >"))
	next_button.pressed.connect(func(): next_pressed.emit())

	var tray := HBoxContainer.new()
	tray.position = Vector2(24, 620)
	tray.add_theme_constant_override("separation", 10)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tray)
	for data in [board.small, board.medium, board.big, board.compound, board.compound15, board.compound3]:
		var button := _button(tray, Rect2(0, 0, 128, 80), "")
		button.pressed.connect(func():
			board.selected_data = data
			board.remove_mode = false
			board.inspected = null)
		tray_buttons[data] = button
	remove_button = _button(tray, Rect2(0, 0, 128, 80), tr("Remove"))
	remove_button.pressed.connect(func(): board.remove_mode = not board.remove_mode)
	_set_icon(remove_button, "icon_remove")

	rotate_button = _button(self, Rect2(PANEL_X + 268, 524, 140, 60), tr("Rotate"))
	rotate_button.pressed.connect(func(): board.selected_rot = (board.selected_rot + 1) % 4)
	_set_icon(rotate_button, "icon_rotate")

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
	for data in tray_buttons:
		var button : Button = tray_buttons[data]
		var count : int = board.remaining_gear_counts.get(data, 0)
		button.visible = board.remaining_gear_counts.has(data)
		button.text = "%s\nx %d" % [piece_name(data), count]
		_highlight(button, data == board.selected_data and not board.remove_mode)
		button.modulate.a = 1.0 if count > 0 else 0.45
	_highlight(remove_button, board.remove_mode)
	rotate_button.visible = board.selected_data.is_compound and not board.remove_mode
	next_button.visible = board.is_level_completed and has_next
	queue_redraw()

func _highlight(button : Button, on : bool) -> void:
	if on:
		button.add_theme_stylebox_override("normal", _box(BRASS, 4))
		button.add_theme_stylebox_override("hover", _box(BRASS, 4))
	else:
		button.remove_theme_stylebox_override("normal")
		button.remove_theme_stylebox_override("hover")

# ---------- ส่วนที่วาดเอง ----------
func _draw() -> void:
	_text(Vector2(24, 50), level_text, 30)
	_draw_status()
	_draw_goals()
	_draw_holding()
	_draw_why()

func _draw_status() -> void:
	var message : String = tr("Drive every numbered target to its goal")
	var color := INK
	if board.has_gear_conflict:
		message = tr("JAMMED! Gears fight each other - remove one")
		color = RED
	elif board.is_level_completed:
		message = tr("LEVEL COMPLETE!")
		color = GREEN
	_text(Vector2(230, 48), message, 24, color)

func _draw_goals() -> void:
	_text(Vector2(PANEL_X, 104), tr("GOALS"), 22)
	var source = board.check_source()
	if not source.is_empty():
		var s = source[0]
		_text(Vector2(PANEL_X + 110, 104), "%s %s %s RPM" % [tr("Source:"), _dir_name(s.source_initial_is_cw), _num(s.source_initial_velocity)], 18)

	var y := 118.0
	var number := 1
	var targets = board.get_objective_parts()
	var h := 66.0 if targets.size() > 3 else 86.0 # เป้าหมายเยอะ ใช้การ์ดเตี้ยลง
	var top := h * 0.39
	var bottom := h * 0.82
	for target in targets:
		var want = target.objective_data
		var connected : bool = target.is_source_connecting and not board.has_gear_conflict
		var dir_ok : bool = connected and target.is_cw == want.obj_req_is_cw
		var speed_ok : bool = connected and absf(target.rotating_velocity - want.obj_req_velocity) <= want.obj_tolerance
		var done := dir_ok and speed_ok
		_card(Rect2(PANEL_X, y, PANEL_W, h), GREEN if done else INK, 4 if done else 2)
		draw_circle(Vector2(PANEL_X + 30, y + h / 2.0), 18, INK)
		_text(Vector2(PANEL_X + 24, y + h / 2.0 + 8), str(number), 22, PAPER)
		_text(Vector2(PANEL_X + 62, y + top), tr("Need"), 18)
		_draw_direction(Vector2(PANEL_X + 138, y + top - 7), 12, want.obj_req_is_cw, INK)
		_text(Vector2(PANEL_X + 162, y + top), "%s  %s RPM" % [_dir_name(want.obj_req_is_cw), _num(want.obj_req_velocity)], 20)
		_text(Vector2(PANEL_X + 62, y + bottom), tr("Now"), 18)
		if connected:
			_draw_direction(Vector2(PANEL_X + 138, y + bottom - 7), 12, target.is_cw, GREEN if dir_ok else RED)
			_text(Vector2(PANEL_X + 162, y + bottom), _dir_name(target.is_cw), 20, GREEN if dir_ok else RED)
			_text(Vector2(PANEL_X + 268, y + bottom), "%s RPM" % _num(target.rotating_velocity), 20, GREEN if speed_ok else RED)
		else:
			_text(Vector2(PANEL_X + 162, y + bottom), tr("stopped"), 20, Color(INK, 0.6))
		if done:
			_text(Vector2(PANEL_X + 368, y + top), tr("OK"), 22, GREEN)
		y += h + 5.0 if h < 86.0 else 94.0
		number += 1

func _draw_holding() -> void:
	var rect := Rect2(PANEL_X, 408, PANEL_W, 192)
	_card(rect, INK, 2)
	if board.remove_mode:
		_text(rect.position + Vector2(16, 32), tr("REMOVE MODE"), 22, RED)
		_text(rect.position + Vector2(16, 68), tr("Tap a gear to take it back"), 18)
		return
	var data : PartData = board.selected_data
	_text(rect.position + Vector2(16, 32), tr("HOLDING"), 18)
	_text(rect.position + Vector2(120, 32), piece_name(data), 22)

	# ภาพตัวอย่าง: หันตามทิศที่จะวางจริง
	var rot : int = board.selected_rot
	var footprint := data.get_footprint(rot)
	var size_px := minf(56.0, 128.0 / maxi(footprint.x, footprint.y))
	var origin := rect.position + Vector2(84, 116) - Vector2(footprint) * size_px / 2.0
	draw_piece(self, data, rot, origin, size_px, 1.0)

	var x := rect.position.x + 172
	if data.is_compound:
		var big := maxi(data.teeth_a, data.teeth_b)
		var small := mini(data.teeth_a, data.teeth_b)
		_text(Vector2(x, 468), "%s %d, %s %d:  x%s" % [tr("in"), big, tr("out"), small, _num(float(small) / big)], 18)
		_text(Vector2(x, 496), "%s %d, %s %d:  x%s" % [tr("in"), small, tr("out"), big, _num(float(big) / small)], 18)
	else:
		_text(Vector2(x, 468), "%d %s" % [data.teeth, tr("teeth")], 18)
		_text(Vector2(x, 496), "%d x %d %s" % [data.size, data.size, tr("cells")], 18)

# การ์ด "ทำไม": อธิบายความเร็วและทิศของชิ้นที่แตะ
func _draw_why() -> void:
	var rect := Rect2(856, 608, 400, 106)
	_card(rect, Color("2f6fd0"), 2)
	var lines : Array = why_lines()
	var y := rect.position.y + 22
	for i in lines.size():
		_text(Vector2(rect.position.x + 12, y), lines[i], 17 if i == 0 else 15, RED if board.has_gear_conflict else INK)
		y += 24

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

func _text(pos : Vector2, value : String, size_px : int, color : Color = INK) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _card(rect : Rect2, border : Color, width : int) -> void:
	draw_rect(rect, PAPER)
	draw_rect(rect, border, false, width)

func _box(fill : Color, border : int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = INK
	box.set_border_width_all(border)
	box.set_corner_radius_all(6)
	return box

func _make_theme() -> Theme:
	var t := Theme.new()
	for state in ["normal", "hover", "disabled"]:
		t.set_stylebox(state, "Button", _box(PAPER, 2))
	t.set_stylebox("pressed", "Button", _box(BRASS, 3))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(key, "Button", INK)
	t.set_font_size("font_size", "Button", 18)
	return t
