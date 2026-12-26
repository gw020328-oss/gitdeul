extends TestCase
## 3인칭 걷기(GD-0 walk-ctl, walk_third.gd, walk_avatar.gd). 기본은 3인칭 중간 시점이고 기기 설정으로 1인칭.
## 막대와 키를 민 쪽이 화면에서 보이는 쪽, 모형이 걷는 쪽으로 부드럽게 돎, 서기/걷기/뛰기/앉기가 모형에서 갈림,
## 끌면 카메라가 사람 둘레를 돌고, 걸어도 카메라는 많이 어긋날 때만 천천히 돎, 쌍안경과 사진기는 0.3초 안팎에 1인칭으로,
## 바라보기와 도감 적기는 1인칭 때와 같은 값. 화면 없이 돎.

const DT := 1.0 / 30.0
const MOVES := ["move_forward", "move_back", "move_left", "move_right", "turn_left", "turn_right", "run"]


func _release() -> void:
	for a in MOVES:
		Input.action_release(a)


func _rig() -> WalkMode:
	_release()
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.set_process(false)
	w.switch.finish()
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	w.nav.build_all()
	return w


func _done(w: WalkMode) -> void:
	_release()
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	w.set_binoc(false)
	w.set_cam(false)
	w.set_sit(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


func _eye(w: WalkMode) -> Vector3:
	return Vector3(w.pos.x, w.eye_y, w.pos.y)


func _chest(w: WalkMode) -> Vector3:
	return Vector3(w.pos.x, w.stand_y() + 0.9, w.pos.y)


## 둘레 r 안이 모두 설 수 있고 곧장 걸을 수 있는 자리. 가운데에서 가까운 것부터
func _open_spot(w: WalkMode, r: float) -> Vector2:
	for ring in range(0, 24):
		for i in maxi(1, ring * 6):
			var a := TAU * i / maxf(1.0, ring * 6.0)
			var p := Vector2(cos(a), sin(a)) * ring * 1.0
			if not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "":
				continue
			var good := true
			for j in 8:
				var b := TAU * j / 8.0
				var q := p + Vector2(cos(b), sin(b)) * r
				if not w.body.ok_spot(q.x, q.y) or not w.nav.line_open(p, q):
					good = false
					break
			if good:
				return p
	return Vector2(INF, INF)


## 자리에 서서 yaw 쪽을 봄. 그 자리에 막 선 것으로
func _stand(w: WalkMode, p: Vector2, yaw: float) -> void:
	w.stop_route()
	w.pos = p
	w.yaw = yaw
	w.pitch = -0.04
	w.third_rig.reset()
	_run(w, 0.5)


func _stick(w: WalkMode, v: Vector2, run := false) -> void:
	w.touch.stick_on = v != Vector2.ZERO
	w.touch.stick = v
	w.touch.stick_run = run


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


## 카메라 basis 의 내려다보는 각(라디안)
func _down(w: WalkMode) -> float:
	var f := -w.cam.transform.basis.z
	return -asin(clampf(f.y, -1.0, 1.0))


# ---------------------------------------------------------------- 시점

func test_기본은_3인칭_중간_시점() -> bool:
	var w: WalkMode = await _rig()
	eq(w.third, "mid", "처음에는 3인칭 중간 시점")
	ok(not WalkMode.first_person(), "기기 설정 1인칭으로 걷기는 꺼짐")
	var p := _open_spot(w, 9.0)
	ok(p.x != INF, "트인 자리가 있음")
	_stand(w, p, 0.7)
	var c := w.cam.transform.origin
	var f := Vector2(-sin(w.yaw), -cos(w.yaw))
	ok((Vector2(c.x, c.z) - w.pos).dot(f) < -4.0, "카메라가 사람 뒤")
	near(c.distance_to(WalkThird.aim_point(WalkThird.VIEWS.mid, w.pos, w.stand_y(), w.yaw)), 8.0, 0.05, "겨눔점에서 8m")
	near(rad_to_deg(_down(w)), 30.0, 1.0, "30도 내려다봄")
	ok(w.third_rig.avatar != null and w.third_rig.avatar.visible, "사람 모형이 보임")
	ok(not w.cam.is_position_behind(_chest(w)), "사람이 카메라 앞")
	near(w.cam.fov, 42.0, 0.01, "중간 시점의 시야")
	_done(w)
	return true


func test_1인칭으로_걷기_설정() -> bool:
	var w: WalkMode = await _rig()
	var got := []
	var cb := func(k, v): got.append([k, v])
	Bus.settings_changed.connect(cb)
	w.set_first_person(true)
	Bus.settings_changed.disconnect(cb)
	eq(got, [["controls/walk_first", true]], "기기 설정에 씀(Bus.settings_changed)")
	ok(WalkMode.first_person(), "1인칭으로 걷기가 켜짐")
	eq(w.third, "", "곧바로 1인칭")
	_run(w, 0.2)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.001, "카메라가 눈자리")
	ok(not w.third_rig.avatar.visible, "모형을 숨김")
	near(w.cam.fov, WalkCfg.FOV, 0.01, "1인칭 시야")
	w.set_first_person(false)
	eq(w.third, "mid", "끄면 다시 3인칭")
	_run(w, 0.2)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 3.0, "카메라가 뒤로")
	ok(w.third_rig.avatar.visible, "모형이 다시 보임")
	_done(w)
	return true


