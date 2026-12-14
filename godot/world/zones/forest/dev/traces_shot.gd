extends RefCounted
## 찍기 도구의 숲 흔적 장면. zone_view.gd 로 화면 틀을 맞춘 뒤 args.traces 의 이웃을 그 칸에 깃든 단계(args.stage)로 두고,
## 걷는 사람을 args.target 의 흔적에서 args.dist m 떨어진 곳에 세워 내려다보게 함. 이웃은 숨겨 흔적만 보이게 함(밤 이웃이 낮에 안 보이듯)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"


func shot_setup(main: Node, scene: Dictionary) -> void:
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var Z: Dictionary = game.state.z["forest"]
	Z.here.clear()
	var stage := int(a.get("stage", 3))
	var world: Node = main.get_node("World")
	# 이웃마다 활엽 칸 하나씩(물 칸에 겹치지 않게): args.near 에 가까운 칸부터
	var near := WorldHex.center_k(String(a.get("near", "0,1")))
	var cells: Array = []
	for k in world.terrain.tiles:
		if String(world.terrain.tiles[k]) == "broadleaf":
			cells.append(k)
	cells.sort_custom(func(x, y): return WorldHex.center_k(x).distance_to(near) < WorldHex.center_k(y).distance_to(near))
	var traces := {}
	var idx := 0
	for sp in a.get("traces", ["hare"]):
		traces[sp] = cells[idx] if idx < cells.size() else "0,0"
		idx += 1
	for sp in traces:
		Z.here[sp] = {"cell": traces[sp]}
		game.state.met[sp] = true
		game.state.comfort[sp] = [0, 0, float(game.cfg.comfort.stay), float(game.cfg.comfort.settle) + 1.0][stage]
	game.state.tut.done = true
	game.state.clock = game.sim.phase_start(String(a.get("phase", "day"))) + 1
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.visible = false
	var tr: ForestTraces = world.zone.traces
	tr.refresh()
	for i in 4:
		await tree.process_frame
	var target := String(a.get("target", traces.keys()[0]))
	print("숲 흔적 칸: ", traces)
	var at: Vector2 = tr.marks[target].node.get_meta("at")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	# 마른땅이고 설 수 있는 자리 가운데 ang 에 가장 가까운 쪽
	var ang := deg_to_rad(float(a.get("ang", 200.0)))
	var p := at + Vector2(cos(ang), sin(ang)) * float(a.get("dist", 1.8))
	for k in 24:
		var aa := ang + (k / 2 + 1) * 0.26 * (1.0 if k % 2 == 0 else -1.0) if k > 0 else ang
		var q := at + Vector2(cos(aa), sin(aa)) * float(a.get("dist", 1.8))
		if w.body.ok_spot(q.x, q.y) and w.body.depth(q.x, q.y) < -0.05:
			p = q
			break
	w.pos = p
	var d := (at - p).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.eye_y = w.stand_y() + w.cfg.eye
	# 흔적이 화면 가운데보다 조금 위에 오게 내려다봄
	var gy: float = world.height_at(at.x, at.y)
	w.pitch = -atan2(w.eye_y - gy, p.distance_to(at)) + float(a.get("pitch", 0.12))
	w.step(0.0)
	for i in 6:
		await tree.process_frame
	var kinds := []
	for sp in tr.marks:
		kinds.append("%s %s %.1fm" % [sp, tr.marks[sp].node.get_meta("kind"), (tr.marks[sp].node.get_meta("at") as Vector2).distance_to(p)])
	print("숲 흔적 그림: ", kinds)
