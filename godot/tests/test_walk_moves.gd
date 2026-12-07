extends TestCase
## 걷기(G4): 가짜 키, 가짜 손가락(누른 곳으로 걷기, 막대)으로 판 가운데에서 둘레 끝까지. 막힘(깊은 물, 집, 나무 줄기, 둘레의 끝).

const DT := 1.0 / 30.0

var _mode0 := ""  # 시험 앞의 걷는 방식(기기 설정 user://settings.cfg). 끝날 때 되돌림


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	_mode0 = Game.settings.walk_mode()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)  # 시험이 step 을 직접 부름
	w.nav.build_all()
	return w


func _done(w: WalkMode) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	Game.settings.set_value("controls/walk_mode", _mode0 if _mode0 != "" else Settings.WALK_TAP)  # 막대로 바꾼 시험도 앞의 방식으로 되돌림
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()


func _run(w: WalkMode, sec: float) -> void:
	for i in int(sec / DT):
		w.step(DT)


## 가운데에서 둘레 끝까지 곧장 걸을 수 있는 쪽(막힘 없는 쪽)
func _clear_dir(w: WalkMode) -> Vector2:
	var r: float = w.world.field_radius() - 0.4
	for i in 32:
		var a := TAU * i / 32.0
		var d := Vector2(cos(a), sin(a))
		if w.nav.line_open(Vector2.ZERO, d * r):
			return d
	return Vector2.ZERO


func _face(w: WalkMode, d: Vector2) -> void:
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.04


func test_키로_둘레_끝까지() -> bool:
	var w: WalkMode = await _rig()
	var d := _clear_dir(w)
	ok(d != Vector2.ZERO, "막힘 없는 쪽이 있음")
	w.pos = Vector2.ZERO
	_face(w, d)
	ok(w.active(), "걷는 조작을 받음")
	var fr: float = w.world.field_radius()
	Input.action_press("move_forward")
	var speeds: Array[float] = []
	var last := w.pos
	for i in int(30.0 / DT):
		w.step(DT)
		speeds.append(w.pos.distance_to(last) / DT)
		last = w.pos
	Input.action_release("move_forward")
	var r := w.pos.length()
	ok(r > fr - 1.0 and r < fr, "둘레 끝까지 감 (%.2fm, 끝 %.2fm)" % [r, fr])
	near(speeds[5], w.cfg.speed, 0.15, "판 위 걷는 빠르기 2.16 m/s")
	ok(speeds[speeds.size() - 1] < 0.05, "끝에서 멈춤")
	# 끝에 가까울수록 느려짐: 끝 1m 안쪽의 빠르기가 처음의 절반 아래
	var slow := 99.0
	var p := Vector2.ZERO
	w.pos = d * (fr - 0.9)
	p = w.pos
	Input.action_press("move_forward")
	w.step(DT)
	Input.action_release("move_forward")
	slow = w.pos.distance_to(p) / DT
	ok(slow < w.cfg.speed * 0.5, "끝 가까이에서 느려짐 (%.2f m/s)" % slow)
	# 뛰기
	w.pos = Vector2.ZERO
	Input.action_press("move_forward")
	Input.action_press("run")
	w.step(DT)
	p = w.pos
	w.step(DT)
	Input.action_release("run")
	Input.action_release("move_forward")
	near(w.pos.distance_to(p) / DT, w.cfg.run, 0.3, "뛰기 4.59 m/s")
	ok(w.observer().fast, "뛰면 observer 의 fast")
	_done(w)
	return true


