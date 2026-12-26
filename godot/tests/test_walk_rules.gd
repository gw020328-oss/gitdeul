extends TestCase
## 걷는 화면의 규칙(G4): 길 위와 탐조대 안, 바라보기(3.5초)와 도감 적기, 쌍안경으로 멀리서, 앉기, 줍기, 화면 오가기.
## 시간을 재는 시험은 step 을 직접 부름. 장치를 세울 때 걷는 화면이 실제 시간으로 돌지 않게 하고(_rig), 잴 자리에 설 때 0 에서 시작함(_calm)

const DT := 1.0 / 30.0


## lag_ms: 장면 사이에 일부러 늦춤(기계가 바쁠 때 흉내. 12월 7일 전체 확인에서 바라보기 시험이 흔들림)
func _rig(lag_ms := 0) -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)  # 시험이 step 을 직접 부름. 장면이 돌기 전에 멈춰 실제 시간이 가만히 선 시간으로 쌓이지 않게
	Game.set_mode(Game.MODE_WALK)
	await frames(1)
	if lag_ms > 0:
		OS.delay_msec(lag_ms)
	await frames(1)
	w.set_process(false)
	w.switch.finish()
	_calm(w)
	return w


## 시간을 재기 전에: 가만히 선 시간과 바라보기 진행을 0 으로
func _calm(w: WalkMode) -> void:
	w.still_t = 0.0
	if w.watch != null:
		w.watch.reset()
	w.obs = 0.0
	w.obs_sp = ""


func _done(w: WalkMode) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()


func _run(w: WalkMode, sec: float) -> void:
	for i in int(sec / DT):
		w.step(DT)


## 이웃이 보이는 때(낮)로 시계를 맞춤
func _daytime(sp_id: String) -> void:
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0


## 대역 이웃 하나를 p 에 세움
func _stand_in(w: WalkMode, sp_id: String, p: Vector2) -> Node3D:
	Game.sim.ensure_here("field", sp_id)
	var s := WalkStandIns.new()
	s.top_level = true
	w.add_child(s)
	return s.add_one(sp_id, p, w.body.ground(p.x, p.y), 0.0)


## from 에 서서 to 를 바라봄. 그 자리에 막 선 것으로 침(가만히 선 시간과 바라보기 진행을 0 으로)
func _look_at(w: WalkMode, from: Vector2, to: Vector2) -> void:
	w.pos = from
	var d := (to - from).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.05
	_calm(w)


## 둘레의 들에서 설 수 있는 자리 하나(가운데에서 r 떨어짐). 바깥으로 막힘 없는 쪽
func _open_spot(w: WalkMode, r: float, other: float) -> Array:
	for i in 64:
		var a := TAU * i / 64.0
		var d := Vector2(cos(a), sin(a))
		var p := d * r
		var q := d * other
		if w.body.ok_spot(p.x, p.y) and w.body.ok_spot(q.x, q.y) and w.world.hide_at(p.x, p.y) == "" and w.world.hide_at(q.x, q.y) == "":
			return [p, q]
	return []


func test_길_위와_탐조대_안() -> bool:
	var w: WalkMode = await _rig()
	# 둘레의 둑길
	var on_road := Vector2.INF
	for i in 400:
		var a := TAU * i / 400.0
		for rr in [16.0, 20.0, 24.0]:
			var p: Vector2 = Vector2(cos(a), sin(a)) * rr
			if w.world.on_path(p.x, p.y) and w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "":
				on_road = p
				break
		if on_road.x != INF:
			break
	ok(on_road.x != INF, "둑길이 있음")
	var seen := []
	Bus.walk_state.connect(func(): seen.append(1))
	w.pos = on_road
	w.step(DT)
	ok(w.on_path, "둑길 위")
	near(float(w.observer().k), 0.6, 1e-9, "길 위에서 알아채는 거리 0.6배")
	ok(seen.size() >= 1, "Bus.walk_state 가 감")
	# 탐조대
	var spots: Array = w.world.hide_spots()
	ok(spots.size() == 2, "탐조대 둘")
	w.pos = spots[0]
	w.step(DT)
	eq(w.hide, "hide", "탐조대 안")
	ok(bool(w.observer().hide), "탐조대 안이면 이웃이 알아채지 않음(observer.hide)")
	near(float(w.observer().k), 1.0, 1e-9, "탐조대 안은 길이 아님")
	# 벽 안 바닥은 다 탐조대 안(world._in_hide_floor). 뒤 문 밖 1.5m면 안이 아님
	w.pos = Vector2(spots[0]) + Vector2(spots[0]).normalized() * 1.5
	w.step(DT)
	eq(w.hide, "", "탐조대 밖")
	_done(w)
	return true


