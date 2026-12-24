extends Node2D

func _ready() -> void:
	_test_link_builder()
	_test_board()
	
	var links: Array[Link] = [
		_link(0, 1, -1, 1),  # เฟือง 8 → 8
		_link(1, 2, -1, 2),  # เฟือง 8 → 16
	]
	var r := Simulator.solve(Vector2i(0, 0), links)
	assert(r.speeds[Vector2i(2, 0)] == [1, 2])
	assert(not r.jammed)

	links.append(_link(0, 2, 1, 1))  # ทางที่สองที่ขัดกัน
	assert(Simulator.solve(Vector2i(0, 0), links).jammed)
	print("ผ่านหมด")
	
	var gear := _link(0, 1, -1, 1)    # ต้นทาง → คลัตช์
	var gated := _link(1, 2, -1, 1)   # คลัตช์ → ลูกเบี้ยว
	gated.clutch_row = 0
	var chain: Array[Link] = [gear, gated]
	var t := Timeline.run(Vector2i(0, 0), chain, [range(12)])
	var cam := Vector2i(2, 0)
	assert(t.history[12][cam] == [12, 1])  # หมุนครึ่งรอบ
	assert(t.history[24][cam] == [12, 1])  # แล้วค้าง
	print("Timeline ผ่าน")
	assert(Cam.strikes(t.history, cam, 0, 2) == [12])  # ด่าน 2
	assert(Cam.strikes(t.history, cam, 6, 2) == [6])   # ค้อนด่าน 3
	gated.clutch_row = -1  # ถอดคลัตช์ หมุนตลอด
	var free := Timeline.run(Vector2i(0, 0), chain, [])
	assert(Cam.strikes(free.history, cam, 0, 2) == [12, 0])
	print("Cam ผ่าน")
	var src := _link(0, 1, -1, 1)
	var bell := _link(1, 2, -1, 1)
	var hammer := _link(1, 3, -1, 1)
	bell.clutch_row = 0
	hammer.clutch_row = 0
	var lv3: Array[Link] = [src, bell, hammer]
	var targets := [
		{"cam": Vector2i(2, 0), "offset": 0, "lobes": 2, "want": [12]},
		{"cam": Vector2i(3, 0), "offset": 6, "lobes": 2, "want": [6]},
	]
	var ok := Timeline.run(Vector2i(0, 0), lv3, [range(12)])
	assert(Contract.check(ok, targets).win)
	var bad := Timeline.run(Vector2i(0, 0), lv3, [range(6)])  # หมุดครึ่งเดียว
	assert(not Contract.check(bad, targets).win)
	print("ด่าน 3 ผ่าน")

func _link(ax: int, bx: int, num: int, den: int) -> Link: #create link 
	var l := Link.new()
	l.a = Vector2i(ax, 0)
	l.b = Vector2i(bx, 0)
	l.ratio_num = num
	l.ratio_den = den
	return l

func _test_link_builder() -> void:
	var parts := {Vector2i(0, 2): {"type": &"source"}}
	for c in [Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2),
			Vector2i(5, 1), Vector2i(5, 3), Vector2i(5, 4)]:
		parts[c] = {"type": &"gear"}
	parts[Vector2i(2, 2)] = {"type": &"clutch", "rot": 0, "row": 0}
	var bell := Vector2i(5, 0)
	var hammer := Vector2i(5, 5)
	parts[bell] = {"type": &"cam"}
	parts[hammer] = {"type": &"cam"}

	var t := Timeline.run(Vector2i(0, 2), LinkBuilder.build(parts), [range(12)])
	assert(Cam.strikes(t.history, bell, 0, 2) == [12])
	assert(Cam.strikes(t.history, hammer, 6, 2) == [6])
	
	var b := {Vector2i(0, 0): {"type": &"pulley"}, Vector2i(4, 0): {"type": &"pulley"}}
	var belts := [[Vector2i(0, 0), Vector2i(4, 0)]]
	var r := Simulator.solve(Vector2i(0, 0), LinkBuilder.build(b, belts))
	assert(r.speeds[Vector2i(4, 0)] == [1, 1])  # ทิศเดิม
	print("สายพาน ผ่าน")
	print("LinkBuilder ผ่าน")

func _test_board() -> void:
	var board := Board.new()
	for c in [Vector2i(0, 1), Vector2i(4, 1), Vector2i(2, 0), Vector2i(2, 3), Vector2i(1, 0)]:
		assert(board.place(c, &"pulley"))
	assert(not board.place(Vector2i(0, 1), &"gear"))              # ช่องไม่ว่าง
	assert(board.add_belt(Vector2i(0, 1), Vector2i(4, 1)))
	assert(not board.add_belt(Vector2i(2, 0), Vector2i(2, 3)))    # ตัดกัน
	assert(not board.add_belt(Vector2i(1, 0), Vector2i(2, 0)))    # สั้นไป
	board.remove(Vector2i(0, 1))
	assert(board.belts.is_empty())                                # สายหายตามรอก
	print("Board ผ่าน")
