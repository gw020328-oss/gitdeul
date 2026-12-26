extends RefCounted
## 장면 차림(tools/shots/sets.json 의 stream_watch_*): 봄 냇가의 수중 카메라 창과 물속 흔적.
## args.view = "cam" 이면 첫 수중 카메라 자리에 서서 물속 창을 띄움. "traces" 이면 둑에서 흔적(산란탑, 무리)을 내려다봄

## 여울 칸 -1,0 에 어름치(깃듦), 피라미(머묾), 은어(들름). 깊은 물 칸 0,0 에 쏘가리(머묾)
const FISH := {"eoreumchi": ["-1,0", 3], "pirami": ["-1,0", 2], "ayu": ["-1,0", 1], "ssogari": ["0,0", 2]}


func shot_setup(main: Node, scene: Dictionary) -> void:
	var tree := main.get_tree()
	var Z: Dictionary = Game.state.z.stream
	for sp in FISH:
		Z.here[sp] = {"cell": FISH[sp][0]}
		Game.state.met[sp] = true
		Game.state.comfort[sp] = [0.0, 0.0, float(Game.cfg.comfort.stay), float(Game.cfg.comfort.settle)][int(FISH[sp][1])]
	Game.state.tut.done = true
	# 물고기는 낮에 나옴(dayPart day). 그림의 빛(time day)과 별개로 게임 시계도 낮으로
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	Game.sim.reset_phase()
	Bus.actors.emit()
	for i in 6:
		await tree.process_frame
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var world: Node = main.get_node("World")
	var cam: StreamCam = world.find_child("StreamCam", true, false)
	var tr: StreamTraces = world.find_child("StreamTraces", true, false)
	if cam == null or tr == null:
		push_warning("수중 카메라나 흔적이 없음")
		return
	tr.refresh()
	var view := str(scene.get("args", {}).get("view", "cam"))
	var c: Dictionary = cam.cams[0]
	if view == "cam":
		w._told["water_cam"] = true  # 안내 쪽지는 따로 시험함. 그림에서는 창을 가리지 않게
		var st: Vector2 = c.stand * Terrain.U
		w.pos = st
		var lk: Vector2 = c.water * Terrain.U - st
		w.yaw = atan2(-lk.x, -lk.y)
		w.pitch = -0.35
	else:
		var at: Vector2 = tr.spot("eoreumchi", "-1,0") * Terrain.U
		var n: Vector2 = c.normal
		var p := w.body.nearest_ok(at + n * 2.2 + Vector2(n.y, -n.x) * 0.6)
		w.pos = p
		var d := at - p
		w.yaw = atan2(-d.x, -d.y)
		w.pitch = -0.62
	w.eye_y = w.body.ground(w.pos.x, w.pos.y) + w.cfg.eye
	w.still_t = 2.0
	w.step(0.0)
