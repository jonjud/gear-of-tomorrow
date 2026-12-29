extends SceneTree
# godot --headless -s res://tools/check_lessons.gd : ทำตามเงาของทุกด่านสอนแล้วต้องชนะ
func _init() -> void:
	_run()

func _run() -> void:
	var v = load("res://scenes/board_view.tscn").instantiate()
	root.add_child(v)
	await process_frame
	var failed := 0
	for n in Levels.ALL.size():
		v._load_level(n)
		if not v.data.has("steps"):
			continue
		solve(v)
		if not v.won:
			failed += 1
			print("FAIL ", n + 1, " ", v.data.title, ": ", v.status)
		for type: StringName in v.data.tools:
			v._demo(type)
	print("lessons failed: ", failed)
	quit(failed)

static func solve(v) -> void:
	for s: Array in v.data.get("steps", []):
		match s[0]:
			"put", "turn": v.board.place(s[2], s[1], s[3])
			"belt": v.board.add_belt(s[1], s[2])
			"lever": v.board.add_lever(s[2])
			"pins": v.pins[0] = range(12)
	v._refresh()
