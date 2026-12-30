extends SceneTree
# godot --headless -s res://tools/verify_stars.gd
# เล่นเฉลยใน par_solutions.cfg ซ้ำในเกมจริง แล้วเช็กว่าทุกดาว (ทุกด่าน ทุกแกน) เก็บได้จริง
func _init() -> void:
	_run()

func _run() -> void:
	var v = load("res://scenes/board_view.tscn").instantiate()
	root.add_child(v)
	await process_frame
	var file := ConfigFile.new()
	file.load("res://tools/par_solutions.cfg")
	var bad := 0
	for n in Levels.ALL.size():
		var d: Dictionary = Levels.ALL[n]
		if not d.has("par"):
			continue
		var line := "%d %s:" % [n + 1, d.title]
		for i in 3:
			var axis: String = ["cost", "area", "friction"][i]
			var w: Array = file.get_value(d.title, axis, [])
			var got := "ไม่มีเฉลย"
			var ok := false
			if not w.is_empty():
				v._load_level(n)
				v._clear_last()
				v._load_level(n)
				var m: Dictionary = w[1]
				var placed := true
				for c: Vector2i in m.parts:
					placed = v.board.place(c, m.parts[c][0], m.parts[c][1]) and placed and m.parts[c][0] in d.tools
				for l: Array in m.belts:
					placed = v.board.add_belt(l[0], l[1]) and placed
				for c: Vector2i in m.levers:
					placed = v.board.add_lever(c) and placed
				v.pins = w[2].duplicate(true)
				v._refresh()
				ok = placed and v.won and v.now_score[axis] <= d.par[i] + 0.001
				got = str(v.now_score.get(axis, "-")) if v.won else "ไม่ชนะ"
			if not ok:
				bad += 1
			line += "  %s %s/%s %s" % [axis, got, d.par[i], "OK" if ok else "FAIL"]
		print(line)
	print("stars failed: ", bad)
	quit(1 if bad else 0)
