extends SceneTree
func _initialize(): run()
func part_key(d : PartData) -> String:
	if d.is_compound: return "c%d_%d" % [d.teeth_a, d.teeth_b]
	return ["", "small", "medium", "big"][d.size]
func run():
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await process_frame
	var out := {}
	for lv in m.levels:
		var o := {"grid": [lv.grid_size.x, lv.grid_size.y], "restricted": [], "source": [], "targets": [], "limits": {}}
		for c in lv.restricted_cells: o.restricted.append([c.x, c.y])
		for s in lv.source_data:
			o.source.append({"cell": [s.s_placed_cell.x, s.s_placed_cell.y], "size": s.s_part.size, "vel": s.s_velocity, "cw": s.s_is_cw})
		for t in lv.objective_data:
			o.targets.append({"cell": [t.obj_placed_cell.x, t.obj_placed_cell.y], "size": t.obj_part.size, "vel": t.obj_req_velocity, "cw": t.obj_req_is_cw, "tol": t.obj_tolerance})
		for g in lv.gear_limits:
			o.limits[part_key(g.gear_part)] = g.gear_amount if "gear_amount" in g else g.get("amount")
		out[String(lv.level_key)] = o
	var f := FileAccess.open("/home/claude/levels.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()
