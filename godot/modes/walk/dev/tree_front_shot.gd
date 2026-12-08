extends RefCounted
## 나무 무리 앞에 선 걷는 화면 그림의 장면 차림(G4, 12월 8일 폰 시험: 막대로 4초 밀었더니 침엽수 덤불 속으로 들어가 화면이 원뿔과 눈으로 가득 참).
## 찍기 도구(tools/shots/run.py)의 sets.json 장면이 "setup"으로 부름. 화면 틀은 zone_view.gd(G8) 그대로 차림.
## 구역 판에서 키 큰 나무가 가장 많이 모인 무리를 골라, 무리 가운데에서 4m 떨어진 설 수 있는 자리에서 무리 가운데를 보고
## 막대(stick) 또는 누른 곳으로 걷기(tap)로 무리 가운데를 향해 4초 걸음. 걷는 몸이 막는 그대로 멈춘 자리에서 찍음.
## args: zone_view.gd 의 것 그대로 + walk(stick, tap), pitch(라디안, 기본 -0.05), sec(걷는 초, 기본 4)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const DT := 1.0 / 30.0


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.body.leaves.rebuild()
	var c := _clump(w)
	if c.x == INF:
		push_warning("나무 무리를 못 찾음")
		return
	var from := Vector2.INF
	for i in 24:
		var ang := TAU * i / 24.0
		var p := w.body.nearest_ok(c + Vector2(cos(ang), sin(ang)) * 4.0)
		if p.x != INF and p.distance_to(c) > 3.0 and p.distance_to(c) < 5.0 and w.world.hide_at(p.x, p.y) == "":
			from = p
			break
	if from.x == INF:
		push_warning("무리 앞에 설 자리를 못 찾음")
		return
	w.stop_route()
	w.pos = from
	var d := (c - from).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = float(a.get("pitch", -0.05))
	w.eye_y = w.body.ground(from.x, from.y) + w.cfg.eye
	w.step(0.0)
	var was := w.is_processing()
	w.set_process(false)
	var tap := str(a.get("walk", "stick")) == "tap"
	if tap:
		w.walk_to(c, false)
	else:
		w.touch.stick_on = true
		w.touch.stick = Vector2(0.0, -1.0)
	for i in int(float(a.get("sec", 4.0)) / DT):
		w.step(DT)
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	w.stop_route()
	w.pitch = float(a.get("pitch", -0.05))
	for i in 20:
		w.step(DT)  # 흔들림이 가라앉게
	w.set_process(was)
	print("tree_front_shot: 무리 %s, 처음 %s, 멈춘 자리 %s (%s)" % [c, from, w.pos, "누른 곳" if tap else "막대"])
	for i in 4:
		await tree.process_frame


## 판 안에서 키 큰 나무(잎 막힘)가 반지름 2m 안에 가장 많이 모인 곳의 가운데
func _clump(w: WalkMode) -> Vector2:
	var pts: Array[Vector2] = []
	var fr: float = w.world.field_radius() - 2.0
	for k in w.body.leaves.grid:
		for s: Vector3 in w.body.leaves.grid[k]:
			var p := Vector2(s.x, s.y)
			if p.length() < fr:
				pts.append(p)
	var best := Vector2.INF
	var most := 0
	for p in pts:
		var sum := Vector2.ZERO
		var n := 0
		for q in pts:
			if q.distance_to(p) < 2.0:
				sum += q
				n += 1
		if n > most:
			most = n
			best = sum / n
	return best