func test_바라보기와_도감_적기() -> bool:
	return await _watch_record(0)


## 기계가 바빠 장면 하나가 0.4초 걸려도 바라보기 시간은 같음
func test_바쁠_때도_바라보기_시간이_같음() -> bool:
	return await _watch_record(400)


## 막대 방식(손가락의 왼손 막대)이어도 바라보기 시간은 같음
func test_막대_방식에서도_바라보기_시간이_같음() -> bool:
	var before: String = Game.settings.walk_mode()
	Game.settings.set_value("controls/walk_mode", Settings.WALK_STICKS)
	var r: bool = await _watch_record(0)
	Game.settings.set_value("controls/walk_mode", before)
	return r


func _watch_record(lag_ms: int) -> bool:
	var w: WalkMode = await _rig(lag_ms)
	_daytime("crane")
	var sp: Array = _open_spot(w, 4.0, 4.0 + 6.0)
	ok(sp.size() == 2, "설 자리가 있음")
	_stand_in(w, "crane", sp[1])
	ok(Game.sim.can_record("field", "crane"), "두루미를 적을 수 있음")
	var rec0 := float(Game.state.rec.crane)
	var money0 := float(Game.state.money)
	var got := []
	Bus.record.connect(func(info): got.append(info))
	# 6m 앞, 가만히 바라봄: 3.5초 전에는 안 적히고 3.5초 넘으면 적힘
	_look_at(w, sp[0], sp[1])
	_run(w, 0.4 + 3.3)
	eq(float(Game.state.rec.crane), rec0, "3.5초 전에는 안 적힘")
	ok(w.obs > 0.8 and w.obs_sp == "crane", "바라보는 중 (%.2f)" % w.obs)
	_run(w, 0.3)
	eq(float(Game.state.rec.crane), rec0 + 1.0, "3.5초 바라보면 도감에 적힘")
	ok(got.size() == 1 and String(got[0].sp) == "crane", "Bus.record 가 감")
	ok(float(Game.state.money) > money0, "적으면 돈이 들어옴")
	_done(w)
	return true


func test_움직이거나_딴곳을_보면_안_적힘() -> bool:
	var w: WalkMode = await _rig()
	_daytime("crane")
	var sp: Array = _open_spot(w, 4.0, 10.0)
	_stand_in(w, "crane", sp[1])
	var rec0 := float(Game.state.rec.crane)
	# 옆을 보면(60도) 안 됨
	_look_at(w, sp[0], sp[1])
	w.yaw += deg_to_rad(60)
	_run(w, 5.0)
	eq(float(Game.state.rec.crane), rec0, "딴곳을 보면 안 적힘")
	# 너무 멀면(쌍안경 없이 7.56m 밖) 안 됨
	_look_at(w, sp[0], sp[1])
	w.pos = Vector2(sp[1]) - (Vector2(sp[1]) - Vector2(sp[0])).normalized() * 8.2
	if w.body.ok_spot(w.pos.x, w.pos.y):
		_run(w, 5.0)
		eq(float(Game.state.rec.crane), rec0, "7.56m 밖이면 쌍안경 없이 안 적힘")
	_done(w)
	return true


