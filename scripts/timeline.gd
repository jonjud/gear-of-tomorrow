extends RefCounted
class_name Timeline

static func run(source: Vector2i, links: Array[Link], pins: Array) -> Dictionary: #Answer the question from sim , if we let the system go complete 24 beat (1 round) which smooth , which jammed
	var angles := {}  # accum angle [num, den] unit is 1/24 round
	for link in links:
		angles[link.a] = [0, 1]
		angles[link.b] = [0, 1]
	var history := [angles.duplicate()]
	var jam_beats: Array[int] = []
	for beat in 24:
		var active: Array[Link] = []
		for link in links:
			if link.clutch_row == -1 or beat in pins[link.clutch_row]:
				active.append(link)
		var result := Simulator.solve(source, active)
		if result.jammed:
			jam_beats.append(beat)
		else:
			for cell in result.speeds:
				var a: Array = angles.get(cell, [0, 1])
				var s: Array = result.speeds[cell]
				angles[cell] = Simulator._reduce(a[0] * s[1] + s[0] * a[1], a[1] * s[1])
		history.append(angles.duplicate())
	return {"history": history, "jam_beats": jam_beats}
