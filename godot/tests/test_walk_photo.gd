extends TestCase
## 걷는 화면과 사진기(G10)가 만나는 곳(G4, 12월 7일).
## 사진기를 든 동안 화면을 눌러도 걷거나 줍지 않음(셔터와 렌즈 칩을 누르다 몸이 걸어가지 않게).
## 방 안(Bus.room)에서는 사진기를 들지 않음.
## 망원 렌즈(배율 2 이상)로 사진기를 들면 쌍안경처럼 멀리 있는 이웃을 바라봄(웹 판 walk.js: binK > .8 || camK > .8 && zoom >= 2).

const DT := 1.0 / 30.0


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)  # 시험이 step 을 직접 부름. 장면이 돌기 전에 멈춤(바쁠 때 실제 시간이 쌓이지 않게)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.set_process(false)
	w.switch.finish()
	w.still_t = 0.0
	w.watch.reset()
	w.cam_ready = true
	return w


func _done(w: WalkMode) -> void:
	w.set_cam(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(sec / DT):
		w.step(DT)


func _touch(w: WalkMode, at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = at
		e.pressed = pressed
		w.get_viewport().push_input(e, true)
		await frames(1)


func test_사진기를_든_동안_눌러도_걷지_않음() -> bool:
	var w: WalkMode = await _rig()
	w.set_process(true)
	Game.set_touch_emulation(false)
	Game._set_input_kind(Game.INPUT_TOUCH)
	w.set_cam(true)
	ok(w.cam_on, "사진기를 듦")
	await frames(2)
	var p0 := w.pos
	var g := w.pos + Vector2(-sin(w.yaw), -cos(w.yaw)) * 6.0
	var sp := w.cam.unproject_position(Vector3(g.x, w.body.ground(g.x, g.y), g.y))
	if w.touch.ui_at(sp) != null:
		sp.y += 40.0  # 단추가 있으면 그 아래 땅
	w.tap_at(sp, false)
	ok(not w.routing(), "사진기를 든 채 tap_at 은 걷지 않음")
	await _touch(w, sp)
	await frames(3)
	ok(not w.routing(), "사진기를 든 채 땅을 눌러도 걷지 않음")
	ok(w.pos.distance_to(p0) < 0.05, "몸이 그 자리에 있음 (%.2fm)" % w.pos.distance_to(p0))
	w.set_cam(false)
	await frames(2)
	sp = w.cam.unproject_position(Vector3(g.x, w.body.ground(g.x, g.y), g.y))
	await _touch(w, sp)
	ok(w.routing() or w.pos.distance_to(g) < 1.0, "사진기를 내리면 땅을 눌러 걸음")
	w.stop_route()
	Game._set_input_kind(Game.INPUT_PC)
	_done(w)
	return true


func test_망원으로_든_사진기는_쌍안경처럼_멀리_바라봄() -> bool:
	var w: WalkMode = await _rig()
	var parts: Array = Game.content.sp["crane"].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	var pair := []
	for i in 64:
		var d := Vector2.from_angle(TAU * i / 64.0)
		var p := d * 2.0
		var q := d * 20.0
		if w.body.ok_spot(p.x, p.y) and w.body.ok_spot(q.x, q.y) and w.world.hide_at(p.x, p.y) == "" and w.world.hide_at(q.x, q.y) == "":
			pair = [p, q]
			break
	ok(pair.size() == 2, "18m 떨어진 두 자리")
	if pair.size() != 2:
		_done(w)
		return true
	Game.sim.ensure_here("field", "crane")
	var si := WalkStandIns.new()
	si.top_level = true
	w.add_child(si)
	si.add_one("crane", pair[1], w.body.ground(pair[1].x, pair[1].y), 0.0)
	var face := func() -> void:
		w.pos = pair[0]
		var d: Vector2 = (pair[1] - pair[0]).normalized()
		w.yaw = atan2(-d.x, -d.y)
		w.pitch = -0.05
	# 기본 렌즈: 사진기를 들어도 맨눈과 같음
	var rec0 := float(Game.state.rec.crane)
	ok(not PhotoLens.is_tele(), "처음 렌즈는 망원이 아님")
	w.set_cam(true)
	face.call()
	_run(w, 5.0)
	ok(w.cam_k > 0.8, "사진기를 다 듦 (%.2f)" % w.cam_k)
	near(w.watch_binoc(), 0.0, 1e-6, "기본 렌즈는 쌍안경처럼 세지 않음")
	eq(float(Game.state.rec.crane), rec0, "기본 렌즈로는 18m 이웃이 안 적힘")
	# 망원 렌즈를 끼움
	(PhotoAlbum.p().lens as Array).append("tele")
	ok(PhotoLens.use("tele"), "망원 렌즈를 끼움")
	ok(PhotoLens.is_tele(), "망원 렌즈")
	face.call()
	_run(w, 0.2)
	near(w.watch_binoc(), 1.0, 1e-6, "망원으로 든 사진기는 쌍안경처럼 셈")
	_run(w, 3.6)
	eq(float(Game.state.rec.crane), rec0 + 1.0, "망원 사진기로 18m 에서 도감에 적힘")
	# 사진기를 내리면 바로 맨눈
	w.set_cam(false)
	_run(w, 0.5)
	ok(w.cam_k < 0.8, "사진기를 내림 (%.2f)" % w.cam_k)
	near(w.watch_binoc(), w.bin_k, 1e-6, "내리면 쌍안경 값만 씀")
	_done(w)
	return true


func test_방_안에서는_사진기를_들지_않음() -> bool:
	var w: WalkMode = await _rig()
	w.set_cam(true)
	ok(w.cam_on, "밖에서는 사진기를 듦")
	Bus.room.emit(true)
	ok(not w.cam_on, "방에 들어가면 사진기를 내림")
	w.set_cam(true)
	ok(not w.cam_on, "방 안에서는 set_cam 으로 들지 않음")
	var e := InputEventAction.new()
	e.action = "camera"
	e.pressed = true
	Input.action_press("camera")
	w._unhandled_input(e)
	Input.action_release("camera")
	ok(not w.cam_on, "방 안에서는 V 로 들지 않음")
	Bus.room.emit(false)
	w.set_cam(true)
	ok(w.cam_on, "방에서 나오면 다시 듦")
	_done(w)
	return true