func test_쌍안경으로_멀리서() -> bool:
	var w: WalkMode = await _rig()
	_daytime("crane")
	var sp: Array = _open_spot(w, 2.0, 2.0 + 18.0)
	ok(sp.size() == 2, "18m 떨어진 두 자리")
	_stand_in(w, "crane", sp[1])
	var rec0 := float(Game.state.rec.crane)
	_look_at(w, sp[0], sp[1])
	_run(w, 5.0)
	eq(float(Game.state.rec.crane), rec0, "18m 는 맨눈으로 안 적힘")
	var fx := []
	Bus.binoc.connect(func(o): fx.append(o))
	Input.action_press("binoculars")
	var e := InputEventAction.new()
	e.action = "binoculars"
	e.pressed = true
	w._unhandled_input(e)
	Input.action_release("binoculars")
	ok(w.binoc and fx == [true], "F 로 쌍안경을 듦")
	_look_at(w, sp[0], sp[1])
	_run(w, 0.5)
	ok(w.fov < 20.0, "쌍안경 시야로 당겨짐 (%.1f도)" % w.fov)
	_run(w, 3.6)
	eq(float(Game.state.rec.crane), rec0 + 1.0, "쌍안경으로 18m 에서 도감에 적힘 (7.56m x 3.5 = 26.46m 안)")
	# 쌍안경을 든 채 걸으면 0.15배
	Input.action_press("move_forward")
	var p := w.pos
	w.step(DT)
	Input.action_release("move_forward")
	near(w.pos.distance_to(p) / DT, w.cfg.speed * w.cfg.binoc_speed, 0.05, "쌍안경을 들면 아주 느리게 걸음")
	# 끌기도 느려짐
	var y0 := w.yaw
	w.look(Vector2(0.1, 0), true)
	ok(absf(w.yaw - y0) < 0.05, "쌍안경을 들면 둘러보기가 느림")
	w.set_binoc(false)
	_done(w)
	return true


func test_떠_있는_새는_조금_더_멀리() -> bool:
	var w: WalkMode = await _rig()
	_daytime("swan")
	var sp: Array = _open_spot(w, 2.0, 2.0 + 8.6)  # 7.56 < 8.6 < 9.45
	var a := _stand_in(w, "swan", sp[1])
	eq(String(a.get("move")), "floater", "큰고니는 떠 있는 새")
	var rec0 := float(Game.state.rec.swan)
	if Game.sim.can_record("field", "swan"):
		_look_at(w, sp[0], sp[1])
		_run(w, 4.2)
		eq(float(Game.state.rec.swan), rec0 + 1.0, "떠 있는 새는 1.25배(9.45m)까지 바라봄")
	_done(w)
	return true


func test_앉기() -> bool:
	var w: WalkMode = await _rig()
	_run(w, 1.0)
	var eye0 := w.eye_y
	w.set_sit(true)
	ok(w.sit and Game.sim.speed == w.cfg.sit_speed, "앉으면 시간이 빨리 감")
	_run(w, 2.0)
	near(eye0 - w.eye_y, w.cfg.sit_drop, 0.05, "앉으면 눈이 0.59m 내려감")
	w.set_binoc(true)
	ok(not w.sit and Game.sim.speed == 1.0, "쌍안경을 들면 일어섬")
	w.set_sit(true)
	ok(not w.binoc, "앉으면 쌍안경을 내림")
	Input.action_press("move_forward")
	_run(w, 0.2)
	Input.action_release("move_forward")
	ok(not w.sit, "걸으면 일어섬")
	w.set_sit(true)
	Bus.phase.emit("dusk")
	ok(not w.sit, "해 질 녘이면 일어섬")
	_done(w)
	return true


## 걷는 법 안내(12월 10일 회의: 막대가 있는 줄 몰랐음): 판마다 처음 한 번 알림, 걸으면 막대 강조가 꺼짐
func test_처음_들어오면_걷는_법() -> bool:
	var toasts := []
	var cb := func(msg, sub, _k): toasts.append([msg, sub])
	Bus.toast.connect(cb)
	var w: WalkMode = await _rig()
	Game.state.flags.erase("walkGuide")
	w.guide = false
	toasts.clear()
	_run(w, 0.5)
	eq(toasts.filter(func(t): return t[0] == "걷는 법").size(), 1, "처음 한 번 걷는 법 알림")
	ok(w.guide, "막대 자리 강조가 켜짐")
	ok(Num.truthy(Game.state.flags.get("walkGuide")), "판에 봤다고 남김")
	w.touch.mode = Settings.WALK_STICKS
	ok(w.guide_text().contains("밀면") or Game.input_kind != Game.INPUT_TOUCH, "막대 방식의 글")
	Input.action_press("move_forward")
	_run(w, 0.3)
	Input.action_release("move_forward")
	ok(not w.guide, "걸으면 강조가 꺼짐")
	_run(w, 1.0)
	Game.set_mode(Game.MODE_TEND)
	await frames(1)
	Game.set_mode(Game.MODE_WALK)
	await frames(1)
	w.set_process(false)
	w.switch.finish()
	_run(w, 0.5)
	eq(toasts.filter(func(t): return t[0] == "걷는 법").size(), 1, "다시 들어와도 또 뜨지 않음")
	Bus.toast.disconnect(cb)
	_done(w)
	return true