func test_후보마다_뒤_위에서_따라감() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	for id in WalkThird.VIEWS:
		w.set_third(id)
		_stand(w, p, 0.3)
		var c := w.cam.transform.origin
		var f := Vector2(-sin(w.yaw), -cos(w.yaw))
		ok((Vector2(c.x, c.z) - w.pos).dot(f) < 0.0, "%s: 카메라가 사람 뒤" % id)
		ok(c.y > w.stand_y() + 1.0, "%s: 카메라가 사람 위" % id)
		ok(w.third_rig.avatar.visible, "%s: 사람 모형이 보임" % id)
		near(w.cam.fov, float(WalkThird.VIEWS[id].fov), 0.01, "%s: 후보의 시야" % id)
		ok(not w.cam.is_position_behind(_chest(w)), "%s: 사람이 카메라 앞" % id)
	w.set_third("")
	_run(w, 0.1)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.001, "끄면 다시 눈자리")
	ok(not w.third_rig.avatar.visible, "끄면 모형을 숨김")
	_done(w)
	return true


# ---------------------------------------------------------------- 걷기

## 막대(손가락)와 키(PC)로 민 쪽이 화면에서 사람이 움직인 쪽과 같음. 걷기 전의 카메라로 비춰 봄
func test_민_쪽이_화면에서_보이는_쪽() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 4.0)
	ok(p.x != INF, "트인 자리가 있음")
	var dirs := {"앞": Vector2(0, -1), "오른쪽": Vector2(1, 0), "왼쪽": Vector2(-1, 0), "뒤": Vector2(0, 1), "오른쪽 앞": Vector2(0.7071, -0.7071), "왼쪽 뒤": Vector2(-0.7071, 0.7071)}
	for nm in dirs:
		var v: Vector2 = dirs[nm]
		for by_key in [false, true]:
			_stand(w, p, 0.4)
			var t0 := w.cam.transform
			var a := _chest(w)
			if by_key:
				if v.y < -0.1:
					Input.action_press("move_forward")
				if v.y > 0.1:
					Input.action_press("move_back")
				if v.x > 0.1:
					Input.action_press("move_right")
				if v.x < -0.1:
					Input.action_press("move_left")
			else:
				_stick(w, v)
			_run(w, 0.4)
			_release()
			_stick(w, Vector2.ZERO)
			var b := _chest(w)
			ok(a.distance_to(b) > 0.4, "%s(%s): 걸음 (%.2fm)" % [nm, "키" if by_key else "막대", a.distance_to(b)])
			var now := w.cam.transform
			w.cam.transform = t0
			var sd := w.cam.unproject_position(b) - w.cam.unproject_position(a)
			w.cam.transform = now
			var cosv := sd.normalized().dot(v.normalized())
			ok(cosv > 0.9, "%s(%s): 화면에서도 그쪽으로 감 (cos %.2f)" % [nm, "키" if by_key else "막대", cosv])
	_done(w)
	return true


func test_모형이_걷는_쪽으로_부드럽게_돎() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 4.0)
	_stand(w, p, 0.0)
	var a := w.third_rig.avatar
	near(angle_difference(a.face, w.yaw), 0.0, 0.01, "처음에는 보는 쪽을 봄")
	_stick(w, Vector2(1, 0))  # 오른쪽 옆걸음
	_run(w, DT)
	var turned := absf(angle_difference(w.yaw, a.face))
	ok(turned > 0.05 and turned < 0.6, "한 장면에 확 돌지 않음 (%.2f)" % turned)
	_run(w, 0.8)
	var md := atan2(-w.move_dir.x, -w.move_dir.y)
	ok(absf(angle_difference(a.face, md)) < 0.1, "0.8초 뒤에는 걷는 쪽을 봄 (%.2f)" % angle_difference(a.face, md))
	_stick(w, Vector2.ZERO)
	var f0 := a.face
	_run(w, 0.5)
	near(a.face, f0, 0.001, "멈추면 그 쪽을 봄")
	_done(w)
	return true


