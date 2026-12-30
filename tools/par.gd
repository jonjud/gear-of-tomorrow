extends SceneTree
# godot --headless -s res://tools/par.gd -- <เลขด่าน> [วินาทีต่อแกน]
# หาค่า "ดาว" ของด่านปริศนา: เริ่มจากเฉลย seed แล้วสุ่มปรับให้ถูก/เล็ก/ลื่นขึ้น ใช้ตัวจำลองจริงของเกม
const S := Vector2i(0, 2)
const AXES := ["cost", "area", "friction"]

# "ด่าน": [[x, y, ชนิด]...], สายพาน, คลัตช์ที่ต่อก้าน, หมุด
var seeds := {
	5: [[[1,2,"gear"],[2,2,"gear"],[2,1,"gear"],[2,0,"gear"],[3,0,"gear"],[4,0,"gear"],[5,0,"cam"],[6,0,"rod"],[2,3,"gear"],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"gear"],[5,5,"cam"],[6,5,"rod"]], [], [], []],
	8: [[[1,2,"gear"],[2,2,"gear"],[3,2,"gear"],[4,2,"gear"],[5,2,"gear"],[5,1,"gear"],[5,0,"cam1"],[6,0,"rod"]], [], [], []],
	9: [[[1,2,"pulley"],[5,2,"pulley"],[5,1,"gear"],[5,3,"gear"],[5,4,"gear"],[5,0,"cam1"],[6,0,"rod"],[5,5,"cam1"],[6,5,"rod"]], [[[1,2],[5,2]]], [], []],
	17: [[[1,2,"gear"],[2,2,"gear"],[2,1,"clutch",1],[2,0,"gear"],[3,0,"gear"],[4,0,"gear"],[5,0,"cam"],[6,0,"rod"],[2,3,"clutch",1],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"gear"],[5,5,"cam"],[6,5,"rod"],[0,0,"drum"]], [], [[2,1],[2,3]], [[0, 1, 2, 3, 4, 8, 9, 10, 11, 12, 13, 14],[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 19]]],
	18: [[[1,2,"gear"],[2,2,"gear"],[2,1,"clutch",1],[2,0,"gear"],[3,0,"gear"],[4,0,"comp"],[5,0,"cam"],[6,0,"rod"],[2,3,"clutch",1],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"gear"],[5,5,"cam"],[6,5,"rod"],[0,0,"drum"]], [], [[2,1],[2,3]], [[0, 1, 2, 3, 4, 7, 8, 9, 10, 11, 12, 14, 15, 16, 17, 18, 19, 22],[0, 1, 2, 3, 4, 10, 11, 12, 13, 14, 15, 16]]],
	19: [[[1,2,"gear"],[2,2,"gear"],[2,1,"clutch",1],[2,0,"gear"],[3,0,"gear"],[4,0,"comp"],[5,0,"cam"],[6,0,"rod"],[2,3,"clutch",1],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"comp"],[5,5,"cam"],[6,5,"rod"],[0,0,"drum"]], [], [[2,1],[2,3]], [[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12],[0, 1, 2, 3, 4, 9, 10, 11, 12, 13, 14, 21]]],
	21: [[[1,2,"gear"],[2,2,"pulley"],[4,2,"pulley"],[5,2,"gear"],[5,1,"gear"],[5,0,"cam"],[6,0,"rod"],[5,3,"gear"],[5,4,"gear"],[5,5,"cam"],[6,5,"rod"]], [[[2,2],[4,2]]], [], []],
	11: [[[1,2,"gear"],[2,2,"gear"],[2,3,"gear"],[2,4,"gear"],[3,4,"gear"],[4,4,"gear"],[4,3,"gear"],[4,2,"comp"],[5,2,"cam"],[6,2,"rod"]], [], [], []],
	12: [[[1,2,"gear"],[2,2,"gear"],[2,1,"gear"],[2,0,"gear"],[3,0,"gear"],[4,0,"comp"],[5,0,"cam"],[6,0,"rod"],[2,3,"gear"],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"gear"],[5,5,"cam"],[6,5,"rod"]], [], [], []],
	13: [[[1,2,"gear"],[2,2,"gear"],[2,1,"gear"],[2,0,"gear"],[3,0,"gear"],[4,0,"comp"],[5,0,"cam"],[6,0,"rod"]], [], [], []],
	14: [[[1,2,"gear"],[2,2,"gear"],[3,2,"gear"],[4,2,"gear"],[4,1,"comp",3],[4,0,"gear"],[5,0,"cam"],[6,0,"rod"],[4,3,"gear"],[4,4,"gear"],[4,5,"gear"],[5,5,"cam"],[6,5,"rod"]], [], [], []],
	15: [[[1,2,"gear"],[2,2,"clutch"],[3,2,"gear"],[4,2,"comp"],[5,2,"cam"],[6,2,"rod"],[2,4,"drum"]], [], [[2,2]], [0,1,2,3,4,5,6,7,8,9,10,11,18,19,20,21,22,23]],
	16: [[[1,2,"gear"],[2,2,"gear"],[2,1,"clutch",1],[2,0,"gear"],[3,0,"gear"],[4,0,"comp"],[5,0,"cam"],[6,0,"rod"],[2,3,"gear"],[2,4,"gear"],[2,5,"gear"],[3,5,"gear"],[4,5,"comp"],[5,5,"cam"],[6,5,"rod"],[0,0,"drum"]], [], [[2,1]], [0,1,2,3,4,5,6,7,8,9,10,11,18,19,20,21,22,23]],
	"8b": [[[1,2,"gear"],[2,2,"gear"],[3,2,"clutch"],[4,2,"gear"],[5,2,"gear"],[5,1,"gear"],[5,0,"cam"],[6,0,"rod"],[3,4,"drum"]], [], [[3,2]], [0,1,2,3,4,5,6,7,8,9,10,11]],
	"9b": [[[1,2,"gear"],[2,2,"clutch"],[3,2,"gear"],[4,2,"gear"],[5,2,"gear"],[5,1,"gear"],[5,3,"gear"],[5,4,"gear"],[5,0,"cam"],[6,0,"rod"],[5,5,"cam"],[6,5,"rod"],[2,4,"drum"]], [], [[2,2]], [0,1,2,3,4,5,6,7,8,9,10,11]],
}
var data: Dictionary
var pins: Array
var witness := {}  # แกน -> [คะแนน, เครื่อง] ไว้ให้ tools/verify_stars.gd เล่นซ้ำ