## 숨죽이고 기다리기(12월 10일 회의): 앉으면 이웃이 알아채는 거리와 달아나는 거리가 0.7배. 길 위면 0.6 과 곱해 0.42. 탐조대는 아예 알아채지 않음
func test_숨죽이고_기다리면_덜_알아챔() -> bool:
	var w: WalkMode = await _rig()
	var toasts := []
	var cb := func(msg, _sub, _k): toasts.append(msg)
	Bus.toast.connect(cb)
	w.on_path = false
	w.hide = ""
	near(float(w.observer().k), 1.0, 1e-6, "서 있으면 1")
	w.set_sit(true)
	near(float(w.observer().k), 0.7, 1e-6, "앉으면 0.7")
	ok(toasts.has("숨죽이고 기다려요"), "처음 앉으면 한 번 안내")
	w.on_path = true
	near(float(w.observer().k), 0.6 * 0.7, 1e-6, "길 위에 앉으면 0.42")
	# 이웃 눈으로: 서서 3m 는 알아채는 거리(1.35 땅 = 3.65m) 안, 앉아서 3m 는 밖(3 / 0.7 = 4.29)
	var a := Actor.new()
	a.wary = 1.0
	a.p = Vector2(3.0, 0.0)
	var P: Dictionary = w.observer()
	P.x = 0.0
	P.z = 0.0
	P.k = 1.0
	ok(ActorMove.sight(a, P) < w.cfg.alert, "서 있으면 3m 에서 알아챔")
	P.k = w.cfg.sit_wary
	ok(ActorMove.sight(a, P) > w.cfg.alert, "앉아 있으면 3m 에서 못 알아챔")
	P.hide = true
	ok(ActorMove.sight(a, P) >= 99.0, "탐조대는 아예 못 알아챔(앉기보다 셈)")
	a.free()
	w.on_path = false
	w.set_sit(false)
	w.set_sit(true)
	eq(toasts.count("숨죽이고 기다려요"), 1, "안내는 한 번만")
	# 새 숨는 자리(냇가 water_cam, 바닷가 mud_cam)는 들어올 때 제 안내가 뜸
	for h in ["water_cam", "mud_cam"]:
		ok(WalkMode.HIDE_TIPS.has(h) and UiWalkBar.HIDE_STATUS.has(h), h + " 의 안내와 상태 글")
	Bus.toast.disconnect(cb)
	_done(w)
	return true


func test_줍기() -> bool:
	var w: WalkMode = await _rig()
	var Z: Dictionary = Game.state.z.field
	ok(Z.trash.size() > 0, "폐비닐이 있음")
	var t: Dictionary = Z.trash[0]
	var tp := Vector2(float(t.x), float(t.z)) * Terrain.U
	var money0 := float(Game.state.money)
	w.pos = tp + Vector2(1.6, 0)
	w.step(DT)
	ok(not Num.truthy(t.get("got")), "1.6m 에서는 안 주움")
	w.pos = tp + Vector2(1.1, 0)
	w.step(DT)
	ok(Num.truthy(t.get("got")), "1.2m 안으로 다가가면 주움")
	ok(float(Game.state.money) > money0, "돈이 들어옴")
	# 손가락으로 누르면 손이 닿는 거리(3m) 안이면 주움
	if Z.trash.size() > 1:
		var t2: Dictionary = Z.trash[1]
		var p2 := Vector2(float(t2.x), float(t2.z)) * Terrain.U
		ok(w.watch.pick_at(p2 + Vector2(0.2, 0), p2 + Vector2(2.5, 0), "field", w.cfg.pick * 2.5), "가까이 누르면 주움")
		ok(Num.truthy(t2.get("got")), "주웠음")
	_done(w)
	return true