func test_서기_걷기_뛰기_앉기가_모형에서_갈림() -> bool:
	# 임시 모형을 봄(USE_KEEPER 를 끄면 돌아갈 모형). 지킴이 모형(assets/person)의 동작은 test_walk_avatar 가 봄
	WalkAvatar.keeper = false
	var w: WalkMode = await _rig()
	WalkAvatar.keeper = WalkAvatar.USE_KEEPER
	var p := _open_spot(w, 6.0)
	_stand(w, p, 0.0)
	var a := w.third_rig.avatar
	var root: Node3D = a.get_node("Body")
	_run(w, 0.5)
	eq(a.pose, "idle", "서 있음")
	var idle_y := root.position.y
	var idle_lean := root.rotation.x
	# 걷기: 오르내림과 좌우 흔들림, 조금 앞으로 기욺
	_stick(w, Vector2(0, -0.6))
	var lo := INF
	var hi := -INF
	var roll := 0.0
	for i in 20:
		w.step(DT)
		lo = minf(lo, root.position.y)
		hi = maxf(hi, root.position.y)
		roll = maxf(roll, absf(root.rotation.z))
	eq(a.pose, "walk", "걸음")
	ok(hi - lo > 0.03, "걸으면 몸이 오르내림 (%.3f)" % (hi - lo))
	ok(roll > 0.04, "좌우로 흔들림 (%.3f)" % roll)
	var walk_lean := root.rotation.x
	ok(walk_lean < idle_lean - 0.04, "앞으로 조금 기욺 (%.2f)" % walk_lean)
	# 뛰기: 더 기울고 더 크게
	_stand(w, p, PI)
	_stick(w, Vector2(0, -1), true)
	var lo2 := INF
	var hi2 := -INF
	for i in 20:
		w.step(DT)
		lo2 = minf(lo2, root.position.y)
		hi2 = maxf(hi2, root.position.y)
	eq(a.pose, "run", "뜀")
	ok(root.rotation.x < walk_lean - 0.08, "뛰면 더 기욺 (%.2f)" % root.rotation.x)
	ok(hi2 - lo2 > hi - lo, "뛰면 더 크게 튐")
	_stick(w, Vector2.ZERO)
	# 앉기
	w.set_sit(true)
	_run(w, 1.5)
	eq(a.pose, "sit", "앉음")
	ok(root.position.y < idle_y - 0.3, "앉으면 몸이 낮아짐 (%.2f)" % root.position.y)
	var feet: Node3D = root.get_node("FootL")
	ok(feet.position.z < -0.2, "발이 앞으로 (%.2f)" % feet.position.z)
	w.set_sit(false)
	_run(w, 1.5)
	eq(a.pose, "idle", "일어섬")
	_done(w)
	return true


# ---------------------------------------------------------------- 카메라 돌리기

