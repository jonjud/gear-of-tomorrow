class_name Audio
extends Node
# เสียงทั้งหมดของเกม: BGM วนลูป + เอฟเฟกต์ 4 ชิ้น (กด M เพื่อปิด/เปิดเสียง)

const BGM_DB := -16.0
const SFX_DB := -4.0
const SFX_NAMES := ["place", "remove", "jam", "complete"]

var bgm := AudioStreamPlayer.new()
var sfx := {} # ชื่อ -> AudioStreamPlayer (แยกตัวต่อเสียง จะได้เล่นซ้อนกันได้)

func _ready() -> void:
	var music : AudioStreamOggVorbis = load("res://assets/audio/bgm.ogg")
	music.loop = true
	bgm.stream = music
	bgm.volume_db = BGM_DB
	add_child(bgm)
	bgm.play()
	for sfx_name in SFX_NAMES:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/%s.wav" % sfx_name)
		player.volume_db = SFX_DB
		add_child(player)
		sfx[sfx_name] = player

func play_sfx(sfx_name : String) -> void:
	if sfx.has(sfx_name):
		sfx[sfx_name].play()

func toggle_mute() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))

func _unhandled_key_input(event : InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
