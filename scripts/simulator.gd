extends RefCounted
class_name Simulator

static func solve(source : Vector2i, links: Array[Link]) -> Dictionary: #Return solving version of all the part in link
	var speeds : Dictionary = {source : [1,1]} # [Numerator , Denominator] , negative = reverse dir , [1,1] = ref point compare to starter itseld
	var queue : Array[Vector2i] = [source]
	var jammed : bool = false
	while not queue.is_empty():
		var cur : Vector2i = queue.pop_front() # cur = current
		for link in links:
			var next: Vector2i
			var s: Array
			if link.a == cur:
				next = link.b
				s = _reduce(speeds[cur][0] * link.ratio_num, speeds[cur][1] * link.ratio_den) #ratio of speed
			elif link.b == cur: #reverse dir
				next = link.a
				s = _reduce(speeds[cur][0] * link.ratio_den, speeds[cur][1] * link.ratio_num)
			else:
				continue
			if not speeds.has(next):
				speeds[next] = s
				queue.append(next)
			elif speeds[next] != s:  # two way have no exact same value
				jammed = true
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
	