func test_끌면_카메라가_사람_둘레를_돎() -> bool:
	var w: WalkMode = await _rig()
	Game.settings.set_value("controls/walk_mode", Settings.WALK_TAP)
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.0)
	var a := w.third_rig.avatar
	var f0 := a.face
	var c0 := w.cam.transform.origin
	var vh := w.touch._vh()
	var st := vh * 0.03
	_touch(w, 0, Vector2(vh * 0.6, vh * 0.4), true)
	for i in 10:
		_drag(w, 0, Vector2(vh * 0.6 + st * (i + 1), vh * 0.4), Vector2(st, 0))
		w.step(DT)
	_touch(w, 0, Vector2(vh * 0.6 + st * 10, vh * 0.4), false)
	_run(w, 0.3)
	var c1 := w.cam.transform.origin
	ok(absf(angle_difference(0.0, w.yaw)) > 0.3, "가로로 끌면 돎 (%.2f)" % w.yaw)
	near(w.pos.distance_to(p), 0.0, 0.001, "사람은 제자리")
	near(Vector2(c1.x, c1.z).distance_to(p), Vector2(c0.x, c0.z).distance_to(p), 0.3, "카메라는 사람에게서 같은 거리")
	ok(c1.distance_to(c0) > 1.5, "카메라가 사람 둘레를 옮겨 감 (%.1fm)" % c1.distance_to(c0))
	near(a.face, f0, 0.001, "서 있으면 모형은 그대로")
	# 아래로는 44도까지, 위로는 지평선 위까지
	_touch(w, 1, Vector2(vh * 0.6, vh * 0.2), true)
	for i in 30:
		_drag(w, 1, Vector2(vh * 0.6, vh * 0.2 + st * (i + 1)), Vector2(0, st))
	_touch(w, 1, Vector2(vh * 0.6, vh * 0.2 + st * 30), false)
	_run(w, 0.5)
	near(w.pitch, WalkThird.PITCH_LO, 0.01, "아래로 끝까지 끌어도 좁은 범위")
	ok(rad_to_deg(_down(w)) < 46.0, "가장 높이 내려다봐도 46도 아래 (%.0f)" % rad_to_deg(_down(w)))
	_touch(w, 1, Vector2(vh * 0.6, vh * 0.9), true)
	for i in 36:
		_drag(w, 1, Vector2(vh * 0.6, vh * 0.9 - st * (i + 1)), Vector2(0, -st))
	_touch(w, 1, Vector2(vh * 0.6, vh * 0.9 - st * 36), false)
	_run(w, 0.5)
	near(rad_to_deg(_down(w)), -rad_to_deg(WalkThird.UP_MAX), 0.5, "위로 끝까지 끌면 지평선 위 끝까지 올려다봄")
	# 마우스(PC): 누른 채 끌기
	var y0 := w.yaw
	var m := InputEventMouseMotion.new()
	m.button_mask = MOUSE_BUTTON_MASK_RIGHT
	m.screen_relative = Vector2(200, 0)
	m.relative = Vector2(200, 0)
	w._mouse(m)
	near(angle_difference(y0, w.yaw), -200 * WalkCfg.MOUSE_LOOK, 0.01, "마우스로 끌어도 돎")
	_done(w)
	return true


## 걷는 동안 카메라가 저절로 도는 것(막대로 앞, 오른쪽 앞, 옆, 누른 곳으로 걷기).
## 12월 26일: 막대로 걸을 때는 돌지 않고, 누른 곳으로 걸을 때는 가는 쪽이 많이 어긋났을 때만 천천히 돎(멀미). 자세한 것은 test_walk_motion.gd
func test_걸어도_카메라는_많이_어긋날_때만_돎() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 6.0)
	# 막대 앞: 몸이 카메라 앞쪽으로 돌아 걸으므로 곧 카메라가 사람 뒤
	_stand(w, p, 0.0)
	w.look(Vector2(1.6, 0.0), true)  # 사람 옆으로 돌려 둠
	_run(w, 0.3)
	var a := w.third_rig.avatar
	ok(absf(angle_difference(a.face, w.yaw)) > 1.0, "돌려 두면 카메라가 사람 옆")
	_stick(w, Vector2(0, -1))
	_run(w, 1.0)
	_stick(w, Vector2.ZERO)
	ok(absf(angle_difference(a.face, w.yaw)) < 0.2, "앞으로 걸으면 카메라가 사람 뒤 (%.2f)" % angle_difference(a.face, w.yaw))
	# 막대 오른쪽 앞: 카메라가 돌지 않음(돌리면 미는 쪽도 함께 돌아 맴돎)
	_stand(w, p, 0.0)
	w.look(Vector2(0.0, 0.0), true)
	_stick(w, Vector2(0.7071, -0.7071))
	_run(w, 0.6)
	var y_early := w.yaw
	near(y_early, 0.0, 0.001, "손으로 돌린 직후에는 돌지 않음")
	_run(w, 1.4)
	var y_late := w.yaw
	near(y_late, 0.0, 0.001, "그 뒤에도 돌지 않음")
	_stick(w, Vector2.ZERO)
	# 옆걸음은 돌지 않음(돌면 맴돎)
	_stand(w, p, 0.0)
	_run(w, 1.3)
	_stick(w, Vector2(1, 0))
	_run(w, 1.0)
	_stick(w, Vector2.ZERO)
	near(w.yaw, 0.0, 0.001, "옆걸음에는 카메라가 돌지 않음")
	# 누른 곳으로 걷기: 화면 왼쪽 땅(79도 어긋남)을 누르면 몸은 그쪽으로, 카메라는 그쪽이 화면에 들어올 만큼만 천천히 돎
	_stand(w, p, 0.0)
	_run(w, 1.3)
	var goal := p + Vector2(-5.0, -1.0)
	ok(w.walk_to(goal), "누른 곳으로 걸어감")
	_run(w, 2.0)
	var want := atan2(-(goal - p).normalized().x, -(goal - p).normalized().y)
	ok(absf(angle_difference(w.yaw, want)) < WalkMode.AUTO_TURN_FROM + 0.15, "카메라가 가는 쪽으로 돎 (%.2f)" % angle_difference(w.yaw, want))
	ok(absf(angle_difference(w.yaw, want)) > WalkMode.AUTO_TURN_FROM - 0.15, "끝까지 따라 돌지는 않음 (%.2f)" % angle_difference(w.yaw, want))
	ok(absf(angle_difference(a.face, want)) < 0.4, "몸도 가는 쪽 (%.2f)" % angle_difference(a.face, want))
	_done(w)
	return true


