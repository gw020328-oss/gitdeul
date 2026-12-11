extends RefCounted
## 찍기 도구의 갯벌 카메라 장면(바닷가 세션). zone_view.gd 로 화면 틀과 물때를 맞춘 뒤 게 여럿을 판에 세우고,
## 걷는 사람을 갯벌 카메라 자리에 세워 가장 가까운 게 쪽을 보게 함. args.crabs: 세울 게 id 목록, args.stage: 0 들름, 1 머묾, 2 깃듦

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var Z: Dictionary = game.state.z["coast"]
	Z.here.clear()
	var stage := int(a.get("stage", 1))
	var cells := {"fiddler": "-1,-1", "mudcrab": "0,-2", "sandbubbler": "0,-3", "ghostcrab": "3,-2"}
	for sp in a.get("crabs", ["fiddler", "mudcrab", "sandbubbler"]):
		Z.here[sp] = {"cell": cells.get(sp, "0,-2")}
		game.state.met[sp] = true
		game.state.comfort[sp] = [0, 0, float(game.cfg.comfort.stay), float(game.cfg.comfort.settle)][stage]
	game.state.tut.done = true
	game.state.clock = game.sim.phase_start("day") + 1  # 게는 낮에 나옴
	bus.actors.emit()
	for i in 8:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var cam: MudCam = main.get_node("World").find_child("MudCam", true, false)
	var root: ActorsRoot = main.get_node("Actors")
	var best := Vector2.INF
	for sp in Z.here:
		for ac: Actor in root.of_species(sp):
			if best == Vector2.INF or ac.p.distance_to(cam.spot) < best.distance_to(cam.spot):
				best = ac.p
	w.pos = cam.spot
	var d := (best - cam.spot).normalized() if best != Vector2.INF else -cam.spot.normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.12
	w.eye_y = w.body.ground(cam.spot.x, cam.spot.y) + w.cfg.eye
	w.step(0.0)
	for i in 6:
		await tree.process_frame
	var states := []
	for sp in Z.here:
		for ac: Actor in root.of_species(sp):
			states.append("%s %s %s %.1fm" % [sp, ac.state, "숨음" if ac.gone else "나옴", ac.p.distance_to(cam.spot)])
	print("갯벌 카메라 그림: 게 ", states, " 따라감 ", cam.target)
