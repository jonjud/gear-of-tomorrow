extends RefCounted
class_name Cam

# offset = มุมตอนวาง (หน่วย 1/24 รอบ: 0, 6, 12, 18)
static func strikes(history: Array, cell: Vector2i, offset: int, lobes: int) -> Array[int]:
	var period := 24 / lobes
	var hits: Array[int] = []
	for beat in range(1, 25):
		var prev: Array = history[beat - 1][cell]
		var now: Array = history[beat][cell]
		var p : float = float(prev[0] + offset * prev[1]) / (prev[1] * period)
		var q : float = float(now[0] + offset * now[1]) / (now[1] * period)
		var forward := q > p and floori(q) > floori(p)
		var backward := q < p and ceili(q) < ceili(p)
		if forward or backward:
			hits.append(beat % 24)
	return hits