# ---------------------------------------------------------------- 쌍안경, 사진기

func test_쌍안경을_들면_0점3초에_1인칭으로() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.5)
	var c3 := w.cam.transform.origin
	ok(c3.distance_to(_eye(w)) > 5.0, "3인칭 자리")
	w.set_binoc(true)
	_run(w, 0.15)
	var mid_d := w.cam.transform.origin.distance_to(_eye(w))
	ok(mid_d > 0.3 and mid_d < c3.distance_to(_eye(w)) - 0.3, "곧바로 뛰지 않고 옮겨 감 (%.2fm)" % mid_d)
	_run(w, 0.2)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.02, "0.35초에 눈자리")
	ok(not w.third_rig.avatar.visible, "쌍안경을 든 동안 모형을 숨김")
	_run(w, 1.0)
	near(w.cam.fov, w.cfg.binoc_fov, 0.5, "쌍안경 시야")
	# 쌍안경으로 위를 봐도 됨(1인칭의 범위)
	w.look(Vector2(0.0, -4.0))
	ok(w.pitch > WalkThird.PITCH_HI, "쌍안경으로는 위아래를 넓게 봄 (%.2f)" % w.pitch)
	w.set_binoc(false)
	_run(w, 0.15)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 0.3, "내리는 중")
	_run(w, 0.25)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 5.0, "0.4초에 다시 3인칭")
	ok(w.third_rig.avatar.visible, "내리면 모형이 보임")
	_run(w, 1.0)
	near(w.pitch, -0.04, 0.001, "내리면 들기 전의 3인칭 각으로")
	near(rad_to_deg(_down(w)), 30.0, 1.0, "다시 30도 내려다봄")
	# 사진기도 같음
	w.cam_ready = true
	w.set_cam(true)
	_run(w, 0.35)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.02, "사진기를 들면 눈자리")
	ok(not w.third_rig.avatar.visible, "사진기를 든 동안 모형을 숨김")
	w.set_cam(false)
	_run(w, 0.4)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 5.0, "사진기를 내리면 3인칭")
	w.cam_ready = false
	_done(w)
	return true


## 쌍안경을 든 채 둘러보고 내리면, 모형이 그 쪽을 봄(내린 뒤 사람이 보던 쪽 뒤에 카메라)
func test_쌍안경으로_본_쪽을_몸이_봄() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 6.0)
	_stand(w, p, 0.0)
	w.set_binoc(true)
	_run(w, 0.5)
	w.look(Vector2(1.2 / 0.27, 0.0))
	_run(w, 1.0)
	w.set_binoc(false)
	_run(w, 0.5)
	ok(absf(angle_difference(w.third_rig.avatar.face, w.yaw)) < 0.1, "몸이 쌍안경으로 본 쪽을 봄")
	_done(w)
	return true


func test_3인칭에서_누른_곳은_앞의_땅() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	for id in WalkThird.VIEWS:
		w.set_third(id)
		_stand(w, p, 0.2)
		var vp := w.get_viewport().get_visible_rect().size
		var hit := w.ground_hit(vp * Vector2(0.5, 0.3))
		ok(hit.x != INF, "%s: 화면 위쪽을 누르면 땅에 닿음" % id)
		if hit.x != INF:
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			ok((hit - w.pos).dot(f) > 1.0, "%s: 닿은 곳이 사람 앞 (%.1fm)" % [id, (hit - w.pos).dot(f)])
	_done(w)
	return true


# ---------------------------------------------------------------- 규칙은 사람 자리로

