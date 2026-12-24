extends RefCounted
class_name Cam

# offset = มุมตอนวาง (หน่วย 1/24 รอบ: 0, 6, 12, 18)
static func strikes(history: Array, cell: Vector2i, offset: int, lobes: int) -> Array[int]:
	var period := 24 / lobes
	var hits: Array[int] = []
	for beat in range(1, 25):
		var prev: Array = history[beat - 1].get(cell, [0, 1])
		var now: Array = history[beat].get(cell, [0, 1])
		var p : float = float(prev[0] + offset * prev[1]) / (prev[1] * period)
		var q : float = float(now[0] + offset * now[1]) / (now[1] * period)
		var passed := range(floori(p) + 1, floori(q) + 1) if q > p else range(ceili(q), ceili(p))
		for k in passed:
			var on_beat: bool = k * period * now[1] == now[0] + offset * now[1]
			hits.append(beat % 24 if on_beat else -1)  # -1 = between beats
	return hits
