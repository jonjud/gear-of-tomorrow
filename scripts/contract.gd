extends RefCounted
class_name Contract

# target = {cam: Vector2i, offset: int, lobes: int, want: Array}
static func check(timeline: Dictionary, targets: Array) -> Dictionary:
	var history: Array = timeline.history
	var win: bool = timeline.jam_beats.is_empty()
	var got := []
	for t in targets:
		var hits := Cam.strikes(history, t.cam, t.offset, t.lobes)
		hits.sort()
		var want: Array = t.want.duplicate()
		want.sort()
		var end: Array = history[24][t.cam]
		var closed: bool = end[0] % (end[1] * (24 / t.lobes)) == 0
		if hits != want or not closed:
			win = false
		got.append(hits)
	return {"win": win, "got": got}
