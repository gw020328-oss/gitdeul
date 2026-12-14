extends RefCounted
## 찍기 도구의 나무 위 관찰대 장면(숲). zone_view.gd 로 화면 틀을 맞춘 뒤 낮의 이웃 몇을 판에 세우고,
## 걷는 사람을 관찰대 마루에 세워 판 가운데를 내려다보게 함. args.neighbors: 세울 이웃 id 목록

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var Z: Dictionary = game.state.z["forest"]
	Z.here.clear()
	var cells := {"roedeer": "0,1", "chipmunk": "-1,1", "redsquirrel": "1,0", "hare": "0,-1"}
	for sp in a.get("neighbors", ["roedeer", "chipmunk"]):
		Z.here[sp] = {"cell": cells.get(sp, "0,0")}
		game.state.met[sp] = true
	game.state.tut.done = true
	game.state.clock = game.sim.phase_start(String(a.get("phase", "day"))) + 1
	bus.actors.emit()
	for i in 8:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var world: Node = main.get_node("World")
	var s: Vector2 = world.zone.tree_hide_m()
	w.pos = s
	var d := -s.normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.32
	w.eye_y = w.stand_y() + w.cfg.eye
	w.step(0.0)
	for i in 6:
		await tree.process_frame
	print("나무 위 관찰대 그림: 자리 ", s, " 이름 ", world.hide_at(s.x, s.y), " 눈높이 ", w.eye_y, " 땅 ", w.body.ground(s.x, s.y))
