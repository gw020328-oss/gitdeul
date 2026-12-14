extends RefCounted
## 수달이 보이는가(민영의 1.0.6 피드백 "수달이 안보여"). 냇가에 수달을 두고(흔적으로 만난 뒤), 해 질 녘으로 맞춤.
## args.view: "tend" 가꾸는 화면, "walk" 걷는 화면(수달 쪽을 봄). OTTER| 줄로 자리, 높이, 크기를 적음


func shot_setup(main: Node, scene: Dictionary) -> void:
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var a: Dictionary = scene.get("args", {})
	game.new_game()
	game.state.z.stream.open = true
	game.sim.set_zone("stream")
	await tree.process_frame
	var Z: Dictionary = game.state.z.stream
	var cell := ""
	for k in Z.tiles:
		if Z.tiles[k] == "bankwood":
			cell = k
			break
	Z.here["otter"] = {"cell": cell, "days": 3}
	game.state.rec["otter"] = int(a.get("rec", 1))
	game.state.seen["otter"] = true
	game.state.clock = game.sim.phase_start(str(a.get("phase", "dusk"))) + 5.0
	game.set_mode(scene.get("mode", "tend"))
	await tree.process_frame
	var actors: Node = main.find_child("Actors", true, false)
	if actors != null:
		actors.sync("shot")
		for i in 3:
			await tree.process_frame
		_log("OTTER|count %d mode %s board %s" % [actors.of_species("otter").size(), scene.get("mode"), actors.board_zone])
		for o in actors.of_species("otter"):
			var land_y: float = o.land.sample(o.p.x, o.p.y)
			_log("OTTER|cell %s home %s p %s y %.3f land %.3f water %s size %.3f visible %s gone %s state %s phase %s vis %s here %s" % [o.cell, o.home, o.p, o.position.y, land_y, o.land.is_water(o.p.x, o.p.y, 0.03 * Terrain.U), o.size, o.visible, o.gone, o.state, game.sim.phase().id, game.sim.visible("stream", "otter"), _here(game)])
	else:
		_log("OTTER|no Actors node")
	for i in 4:
		await tree.process_frame


static func _log(t: String) -> void:
	var f := FileAccess.open("user://otter_shot.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://otter_shot.log") else FileAccess.WRITE)
	f.seek_end()
	f.store_line(t)


static func _here(game: Node) -> String:
	return str(game.state.z.stream.here.keys())
