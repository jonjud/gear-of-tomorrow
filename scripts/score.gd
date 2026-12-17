class_name Score
const PATH := "user://scores_v2.cfg"

static func save_best(key: String, pieces: int, area: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	var old : Vector2i = cfg.get_value(key, "best", Vector2i.ZERO)
	var new := Vector2i(pieces, area)
	if old == Vector2i.ZERO or new < old: # compare piece first
		cfg.set_value(key, "best", new)
		cfg.save(PATH)


static func load_best(key: String) -> Vector2i:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	return cfg.get_value(key, "best", Vector2i.ZERO)
