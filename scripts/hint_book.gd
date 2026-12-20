class_name HintBook
# ระบบเฉลย: "ตั๋วเฉลย" เก็บใน user://hints.cfg (แยกจาก scores.cfg ที่สมุดบันทึกใช้นับด่าน)
# เฉลยของแต่ละด่านอยู่ใน res://data/solutions.json (สร้างด้วยตัวแก้ปริศนา หรือกด F9 ในเกมเพื่อส่งออกเอง)

const PATH := "user://hints.cfg"
const SOLUTIONS_PATH := "res://data/solutions.json"
const START_TICKETS := 1

static var _solutions : Dictionary = {}
static var _loaded := false

static func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(PATH) # ครั้งแรกยังไม่มีไฟล์ ไม่เป็นไร
	return cfg

static func tickets() -> int:
	return int(_cfg().get_value("hints", "tickets", START_TICKETS))

static func add_ticket(amount : int = 1) -> void:
	var cfg := _cfg()
	cfg.set_value("hints", "tickets", int(cfg.get_value("hints", "tickets", START_TICKETS)) + amount)
	cfg.save(PATH)

# หักตั๋ว 1 ใบ คืน true ถ้าหักได้
static func spend() -> bool:
	var cfg := _cfg()
	var have := int(cfg.get_value("hints", "tickets", START_TICKETS))
	if have <= 0:
		return false
	cfg.set_value("hints", "tickets", have - 1)
	cfg.save(PATH)
	return true

# ด่านที่เคยเปิดเฉลยแล้ว จะเห็นเงาตลอด ไม่ต้องจ่ายซ้ำ (รวมถึงตอนกด Reset)
static func is_revealed(level_key : String) -> bool:
	return (_cfg().get_value("hints", "revealed", []) as Array).has(level_key)

static func mark_revealed(level_key : String) -> void:
	var cfg := _cfg()
	var list : Array = cfg.get_value("hints", "revealed", [])
	if not list.has(level_key):
		list.append(level_key)
	cfg.set_value("hints", "revealed", list)
	cfg.save(PATH)

static func _load_solutions() -> void:
	if _loaded:
		return
	_loaded = true
	var file := FileAccess.open(SOLUTIONS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_solutions = parsed

static func has_solution(level_key : String) -> bool:
	_load_solutions()
	return _solutions.has(level_key) and not (_solutions[level_key] as Array).is_empty()

# คืนรายการ {data: PartData, cell: Vector2i, rot: int} โดยแปลงชื่อชิ้นเป็น PartData ของบอร์ด
static func pieces(level_key : String, parts_by_key : Dictionary) -> Array:
	_load_solutions()
	var out := []
	for item in _solutions.get(level_key, []):
		var data : PartData = parts_by_key.get(item["part"])
		if data == null:
			push_warning("เฉลยอ้างชิ้นที่ไม่รู้จัก: %s" % item["part"])
			continue
		out.append({"data": data, "cell": Vector2i(int(item["cell"][0]), int(item["cell"][1])), "rot": int(item["rot"])})
	return out

# ชื่อชิ้นส่วนที่ใช้ในไฟล์เฉลย: small, medium, big, c16_8, c24_16, c24_8
static func part_key(data : PartData) -> String:
	if data.is_compound:
		return "c%d_%d" % [data.teeth_a, data.teeth_b]
	return ["", "small", "medium", "big"][data.size]
