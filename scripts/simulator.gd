class_name Simulator
extends RefCounted

static func solve(source: Vector2i, links: Array[Link]) -> Dictionary:
	var speeds := {source: [1, 1]}  # [เศษ, ส่วน] ติดลบ = กลับทิศ
	var queue: Array[Vector2i] = [source]
	var jammed := false
	var inputs := {}  # ดิฟเฟอเรนเชียล -> ขาเข้า
	for link in links:
		if link.type == &"diff_in":
			inputs.get_or_add(link.b, []).append(link)
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for link in links:
			if link.type == &"diff_in":
				continue
			var next: Vector2i
			var s: Array
			if link.a == cur:
				next = link.b
				s = _reduce(speeds[cur][0] * link.ratio_num, speeds[cur][1] * link.ratio_den)
				if link.type == &"wire":
					s = [1, 1]  # มอเตอร์ความเร็วคงที่
			elif link.b == cur and link.type not in [&"wire", &"diff_out"]:
				next = link.a
				s = _reduce(speeds[cur][0] * link.ratio_den, speeds[cur][1] * link.ratio_num)
			else:
				continue
			if not speeds.has(next):
				speeds[next] = s
				queue.append(next)
			elif speeds[next] != s:
				jammed = true
		if queue.is_empty():  # ดิฟฯ คำนวณเมื่อรู้ครบสองขา: ค่าเฉลี่ย
			for cell: Vector2i in inputs:
				var l: Array = inputs[cell]
				if speeds.has(cell) or l.size() < 2 or not (speeds.has(l[0].a) and speeds.has(l[1].a)):
					continue
				var x := _reduce(speeds[l[0].a][0] * l[0].ratio_num, speeds[l[0].a][1] * l[0].ratio_den)
				var y := _reduce(speeds[l[1].a][0] * l[1].ratio_num, speeds[l[1].a][1] * l[1].ratio_den)
				speeds[cell] = _reduce(x[0] * y[1] + y[0] * x[1], 2 * x[1] * y[1])
				queue.append(cell)
	return {"speeds": speeds, "jammed": jammed}

static func _reduce(numerator: int, denominator: int) -> Array: # Simplest Form , for easily comparison in array
	var x : int = absi(numerator)
	var y : int = abs(denominator)
	while y != 0: # Euclidean Algorithm , find mod and let x = last y , and y = present mod and loop till y == 0
		var t := x % y
		x = y
		y = t
	var sign_d : int = signi(denominator)
	return [numerator / x * sign_d, denominator / x * sign_d]
