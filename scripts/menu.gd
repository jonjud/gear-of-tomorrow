class_name MainMenu
extends Control
# เมนูหลักสไตล์แบบแปลนวิศวกรรมยุควิกตอเรีย: กริดกระดาษ เฟืองทองเหลืองที่ขบกันหมุนช้า ๆ ป้ายชื่อเกมมีกรอบหมุด
# โหมด "main" = ปุ่มเมนู, โหมด "levels" = เลือกด่าน (ล็อกด่านจนกว่าจะผ่านด่านก่อนหน้า)

signal play_pressed
signal level_chosen(index : int)
signal sandbox_pressed
signal journal_pressed
signal language_pressed
signal quit_pressed
signal reset_progress_pressed

const INK := Color("1f3a5f")
const PAPER := Color("f3ead3")
const CARD := Color("fdf9ee")
const BRASS := Color("c9a24b")
const BRASS_LIGHT := Color("e0b84f")
const SEPIA := Color("7a5c3a")
const GREEN := Color("3f7a58")

var hud : Hud
var audio : Audio
var serif : Font
var level_keys : Array = []
var in_game := false # true = เปิดจากระหว่างเล่น (ปุ่มแรกเป็น Resume)
var mode := "main"

var _time := 0.0
var _play_button : Button
var _main_buttons : Array[Button] = []
var _level_buttons : Array[Button] = []
var _back_button : Button
var _best : Array = []     # คะแนนดีสุดต่อด่าน (Vector2i)
var _unlocked : Array = [] # ด่านนี้เล่นได้หรือยัง
var _tickets := 0
var _settings_nodes : Array[Control] = []
var _reset_button : Button
var _reset_armed := false

# เฟืองพื้นหลัง: gear[0] เป็นตัวขับ ตัวอื่นขบกับ parent ตามองศา phi (เรเดียน)
# ซ้ายล่าง และขวาบน รัศมีพิตช์ = ฟัน x 7.5
var _gears : Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP # กันแตะทะลุไปวางเฟืองบนกระดาน
	_build_gears()
	var entries := [["Play", Callable(self, "_emit_play")], ["Select Level", Callable(self, "set_mode").bind("levels")],
		["Sandbox", Callable(self, "_emit_sandbox")], ["Journal", Callable(self, "_emit_journal")],
		["Settings", Callable(self, "set_mode").bind("settings")], ["Quit", Callable(self, "_emit_quit")]]
	for i in entries.size():
		var b := _make_button(entries[i][0], Rect2(510, 296 + i * 56, 260, 46), entries[i][1])
		_main_buttons.append(b)
	_play_button = _main_buttons[0]
	_play_button.add_theme_stylebox_override("normal", hud._box(Color("ead59a"), 3))
	_play_button.add_theme_stylebox_override("hover", hud._box(Color("f2dfa8"), 3))
	for i in level_keys.size():
		var col := i % 5
		var row := i / 5
		var in_row := mini(5, level_keys.size() - row * 5)
		var x := 233 + (5 - in_row) * 83 + col * 166
		var b := _make_button("", Rect2(x, 232 + row * 112, 150, 96), func(): level_chosen.emit(i))
		b.draw.connect(_draw_level_card.bind(b, i))
		_level_buttons.append(b)
	_back_button = _make_button("Back", Rect2(540, 596, 200, 46), Callable(self, "set_mode").bind("main"))
	_build_settings()
	set_mode("main")
	set_process(true)