func note(m: Dictionary, sc: Dictionary) -> void:
	for k: String in AXES:
		if not witness.has(k) or sc[k] < witness[k][0][k]:
			witness[k] = [sc, copy(m)]

func v(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

# คืนคะแนน ถ้าเครื่องชนะ ไม่งั้นคืน {}
func score(m: Dictionary) -> Dictionary:
	var b := Board.new()
	b.place(S, &"source")
	for y: int in data.get("wall", []):
		b.blocked[Vector2i(3, y)] = true
	for c: Vector2i in data.targets:
		b.blocked[c] = true
	for c: Vector2i in m.parts:
		if not b.place(c, m.parts[c][0], m.parts[c][1]):
			return {}
	for l: Array in m.belts:
		if not b.add_belt(l[0], l[1]):
			return {}
	for c: Vector2i in m.levers:
		if not b.add_lever(c):
			return {}
	for c: Vector2i in b.parts:
		if b.parts[c].type in [&"clutch", &"rev", &"two"] and b.parts[c].row == Board.NO_LEVER:
			return {}
	var links := b.links()
	var speeds: Dictionary = Simulator.solve(S, links).speeds
	for c: Vector2i in data.targets:  # เช็กเร็ว: ก้าน+ลูกเบี้ยวต้องมีแรง
		var rod: Dictionary = b.parts.get(c + Vector2i.LEFT, {})
		var cam: Dictionary = b.parts.get(c + Vector2i.LEFT * 2, {})
		if rod.get("type") != &"rod" or rod.rot % 2 != 0 or cam.get("type") not in [&"cam", &"cam1"] or not speeds.has(c + Vector2i.LEFT * 2):
			return {}
	var run := Timeline.run(S, links, pins)
	var goals := []
	for c: Vector2i in data.targets:
		var at := c + Vector2i.LEFT * 2
		goals.append({"cam": at, "offset": b.parts[at].rot * 6, "lobes": 1 if b.parts[at].type == &"cam1" else 2, "want": data.targets[c]})
	if not Contract.check(run, goals).win:
		return {}
	return Score.of(b, [S], speeds)

func copy(m: Dictionary) -> Dictionary:
	return {"parts": m.parts.duplicate(true), "belts": m.belts.duplicate(true), "levers": m.levers.duplicate()}

func mutate(m: Dictionary) -> void:
	var cells: Array = m.parts.keys()
	var c: Vector2i = cells.pick_random()
	match randi() % 5:
		0:  # รื้อ
			m.parts.erase(c)
			m.belts = m.belts.filter(func(l): return not c in l)
			m.levers.erase(c)
		1:  # วางเพิ่มข้างของเดิม
			var at: Vector2i = c + LinkBuilder.DIRS.pick_random()
			if not m.parts.has(at):
				m.parts[at] = [data.tools.pick_random(), randi() % 4]
		2:  # เปลี่ยนชนิด
			if m.parts[c][0] != &"drum":
				m.parts[c][0] = data.tools.pick_random()
		3:  # ย้าย 1 ช่อง
			var to: Vector2i = c + LinkBuilder.DIRS.pick_random()
			if not m.parts.has(to):
				m.parts[to] = m.parts[c]
				m.parts.erase(c)
				for l: Array in m.belts:
					for i in 2:
						if l[i] == c:
							l[i] = to
				var k: int = m.levers.find(c)
				if k >= 0:
					m.levers[k] = to
		4:
			m.parts[c][1] = randi() % 4

# ลองมุมลูกเบี้ยวทุกแบบ ให้ seed ไม่ต้องคิดมุมเอง
func phase(m: Dictionary) -> bool:
	var cams: Array = m.parts.keys().filter(func(c): return m.parts[c][0] in [&"cam", &"cam1"])
	for n in int(pow(4, cams.size())):
		for i in cams.size():
			m.parts[cams[i]][1] = (n >> (i * 2)) & 3
		if not score(m).is_empty():
			return true
	return false

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0])
	var id: Variant = args[0] if args[0].ends_with("b") else n
	var secs := float(args[1]) if args.size() > 1 else 6.0
	data = Levels.ALL[n - 1]
	var s: Array = seeds[id]
	pins = [[], [], [], []]
	if not s[3].is_empty():
		var rows: Array = s[3] if s[3][0] is Array else [s[3]]
		for i in rows.size():
			pins[i] = rows[i].map(func(b): return int(b))
	var start := {"parts": {}, "belts": [], "levers": []}
	for p: Array in s[0]:
		start.parts[Vector2i(p[0], p[1])] = [StringName(p[2]), p[3] if p.size() > 3 else 0]
	for l: Array in s[1]:
		start.belts.append([v(l[0]), v(l[1])])
	for c: Array in s[2]:
		start.levers.append(v(c))
	if not phase(start):
		print(n, " SEED FAIL")
		quit(1)
		return
	var par := {}
	var examples := {}
	for axis: String in AXES:
		var best := copy(start)
		var best_s := score(best)
		note(best, best_s)
		var key := func(x: Dictionary): return x[axis] * 1000.0 + x.cost + x.area + x.friction
		var cur := copy(best)
		var cur_k: float = key.call(best_s)
		var end := Time.get_ticks_msec() + int(secs * 1000)
		var since := 0
		while Time.get_ticks_msec() < end:
			var next := copy(cur)
			for i in 1 + randi() % 3:
				if not next.parts.is_empty():
					mutate(next)
			var sc := score(next)
			since += 1
			if not sc.is_empty():
				note(next, sc)
				for k: String in AXES:
					par[k] = minf(par.get(k, sc[k]), sc[k])
			if not sc.is_empty() and key.call(sc) <= cur_k:
				cur = next
				cur_k = key.call(sc)
				if cur_k < key.call(best_s):
					best = copy(next)
					best_s = sc
					since = 0
			if since > 3000:  # ติดตัน: กลับไปที่ดีสุด
				cur = copy(best)
				cur_k = key.call(best_s)
				since = 0
		par[axis] = minf(par.get(axis, best_s[axis]), best_s[axis])
		examples[axis] = best_s
	var file := ConfigFile.new()
	file.load("res://tools/par_solutions.cfg")
	for k: String in AXES:
		var old: Array = file.get_value(data.title, k, [])
		if old.is_empty() or witness[k][0][k] < old[0][k]:
			file.set_value(data.title, k, witness[k] + [pins])
	file.save("res://tools/par_solutions.cfg")
	print("PAR ", n, " ", data.title, " ", par, " | ", examples)
	quit()