func _touch(w: WalkMode, idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	w.touch.feed(e)


func _drag(w: WalkMode, idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	w.touch.feed(e)


func test_누른_곳으로_걸어_둘레_끝까지() -> bool:
	var w: WalkMode = await _rig()
	Game.settings.set_value("controls/walk_mode", Settings.WALK_TAP)
	var d := _clear_dir(w)
	w.pos = Vector2.ZERO
	_face(w, d)
	w.step(DT)
	var fr: float = w.world.field_radius()
	var goal := d * (fr + 1.0)  # 끝 너머를 누름: 가까운 설 수 있는 자리에서 멈춰야 함
	var gy: float = w.body.ground(goal.x, goal.y)
	var sp := w.cam.unproject_position(Vector3(goal.x, gy, goal.y))
	ok(not w.cam.is_position_behind(Vector3(goal.x, gy, goal.y)), "누를 땅이 앞에 보임")
	_touch(w, 0, sp, true)
	_touch(w, 0, sp, false)
	ok(w.routing(), "누르면 걷기 시작")
	ok(not w.route_run, "한 번 누르면 걷기")
	_run(w, 25.0)
	var r := w.pos.length()
	ok(not w.routing(), "다다르면 멈춤")
	ok(r > fr - 1.5 and r < fr, "둘레 끝까지 감 (%.2fm)" % r)
	# 두 번 누르면 뜀
	w.pos = Vector2.ZERO
	_face(w, d)
	w.step(DT)
	var g2 := d * 10.0
	var s2 := w.cam.unproject_position(Vector3(g2.x, w.body.ground(g2.x, g2.y), g2.y))
	_touch(w, 0, s2, true)
	_touch(w, 0, s2, false)
	_touch(w, 0, s2, true)
	_touch(w, 0, s2, false)
	ok(w.route_run, "두 번 누르면 뜀")
	w.step(DT)
	ok(w.observer().fast, "뛰는 중")
	# 끌면 둘러보기
	var yaw0 := w.yaw
	var vh := w.touch._vh()
	var st := vh * 0.02
	_touch(w, 1, Vector2(vh * 0.5, vh * 0.4), true)
	for i in 10:
		_drag(w, 1, Vector2(vh * 0.5 + st * (i + 1), vh * 0.4), Vector2(st, 0))
	_touch(w, 1, Vector2(vh * 0.5 + st * 10, vh * 0.4), false)
	ok(absf(angle_difference(yaw0, w.yaw)) > 0.2, "끌면 둘러봄")
	_done(w)
	return true


func test_막대로_둘레_끝까지() -> bool:
	var w: WalkMode = await _rig()
	Game.settings.set_value("controls/walk_mode", Settings.WALK_STICKS)
	eq(w.touch.mode, Settings.WALK_STICKS, "설정을 바꾸면 막대 방식")
	var d := _clear_dir(w)
	w.pos = Vector2.ZERO
	_face(w, d)
	var fr: float = w.world.field_radius()
	var vh := w.touch._vh()
	var R := WalkTouch.STICK_R * vh
	var o := Vector2(w.touch._vw() * 0.17, vh * 0.7)
	_touch(w, 0, o, true)
	ok(w.touch.stick_on, "왼쪽 반에 대면 막대가 생김")
	_drag(w, 0, o + Vector2(0, -R * 0.8), Vector2(0, -R * 0.8))
	ok(w.touch.stick.y < -0.6 and not w.touch.stick_run, "앞으로 밂")
	# 오른손으로 함께 둘러보기
	var yaw0 := w.yaw
	var rx := w.touch._vw() * 0.8
	_touch(w, 1, Vector2(rx, vh * 0.4), true)
	_drag(w, 1, Vector2(rx + 40, vh * 0.4), Vector2(40, 0))
	ok(absf(angle_difference(yaw0, w.yaw)) > 0.01, "오른손으로 끌면 둘러봄")
	_drag(w, 1, Vector2(rx, vh * 0.4), Vector2(-40, 0))
	_touch(w, 1, Vector2(rx, vh * 0.4), false)
	near(w.yaw, yaw0, 1e-6, "오른손으로 끌었다 되돌리면 제자리")
	ok(w.touch.stick_on, "오른손을 떼도 막대는 그대로")
	_run(w, 30.0)
	var r := w.pos.length()
	ok(r > fr - 1.0 and r < fr, "막대로 둘레 끝까지 감 (%.2fm)" % r)
	_touch(w, 0, o + Vector2(0, -R * 0.8), false)
	ok(not w.touch.stick_on and w.touch.stick == Vector2.ZERO, "떼면 막대가 사라지고 멈춤")
	# 끝까지 밀면 뜀
	w.pos = Vector2.ZERO
	_touch(w, 0, o, true)
	_drag(w, 0, o + Vector2(0, -R * 1.2), Vector2(0, -R * 1.2))
	ok(w.touch.stick_run, "막대를 끝까지 밀면 뜀")
	var p := w.pos
	w.step(DT)
	ok(w.pos.distance_to(p) / DT > w.cfg.speed * 1.5, "뛰는 빠르기")
	_touch(w, 0, o, false)
	_done(w)
	return true


## 땅의 한 자리를 향해 키로 걸어 붙음
func _push_toward(w: WalkMode, from: Vector2, to: Vector2, sec: float) -> float:
	w.pos = from
	_face(w, (to - from).normalized())
	Input.action_press("move_forward")
	var closest := 1e9
	for i in int(sec / DT):
		w.step(DT)
		closest = minf(closest, w.pos.distance_to(to))
		_face(w, (to - w.pos).normalized())
	Input.action_release("move_forward")
	return closest


func test_막힘() -> bool:
	var w: WalkMode = await _rig()
	var U := Terrain.U
	# 집 (3,-3)
	var house := WorldHex.center_k("3,-3") * U
	var solid := Vector3.ZERO
	for s: Vector3 in w.world.solids_near(house.x, house.y):
		if s.z > solid.z:
			solid = s
	ok(solid.z > 1.0, "집은 걸어서 못 지나가는 것")
	var c := _push_toward(w, house + Vector2(5, 0), Vector2(solid.x, solid.y), 6.0)
	ok(c >= solid.z + w.cfg.body - 0.02, "집에 막힘 (가장 가까이 %.2fm, 막힘 %.2fm)" % [c, solid.z + w.cfg.body])
	# 나무 줄기 (숲 칸 -3,1)
	var wood := WorldHex.center_k("-3,1") * U
	var trunk := Vector3.ZERO
	var best := 1e9
	for s: Vector3 in w.world.solids_near(wood.x, wood.y):
		var dd := Vector2(s.x, s.y).distance_to(wood)
		if dd < best:
			best = dd
			trunk = s
	ok(trunk.z > 0.0, "숲에 나무 줄기가 있음")
	var t0 := Vector2(trunk.x, trunk.y)
	var dir := Vector2(1, 0)
	for i in 16:
		var a := TAU * i / 16.0
		var q := t0 + Vector2(cos(a), sin(a)) * 2.0
		if w.body.ok_spot(q.x, q.y):
			dir = Vector2(cos(a), sin(a))
			break
	c = _push_toward(w, t0 + dir * 2.0, t0, 3.0)
	ok(c >= trunk.z + w.cfg.body - 0.02, "나무 줄기에 막힘 (%.2fm)" % c)
	# 깊은 물: 가운데 칸을 못으로 바꿈
	Game.state.z.field.tiles["0,0"] = "water"
	w.world.update_cells(PackedStringArray(["0,0"]))
	w.nav.reset()
	w.nav.build_all()
	ok(not w.body.can_stand(0.0, 0.0), "못 가운데는 설 수 없음")
	c = _push_toward(w, Vector2(5.5, 0.0), Vector2.ZERO, 6.0)
	ok(w.body.can_stand(w.pos.x, w.pos.y), "깊은 물에 들어가지 않음 (가장 가까이 %.2fm)" % c)
	ok(c > 0.8, "못 가에서 멈춤")
	# 못 가운데를 누르면 가까운 물가에서 멈춤
	w.pos = Vector2(5.5, 0.0)
	ok(w.walk_to(Vector2.ZERO), "막힌 곳을 눌러도 걸어감")
	ok(w.body.ok_spot(w.route_goal.x, w.route_goal.y), "가려는 곳은 설 수 있는 물가")
	ok(w.route_goal.length() < 4.0, "누른 곳에 가까움 (%.2fm)" % w.route_goal.length())
	_run(w, 6.0)
	ok(w.pos.distance_to(w.route_goal) < 0.3 or not w.routing(), "물가에 다다름")
	# 못 건너편을 누르면 돌아감
	var far_side := Vector2(-5.5, 0.0)
	if w.body.ok_spot(far_side.x, far_side.y):
		w.pos = Vector2(5.5, 0.0)
		w.walk_to(far_side)
		ok(w.route.size() >= 2, "못을 돌아가는 길 (%d마디)" % w.route.size())
		_run(w, 15.0)
		ok(w.pos.distance_to(far_side) < 0.4, "건너편에 다다름 (%.2fm)" % w.pos.distance_to(far_side))
	_done(w)
	return true
