class_name Score
const PATH := "user://scores.cfg"

static func save_best(level_key : StringName , pieces : int, area : int) -> void:
	var cfg : ConfigFile = ConfigFile.new()
	cfg.load(PATH)
	
	cfg.set_value(level_key, "pieces", pieces)
	cfg.set_value(level_key,"area",area)
	cfg.save(PATH)


static func load_best(level_key : StringName) -> Dictionary:
	var cfg : ConfigFile = ConfigFile.new()
	var err := cfg.load(PATH)
	
	if err != OK:
		return {}
	
	if not cfg.has_section(String(level_key)):
		return {}
	
	return {
		"pieces" : cfg.get_value(level_key, "pieces", 0),
		"area" : cfg.get_value(level_key,"area",0)
	}