func _make_button(label : String, rect : Rect2, action : Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.position = rect.position
	b.custom_minimum_size = rect.size
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(action)
	add_child(b)
	return b

func _emit_play() -> void: play_pressed.emit()
func _emit_sandbox() -> void: sandbox_pressed.emit()
func _emit_journal() -> void: journal_pressed.emit()
func _emit_language() -> void:
	language_pressed.emit()
func _emit_quit() -> void: quit_pressed.emit()

func set_mode(new_mode : String) -> void:
	mode = new_mode
	for b in _main_buttons:
		b.visible = mode == "main"
	for b in _level_buttons:
		b.visible = mode == "levels"
	_back_button.visible = mode == "levels" or mode == "settings"
	for node in _settings_nodes:
		node.visible = mode == "settings"
	_reset_armed = false
	_reset_button.text = "Reset progress"
	refresh()

# อ่านความคืบหน้าล่าสุด (เรียกทุกครั้งที่เปิดเมนู)
func refresh() -> void:
	_best.clear()
	_unlocked.clear()
	var any_progress := false
	for i in level_keys.size():
		var best := Score.load_best(String(level_keys[i]))
		_best.append(best)
		_unlocked.append(i == 0 or best != Vector2i.ZERO or Score.load_best(String(level_keys[i - 1])) != Vector2i.ZERO)
		any_progress = any_progress or best != Vector2i.ZERO
	_tickets = HintBook.tickets()
	if _play_button:
		_play_button.text = "Resume" if in_game else ("Continue" if any_progress else "Play")
	for i in _level_buttons.size():
		_level_buttons[i].disabled = not _unlocked[i]
	queue_redraw()

func _process(delta : float) -> void:
	if visible:
		_time += delta
		queue_redraw()

# ---------- เฟืองพื้นหลัง ----------
func _build_gears() -> void:
	var specs := [
		# [parent, teeth, phi(องศา), ศูนย์กลาง (เฉพาะตัวขับ), ความเร็วเชิงมุม (เฉพาะตัวขับ)]
		[-1, 24, 0.0, Vector2(60, 690), 0.12], [0, 16, -40.0], [1, 8, -75.0], [2, 16, -110.0],
		[-1, 24, 0.0, Vector2(1230, 30), -0.12], [4, 16, 140.0], [5, 8, 100.0], [6, 16, 60.0],
	]
	for spec in specs:
		var g := {"parent": spec[0], "teeth": spec[1], "r": spec[1] * 7.5}
		if spec[0] == -1:
			g["c"] = spec[3]
			g["w"] = spec[4]
		else:
			var parent : Dictionary = _gears[spec[0]]
			g["phi"] = deg_to_rad(spec[2])
			g["c"] = parent["c"] + Vector2.from_angle(g["phi"]) * (parent["r"] + g["r"])
		_gears.append(g)

# มุมของเฟืองแต่ละตัวที่เวลา t: ตัวลูกคำนวณจากมุมตัวพ่อให้ฟันสอดกันพอดี
func _gear_angles() -> Array:
	var angles := []
	for g in _gears:
		if g["parent"] == -1:
			angles.append(g["w"] * _time)
		else:
			var p : Dictionary = _gears[g["parent"]]
			var phi : float = g["phi"]
			angles.append(phi + PI - PI / g["teeth"] + (phi - angles[g["parent"]]) * p["teeth"] / float(g["teeth"]))
	return angles

func _draw_gear(c : Vector2, teeth : int, pitch_r : float, angle : float) -> void:
	var depth := pitch_r * 0.11
	var root := pitch_r - depth
	var tip := pitch_r + depth * 0.7
	var pitch := TAU / teeth
	var pts := PackedVector2Array()
	for i in teeth:
		var a := angle + i * pitch
		for f in [[-0.30, root], [-0.15, tip], [0.15, tip], [0.30, root]]:
			pts.append(c + Vector2.from_angle(a + f[0] * pitch) * f[1])
	draw_colored_polygon(pts, Color(BRASS, 0.30))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color(INK, 0.45), 2.0, true)
	draw_arc(c, root * 0.74, 0, TAU, 72, Color(INK, 0.40), 2.0, true)
	draw_arc(c, root * 0.20, 0, TAU, 32, Color(INK, 0.45), 2.0, true)
	for k in 6:
		var dir := Vector2.from_angle(angle + k * TAU / 6.0)
		draw_line(c + dir * root * 0.20, c + dir * root * 0.74, Color(INK, 0.35), maxf(2.0, pitch_r * 0.05), true)

# ---------- ตกแต่ง ----------
func _card(rect : Rect2, border : Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(4, 4), rect.size), Color(SEPIA, 0.18))
	draw_rect(rect, CARD)
	draw_rect(rect, border, false, 2.5)
	draw_rect(rect.grow(-6), Color(border, 0.4), false, 1.0)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var inward : Vector2 = (rect.get_center() - corner).sign() * 6.0
		draw_circle(corner + inward, 3.5, BRASS)

func _centered(rect : Rect2, text : String, size_px : int, color : Color, baseline : float) -> void:
	draw_string(serif, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size_px, color)

