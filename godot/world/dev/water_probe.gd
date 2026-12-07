extends SceneTree
## 구역마다 물이 있는 자리를 찾아 적음(물 그림의 카메라 자리를 고를 때). 창 없이 돎.
##   godot --headless --path godot --script res://world/dev/water_probe.gd


func _initialize() -> void:
	await process_frame
	var w: Node = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	root.add_child(w)
	await process_frame
	for zid in ["field", "stream", "forest", "coast"]:
		w.build(zid)
		var r: float = w.zone_radius()
		var pts := []
		var step := 1.0
		var x := -r * 1.6
		while x <= r * 1.6:
			var z := -r * 1.6
			while z <= r * 1.6:
				var d: Dictionary = w.water_at(x, z)
				if float(d.get("depth", 0.0)) > 0.02:
					pts.append(Vector3(x, float(d["depth"]), z))
				z += step
			x += step
		var inb := pts.filter(func(p): return w.in_zone(p.x, p.z))
		var c := Vector2.ZERO
		for p in inb:
			c += Vector2(p.x, p.z)
		if not inb.is_empty():
			c /= inb.size()
		var deep := 0.0
		var deep_p := Vector3.ZERO
		for p in inb:
			if p.y > deep:
				deep = p.y
				deep_p = p
		print("ZONE %s r=%.1f water_pts=%d in_board=%d centroid=(%.1f, %.1f) deepest=%.2fm at (%.1f, %.1f) wl=%.2f" % [zid, r, pts.size(), inb.size(), c.x, c.y, deep, deep_p.x, deep_p.z, w.water_level()])
		var shown := 0
		for p in inb:
			if shown < 400 and int(p.x) % 3 == 0 and int(p.z) % 3 == 0:
				print("  pt %.0f %.0f d=%.2f h=%.2f" % [p.x, p.z, p.y, w.height_at(p.x, p.z)])
				shown += 1
	w.queue_free()
	await process_frame
	quit(0)