func test_화면_오가기() -> bool:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	await frames(3)
	var w: WalkMode = main.get_node("Modes/Walk")
	var tend_cam: Camera3D = main.get_node("Modes/Tend/Camera")
	ok(main.get_viewport().get_camera_3d() == tend_cam, "처음은 가꾸는 화면")
	var from := tend_cam.global_position
	var e := InputEventAction.new()
	e.action = "toggle_mode"
	e.pressed = true
	w.switch._unhandled_input(e)
	eq(Game.mode, Game.MODE_WALK, "M 으로 걷는 화면")
	await frames(1)
	ok(not w.settled, "옮기는 중에는 걷지 않음")
	ok(not w.active(), "옮기는 중에는 조작을 받지 않음")
	eq(main.get_viewport().get_camera_3d(), w.switch.cam, "옮기는 카메라가 그림")
	w.switch._process(0.7)
	var mid := w.switch.cam.global_position
	var to := w.cam.global_position
	ok(mid.distance_to(from) > 0.5 and mid.distance_to(to) > 0.5, "반쯤에서는 사이에 있음")
	near(w.switch.tw, 0.5, 0.05, "1.4초의 반")
	w.switch._process(0.71)
	ok(w.settled, "1.4초 뒤 다 옮김")
	eq(main.get_viewport().get_camera_3d(), w.cam, "걷는 카메라가 그림")
	near(w.switch.cam.global_position.distance_to(w.cam.global_position), 0.0, 0.01, "끝 자리는 걷는 카메라")
	# 옮기는 중에 또 누르면 무시
	w.switch.toggle()
	await frames(1)
	w.switch.toggle()
	eq(Game.mode, Game.MODE_TEND, "옮기는 중에는 다시 바꾸지 않음")
	w.switch.finish()
	eq(main.get_viewport().get_camera_3d(), tend_cam, "가꾸는 카메라로 돌아옴")
	Game.set_mode(Game.MODE_TEND)
	return true


func test_단추를_누르면_땅으로_걷지_않음() -> bool:
	var w: WalkMode = await _rig()
	w.set_process(true)
	Game.set_touch_emulation(false)
	Game._set_input_kind(Game.INPUT_TOUCH)
	ok(not w.hud.buttons.visible and not w.switch.button.visible, "개발용 단추는 처음에 꺼져 있음")
	w.set_dev_ui(true)
	await frames(2)
	var b: Button = w.hud._btn.sit
	ok(b.is_visible_in_tree(), "손가락이면 앉기 단추가 보임")
	var c := b.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = c
		e.pressed = pressed
		w.get_viewport().push_input(e, true)
		await frames(1)
	ok(w.touch.ui_at(c) == b, "단추 자리에서 단추를 찾음")
	ok(not w.routing(), "단추 아래 땅으로 걷지 않음")
	ok(w.sit, "단추가 눌려 앉음")
	w.set_sit(false)
	# 땅을 누르면 걸음(같은 길로 넣어 봄)
	var g := w.pos + Vector2(-sin(w.yaw), -cos(w.yaw)) * 6.0
	var sp := w.cam.unproject_position(Vector3(g.x, w.body.ground(g.x, g.y), g.y))
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = sp
		e.pressed = pressed
		w.get_viewport().push_input(e, true)
		await frames(1)
	ok(w.routing() or w.pos.distance_to(g) < 1.0, "땅을 누르면 걸음")
	ok(w.switch.button.visible, "스위치 하나로 왼쪽 위 화면 바꾸기 단추도 켜짐")
	w.set_dev_ui(false)
	ok(not w.hud.buttons.visible and not w.switch.button.visible, "다시 끄면 둘 다 꺼짐")
	ok(w.hud.layer.visible, "쌍안경 테와 막대를 그리는 층은 그대로 켜져 있음")
	Game._set_input_kind(Game.INPUT_PC)
	_done(w)
	return true