func _draw() -> void:
	var screen := Rect2(Vector2.ZERO, size)
	draw_rect(screen, PAPER)
	for x in range(0, int(size.x), 32):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(INK, 0.06 if x % 128 else 0.12), 1.0)
	for y in range(0, int(size.y), 32):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(INK, 0.06 if y % 128 else 0.12), 1.0)
	var angles := _gear_angles()
	for i in _gears.size():
		var g : Dictionary = _gears[i]
		_draw_gear(g["c"], g["teeth"], g["r"], angles[i])
	# กรอบเส้นคู่ + หมุดทองเหลืองรอบจอ
	draw_rect(Rect2(12, 12, size.x - 24, size.y - 24), Color(INK, 0.85), false, 3.0)
	draw_rect(Rect2(20, 20, size.x - 40, size.y - 40), Color(INK, 0.55), false, 1.5)
	for corner in [Vector2(12, 12), Vector2(size.x - 12, 12), Vector2(12, size.y - 12), Vector2(size.x - 12, size.y - 12)]:
		draw_rect(Rect2(corner - Vector2(11, 11), Vector2(22, 22)), BRASS)
		draw_rect(Rect2(corner - Vector2(11, 11), Vector2(22, 22)), INK, false, 2.5)
	if mode == "main":
		_draw_title()
	elif mode == "levels":
		_draw_levels_heading()
	else:
		_draw_settings_heading()
	# ท้ายจอ: ตั๋วเฉลย และปุ่มลัด
	var left_text := "%s: %d" % [tr("Hint tickets"), _tickets]
	var right_text := tr("M: sound   Esc: menu")
	var lw := serif.get_string_size(left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var rw := serif.get_string_size(right_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	for plate in [Rect2(40, size.y - 62, lw + 16, 28), Rect2(size.x - 48 - rw - 8, size.y - 62, rw + 16, 28)]:
		draw_rect(plate, Color(CARD, 0.92))
		draw_rect(plate, Color(SEPIA, 0.5), false, 1.0)
	draw_string(serif, Vector2(48, size.y - 42), left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SEPIA)
	draw_string(serif, Vector2(0, size.y - 42), right_text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 48, 16, SEPIA)

func _draw_title() -> void:
	var plaque := Rect2(360, 44, 560, 190)
	# แสงเรืองรองหลังชื่อไทย กะพริบช้า ๆ
	var pulse := 0.5 + 0.5 * sin(_time * 1.6)
	var glow_center := Vector2(640, 186)
	for i in 8:
		draw_circle(glow_center, 150 - i * 14, Color(BRASS_LIGHT, 0.035 + 0.02 * pulse))
	_card(plaque, INK)
	_centered(plaque, tr("Gear of Tomorrow").to_upper(), 42, INK, 112)
	# เส้นประดับพร้อมเฟืองเล็กตรงกลาง
	draw_line(Vector2(plaque.position.x + 60, 134), Vector2(623, 134), Color(SEPIA, 0.8), 1.5)
	draw_line(Vector2(657, 134), Vector2(plaque.end.x - 60, 134), Color(SEPIA, 0.8), 1.5)
	_draw_gear(Vector2(640, 134), 8, 11.0, _time * 0.8)
	_centered(plaque, "ฟันเฟืองที่เรืองรอง", 34, Color("8a5f14"), 190)
	_centered(Rect2(0, 0, size.x, 0), tr("A puzzle of cogs and revolutions"), 16, SEPIA, 266)

func _draw_levels_heading() -> void:
	var plaque := Rect2(440, 52, 400, 110)
	_card(plaque, INK)
	_centered(plaque, tr("SELECT LEVEL"), 36, INK, 118)
	draw_line(Vector2(plaque.position.x + 50, 134), Vector2(plaque.end.x - 50, 134), Color(SEPIA, 0.8), 1.5)

# การ์ดด่าน: เลขใหญ่ + คะแนนดีสุด / ล็อก / เครื่องหมายผ่านแล้ว
func _draw_level_card(b : Button, i : int) -> void:
	var locked : bool = not _unlocked[i]
	var done : bool = _best[i] != Vector2i.ZERO
	var rect := Rect2(Vector2.ZERO, b.size)
	var accent := GREEN if done else (Color(SEPIA, 0.6) if locked else INK)
	b.draw_rect(rect.grow(-1), Color("e9e0c8") if locked else CARD)
	b.draw_rect(rect.grow(-1), accent, false, 2.5)
	b.draw_rect(rect.grow(-6), Color(accent, 0.35), false, 1.0)
	b.draw_string(serif, Vector2(0, 54), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 38, accent)
	if locked:
		# กุญแจล็อก
		var c := Vector2(b.size.x / 2.0, 76)
		b.draw_rect(Rect2(c - Vector2(9, 2), Vector2(18, 13)), SEPIA)
		b.draw_arc(c + Vector2(0, -2), 6, PI, TAU, 12, SEPIA, 2.5)
	elif done:
		b.draw_string(serif, Vector2(0, 84), tr("Best %d p. / %d slots") % [_best[i].x, _best[i].y], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 12, SEPIA)
		var cc := Vector2(b.size.x - 18, 18)
		b.draw_circle(cc, 10, GREEN)
		b.draw_polyline(PackedVector2Array([cc + Vector2(-4, 0), cc + Vector2(-1, 4), cc + Vector2(5, -4)]), PAPER, 2.0, true)
	else:
		b.draw_string(serif, Vector2(0, 84), tr("New"), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 14, SEPIA)

# ---------- หน้า Settings: ระดับเสียง ภาษา ล้างความคืบหน้า ----------
func _build_settings() -> void:
	var knob := _knob_texture()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(INK, 0.35)
	track.set_content_margin_all(0)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = BRASS
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	var rows := [["Music", 250], ["Effects", 320]]
	for row in rows:
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.position = Vector2(560, row[1] + 6)
		slider.size = Vector2(300, 28)
		slider.focus_mode = Control.FOCUS_NONE
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill)
		slider.add_theme_icon_override("grabber", knob)
		slider.add_theme_icon_override("grabber_highlight", knob)
		slider.set_meta("row", row[0])
		add_child(slider)
		_settings_nodes.append(slider)
	var music_slider : HSlider = _settings_nodes[0]
	var sfx_slider : HSlider = _settings_nodes[1]
	music_slider.value = audio.music_volume if audio else 1.0
	sfx_slider.value = audio.sfx_volume if audio else 1.0
	music_slider.value_changed.connect(func(v): if audio: audio.set_music_volume(v))
	sfx_slider.value_changed.connect(func(v):
		if audio:
			audio.set_sfx_volume(v)
			audio.play_sfx("place")) # ฟังตัวอย่างระดับเสียงเอฟเฟกต์
	var lang := _make_button("TH / EN", Rect2(510, 392, 260, 46), Callable(self, "_emit_language"))
	_reset_button = _make_button("Reset progress", Rect2(510, 452, 260, 46), _on_reset_pressed)
	for b in [lang, _reset_button]:
		_settings_nodes.append(b)

# กดครั้งแรกให้ยืนยัน กดซ้ำจึงล้างจริง กันกดพลาด
func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_button.text = "Click again to confirm"
		get_tree().create_timer(3.0).timeout.connect(func():
			if _reset_armed:
				_reset_armed = false
				_reset_button.text = "Reset progress")
		return
	_reset_armed = false
	_reset_button.text = "Reset progress"
	reset_progress_pressed.emit()

func _knob_texture() -> ImageTexture:
	var img := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	for y in 26:
		for x in 26:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(13, 13))
			if d <= 12.0:
				img.set_pixel(x, y, INK if d > 9.0 else BRASS_LIGHT)
	return ImageTexture.create_from_image(img)

func _draw_settings_heading() -> void:
	var plaque := Rect2(440, 52, 400, 110)
	_card(plaque, INK)
	_centered(plaque, tr("Settings"), 36, INK, 118)
	draw_line(Vector2(plaque.position.x + 50, 134), Vector2(plaque.end.x - 50, 134), Color(SEPIA, 0.8), 1.5)
	for row in [["Music", 250], ["Effects", 320]]:
		var plate := Rect2(392, row[1] + 2, 156, 36)
		draw_rect(plate, Color(CARD, 0.94))
		draw_rect(plate, Color(SEPIA, 0.5), false, 1.0)
		draw_string(serif, Vector2(plate.position.x, row[1] + 28), tr(row[0]), HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 22, INK)