## 같은 자리, 같은 쪽에서 1인칭과 3인칭이 이웃에게 주는 값(observer)과 바라보기, 도감 적기의 장면이 같음
func test_바라보기와_놀람은_1인칭과_같은_값() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 7.0)
	var runs := {}
	for first in [true, false]:
		Game.new_game("", "")
		await frames(1)
		w.set_process(false)
		w.set_first_person(first)
		var parts: Array = Game.content.sp.crane.dayPart
		Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
		Game.sim.ensure_here("field", "crane")
		var s := WalkStandIns.new()
		s.top_level = true
		w.add_child(s)
		var cp := p + Vector2(0.0, -6.0)
		s.add_one("crane", cp, w.body.ground(cp.x, cp.y), 0.0)
		_stand(w, p, 0.0)
		w.still_t = 0.0
		w.watch.reset()
		var rec0 := float(Game.state.rec.crane)
		var log := []
		var at := -1
		for i in 150:
			w.step(DT)
			log.append([snappedf(w.obs, 0.0001), w.obs_sp, w.look_sp, w.look_mode])
			if at < 0 and float(Game.state.rec.crane) > rec0:
				at = i
		runs[first] = {"log": log, "at": at, "obs": w.observer(), "cam": w.cam.global_position}
		w.remove_child(s)
		s.free()
	w.set_first_person(false)
	ok(int(runs[true].at) > 0, "1인칭에서 적힘 (%d장면)" % int(runs[true].at))
	eq(runs[false].at, runs[true].at, "3인칭도 같은 장면에 적힘")
	eq(runs[false].log, runs[true].log, "바라보기의 진행이 장면마다 같음")
	eq(runs[false].obs, runs[true].obs, "이웃이 읽는 사람의 상태(observer)가 같음")
	ok((runs[false].cam as Vector3).distance_to(runs[true].cam) > 4.0, "카메라 자리는 다름(그래도 값은 같음)")
	_done(w)
	return true


## 바라보기 고리: 1인칭과 쌍안경은 화면 가운데, 3인칭은 가운데가 사람이라 바라보는 이웃 위
func test_바라보기_고리는_3인칭에서_이웃_위() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 7.0)
	var parts: Array = Game.content.sp.crane.dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.ensure_here("field", "crane")
	var s := WalkStandIns.new()
	s.top_level = true
	w.add_child(s)
	var cp := p + Vector2(0.0, -6.0)
	var crane := s.add_one("crane", cp, w.body.ground(cp.x, cp.y), 0.0)
	_stand(w, p, 0.0)
	_run(w, 1.0)
	ok(w.look_node == crane, "두루미를 바라봄")
	var sz := w.get_viewport().get_visible_rect().size
	var at: Vector2 = w.hud.overlay._ring_at(w, sz)
	var cs := w.cam.unproject_position(crane.global_position)
	ok(at.distance_to(cs) < sz.y * 0.15, "3인칭: 고리가 두루미 자리 (%.0f, %.0f)" % [at.x, at.y])
	ok(at.distance_to(sz * 0.5) > sz.y * 0.05, "3인칭: 화면 가운데(사람)가 아님")
	w.set_binoc(true)
	_run(w, 0.5)
	eq(w.hud.overlay._ring_at(w, sz), sz * 0.5, "쌍안경: 화면 가운데")
	w.set_binoc(false)
	w.set_first_person(true)
	_run(w, 0.2)
	eq(w.hud.overlay._ring_at(w, sz), sz * 0.5, "1인칭: 화면 가운데")
	w.set_first_person(false)
	w.remove_child(s)
	s.free()
	_done(w)
	return true


## 3인칭에서 소리는 사람 머리에서 들음(카메라가 아님). 1인칭과 가꾸는 화면에서는 카메라
func test_소리는_사람_머리에서_들음() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 7.0)
	_stand(w, p, 0.3)
	var ears := w.third_rig.listener
	ok(ears != null and ears.is_current(), "3인칭: 사람의 귀가 듣는 자리")
	near(ears.global_position.distance_to(Vector3(p.x, w.stand_y() + 1.25, p.y)), 0.0, 0.05, "귀는 사람 머리")
	w.set_first_person(true)
	ok(not ears.is_current(), "1인칭: 카메라가 들음")
	w.set_first_person(false)
	ok(ears.is_current(), "3인칭으로 돌아오면 다시 귀")
	Game.set_mode(Game.MODE_TEND)
	await frames(1)
	ok(not ears.is_current(), "가꾸는 화면: 카메라가 들음")
	Game.set_mode(Game.MODE_WALK)
	await frames(1)
	w.set_process(false)
	ok(ears.is_current(), "걷는 화면으로 오면 다시 귀")
	_done(w)
	return true
