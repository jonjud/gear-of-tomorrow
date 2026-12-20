class_name Journal
extends Panel

const PAGES := 6
const INK := Color("1f3a5f")

var page := 1
var title := Label.new()
var body := Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP # Preventing touching da board
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f3ead3")
	add_theme_stylebox_override("panel", paper)

	_label(title, Rect2(240, 80, 800, 60), 36)
	_label(body, Rect2(240, 170, 800, 380), 24)
	body.autowrap_mode = TextServer.AUTOWRAP_OFF # _wrap() ตัดบรรทัดเอง
	_button("<", 240, func(): show_page(page - 1))
	_button(">", 380, func(): show_page(page + 1))
	_button("Close", 900, hide)
	hide()
	var font := preload("res://assets/fonts/Trirong-Regular.ttf")
	title.add_theme_font_override("font", font)
	body.add_theme_font_override("font", font)

func _label(label : Label, rect : Rect2, font_size : int) -> void:
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	add_child(label)

func _button(text : String, x : float, action : Callable) -> void:
	var button := Button.new()
	button.text = text
	button.position = Vector2(x, 600)
	button.size = Vector2(120, 60)
	button.pressed.connect(action)
	add_child(button)

func unlocked() -> int:
	var cfg := ConfigFile.new()
	cfg.load(Score.PATH)
	return mini(cfg.get_sections().size() / 2, PAGES)

func show_page(number : int) -> void:
	page = clampi(number, 1, PAGES)
	if page <= unlocked():
		title.text = tr("PAGE_%d_TITLE" % page)
		body.text = _wrap(tr("PAGE_%d_BODY" % page))
	else:
		title.text = "%d / %d" % [page, PAGES]
		body.text = _wrap(tr("Solve more levels to unlock this page."))
	show()

# ตัดบรรทัดเอง: ไทยไม่มีช่องว่างระหว่างคำ ตัวตัดคำอัตโนมัติจึงตัดกลางคำ
# ในไฟล์แปลมีตัวคั่น U+200B คั่นระหว่างคำไทยไว้ ที่นี่ตัดบรรทัดเฉพาะตรงตัวคั่นหรือช่องว่าง
func _wrap(text : String) -> String:
	var zwsp := char(0x200B)
	var font : Font = body.get_theme_font("font")
	var font_size : int = body.get_theme_font_size("font_size")
	var max_width : float = body.size.x
	var tokens : PackedStringArray = []
	for chunk in text.split(zwsp):
		var parts := chunk.split(" ")
		for i in parts.size():
			tokens.append(parts[i] + (" " if i < parts.size() - 1 else ""))
	var lines : PackedStringArray = []
	var line := ""
	for token in tokens:
		if line != "" and font.get_string_size(line + token, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			lines.append(line.strip_edges(false, true))
			line = ""
		line += token
	lines.append(line)
	return "\n".join(lines)
