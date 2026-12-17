# โหลดรูปที่วาดเองจาก res://art/ ถ้าไม่มีไฟล์จะคืน null แล้วเกมวาดด้วยโค้ดแทน
class_name Art

static var _cache : Dictionary = {} # เก็บรูปไว้ ไม่งั้นถูกคืนหน่วยความจำแล้วกลายเป็นสี่เหลี่ยมขาว

static func get_texture(file_name : String) -> Texture2D:
	if not _cache.has(file_name):
		var path := "res://art/%s.png" % file_name
		_cache[file_name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[file_name]
