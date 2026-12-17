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
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
		body.text = tr("PAGE_%d_BODY" % page)
	else:
		title.text = "%d / %d" % [page, PAGES]
		body.text = tr("Solve more levels to unlock this page.")
	show()
