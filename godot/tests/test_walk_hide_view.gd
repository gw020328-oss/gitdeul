extends "res://tests/walk_hide_rig.gd"
## 숨는 자리에서 멈춰 서면 창밖을 보는 눈높이로 천천히, 걷거나 등을 돌리면 3인칭으로(탐조대 셋과 관찰대).


func _view(zid: String, kind: String) -> void:
	var w: WalkMode = await _rig(zid)
	var h := _spot(w, kind)
	var win := _win(h)
	_enter(w, h, win + 0.5)
	_run(w, 0.5)
	eq(w.hide, kind, zid + ": 숨는 자리 안")
	eq(w.hide_view.k, 0.0, "막 멈춰 섰을 때는 그대로 3인칭")
	var last := w.cam.global_transform
	var most := 0.0
	for i in 120:
		w.step(DT)
		most = maxf(most, last.basis.get_rotation_quaternion().angle_to(w.cam.global_transform.basis.get_rotation_quaternion()) / DT)
		last = w.cam.global_transform
	eq(w.hide_view.k, 1.0, "%s %s: 눈높이로 옮겨 감" % [zid, kind])
	ok(most < 1.0, "천천히 돎(가장 빠를 때 1초에 %.2f라디안)" % most)
	near(angle_difference(w.yaw, win), 0.0, 0.02, "아무도 없으면 창 쪽을 봄")
	near(w.cam.fov, WalkHide.FOV, 0.01, "당겨 봄")
	var c := w.cam.global_position
	ok(Vector2(c.x, c.z).distance_to(h) < 1.1, "카메라가 숨는 자리 안 (%.2fm)" % Vector2(c.x, c.z).distance_to(h))
	ok(not w.third_rig.avatar.visible, "내 모습이 앞을 가리지 않음")
	for b: Dictionary in w.body.walls.cam_boxes_near(h.x, h.y, 5.0):
		ok(not WalkWalls.in_box(b, c, 0.05), "카메라가 벽 속이 아님")
	if kind == "hide":
		# 창 아래턱(0.95m)이 화면 아래쪽에 걸림
		var f := _dir(win)
		var sill := Vector3(h.x + f.x * 0.9, w.body.ground(h.x, h.y) + 0.93, h.y + f.y * 0.9)
		var q := w.cam.global_transform.affine_inverse() * sill
		var a := rad_to_deg(atan2(-q.y, -q.z))
		ok(a > WalkHide.FOV * 0.25 and a < WalkHide.FOV * 0.5 + 6.0, "창턱이 화면 아래 가장자리 (%.1f도)" % a)
	# 끌어도 3인칭의 각은 그대로, 눈높이의 각만 바뀜. 돌아서면 3인칭으로
	var p0 := w.pitch
	w.look(Vector2(0.0, -0.2), true)
	eq(w.pitch, p0, "3인칭의 각은 그대로")
	ok(w.hide_view.pitch > -0.05, "올려다봄")
	w.yaw = win + PI
	_run(w, 0.7)
	eq(w.hide_view.k, 0.0, "등을 돌리면 3인칭")
	# 걸으면 바로 3인칭
	_enter(w, h, win)
	_run(w, 3.0)
	eq(w.hide_view.k, 1.0, "다시 들어감")
	Input.action_press("move_back")
	_run(w, 0.6)
	Input.action_release("move_back")
	eq(w.hide_view.k, 0.0, "걸으면 반 초 만에 3인칭")
	near(w.cam.fov, float(WalkThird.VIEWS.mid.fov), 0.01, "시야도 처음으로")
	_done(w)


func test_들녘_탐조대에서_눈높이로() -> bool:
	await _view("field", "hide")
	return true


func test_숲_탐조대에서_눈높이로() -> bool:
	await _view("forest", "hide")
	return true


func test_숲_관찰대에서_눈높이로() -> bool:
	await _view("forest", "tree_hide")
	return true


func test_바닷가_탐조대에서_눈높이로() -> bool:
	await _view("coast", "hide")
	return true


## 손으로 하늘을 올려다보던 참이면 눈높이로 옮겨도 그 각이 그대로이고, 옮긴 뒤에도 35도까지 올려다봄
func test_올려다보던_각은_눈높이로_옮겨도_그대로() -> bool:
	var w: WalkMode = await _rig("field")
	var h := _spot(w, "hide")
	var up := func() -> float: return rad_to_deg(asin(clampf(-w.cam.transform.basis.z.y, -1.0, 1.0)))
	_enter(w, h, _win(h))
	_run(w, 0.3)
	for i in 10:
		w.look(Vector2(0.0, -0.12), true)
		w.step(DT)
	_run(w, 0.4)
	var was: float = up.call()
	eq(w.hide_view.k, 0.0, "아직 3인칭")
	ok(was > 20.0, "3인칭에서 올려다봄 (%.1f도)" % was)
	for i in int(3.0 / DT):
		w.step(DT)
		near(up.call(), was, 1.0, "옮기는 동안 눈길이 그대로")
	eq(w.hide_view.k, 1.0, "눈높이로 옮겨 감")
	w.look(Vector2(0.0, -3.0), true)
	w.step(DT)
	near(up.call(), 35.0, 0.5, "35도까지 올려다봄")
	_done(w)
	return true
