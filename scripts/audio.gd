class_name Audio
extends Node
# เสียงทั้งหมดของเกม: BGM วนลูป + เอฟเฟกต์ (place, remove, jam, complete, click)
# ระดับเสียงเพลง/เอฟเฟกต์ปรับแยกกันได้ และจำค่าไว้ใน user://settings.cfg (กด M เพื่อปิด/เปิดเสียงทั้งหมด)

const SETTINGS_PATH := "user://settings.cfg"
const BGM_DB := -16.0
const SFX_DB := -4.0
const CLICK_DB := -10.0
const SFX_NAMES := ["place", "remove", "jam", "complete", "click"]

var bgm := AudioStreamPlayer.new()
var sfx := {} # ชื่อ -> AudioStreamPlayer (แยกตัวต่อเสียง จะได้เล่นซ้อนกันได้)
var music_volume := 1.0 # 0..1
var sfx_volume := 1.0

func _ready() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	music_volume = float(cfg.get_value("audio", "music", 1.0))
	sfx_volume = float(cfg.get_value("audio", "sfx", 1.0))
	AudioServer.set_bus_mute(0, bool(cfg.get_value("audio", "muted", false)))
	var music : AudioStreamOggVorbis = load("res://assets/audio/bgm.ogg")
	music.loop = true
	bgm.stream = music
	add_child(bgm)
	for sfx_name in SFX_NAMES:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/%s.wav" % sfx_name)
		add_child(player)
		sfx[sfx_name] = player
	_apply_volumes()
	bgm.play()

func _db(base : float, linear : float) -> float:
	return -80.0 if linear <= 0.001 else base + linear_to_db(linear)

func _apply_volumes() -> void:
	bgm.volume_db = _db(BGM_DB, music_volume)
	for sfx_name in sfx:
		sfx[sfx_name].volume_db = _db(CLICK_DB if sfx_name == "click" else SFX_DB, sfx_volume)

func set_music_volume(value : float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save()

func set_sfx_volume(value : float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save()

func play_sfx(sfx_name : String) -> void:
	if sfx.has(sfx_name):
		sfx[sfx_name].play()

func toggle_mute() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	_save()

# ปุ่มทุกปุ่มในเกมมีเสียงคลิก (เรียกครั้งเดียวหลังสร้าง UI เสร็จ)
func attach_click_sounds(root : Node) -> void:
	for child in root.get_children():
		if child is BaseButton and not child.pressed.is_connected(_on_button_pressed):
			child.pressed.connect(_on_button_pressed)
		attach_click_sounds(child)

func _on_button_pressed() -> void:
	play_sfx("click")

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH) # คงค่าอื่นที่อาจมีอยู่ในไฟล์
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "muted", AudioServer.is_bus_mute(0))
	cfg.save(SETTINGS_PATH)

func _unhandled_key_input(event : InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
