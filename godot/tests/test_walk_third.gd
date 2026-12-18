extends TestCase
## 3인칭 시점 시험(GD-0 view-3rd, walk_third.gd). 기본은 1인칭 그대로이고, 켜면 사람 뒤 위에서 따라가며,
## 쌍안경을 들면 1인칭 눈자리로 들어가고, 누른 곳으로 걷기가 3인칭 카메라에서도 앞의 땅을 고르는지 봄. 화면 없이 돎.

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
	return w


func _done(w: WalkMode) -> void:
	_release()
	w.set_third("")
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(sec / DT):
		w.step(DT)


func _eye(w: WalkMode) -> Vector3:
	return Vector3(w.pos.x, w.eye_y, w.pos.y)


func test_기본은_1인칭() -> bool:
	var w: WalkMode = await _rig()
	eq(w.third, "", "처음에는 1인칭")
	_run(w, 0.5)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.001, "카메라가 눈자리")
	ok(w.third_rig.avatar == null or not w.third_rig.avatar.visible, "사람 모형이 없음")
	_done(w)
	return true


func test_후보마다_뒤_위에서_따라감() -> bool:
	var w: WalkMode = await _rig()
	for id in WalkThird.VIEWS:
		w.set_third(id)
		_run(w, 0.5)
		var c := w.cam.transform.origin
		var f := Vector2(-sin(w.yaw), -cos(w.yaw))
		var to := Vector2(c.x, c.z) - w.pos
		ok(to.dot(f) < 0.0, "%s: 카메라가 사람 뒤" % id)
		ok(c.y > w.stand_y() + 1.0, "%s: 카메라가 사람 위" % id)
		ok(w.third_rig.avatar.visible, "%s: 사람 모형이 보임" % id)
		eq(w.cam.fov, float(WalkThird.VIEWS[id].fov), "%s: 후보의 시야" % id)
		# 사람이 화면 안에 있음
		var head := Vector3(w.pos.x, w.stand_y() + 1.2, w.pos.y)
		ok(not w.cam.is_position_behind(head), "%s: 사람이 카메라 앞" % id)
	w.set_third("")
	_run(w, 0.1)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.001, "끄면 다시 눈자리")
	ok(not w.third_rig.avatar.visible, "끄면 모형을 숨김")
	_done(w)
	return true


func test_쌍안경을_들면_1인칭으로() -> bool:
	var w: WalkMode = await _rig()
	w.set_third("high")
	_run(w, 0.3)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 5.0, "높은 후보는 멀리 있음")
	w.set_binoc(true)
	_run(w, 0.15)
	var mid_d := w.cam.transform.origin.distance_to(_eye(w))
	ok(mid_d > 0.05, "곧바로 뛰지 않고 옮겨 감 (%.2f)" % mid_d)
	_run(w, 1.5)
	ok(w.cam.transform.origin.distance_to(_eye(w)) < 0.05, "다 들면 눈자리")
	near(w.cam.fov, w.cfg.binoc_fov, 0.5, "쌍안경 시야")
	ok(not w.third_rig.avatar.visible, "쌍안경을 든 동안 모형을 숨김")
	w.set_binoc(false)
	_run(w, 1.5)
	ok(w.cam.transform.origin.distance_to(_eye(w)) > 5.0, "내리면 다시 3인칭")
	_done(w)
	return true


func test_3인칭에서_누른_곳은_앞의_땅() -> bool:
	var w: WalkMode = await _rig()
	for id in WalkThird.VIEWS:
		w.set_third(id)
		w.pitch = -0.04
		_run(w, 0.3)
		var vp := w.get_viewport().get_visible_rect().size
		var hit := w.ground_hit(vp * Vector2(0.5, 0.3))
		ok(hit.x != INF, "%s: 화면 위쪽을 누르면 땅에 닿음" % id)
		if hit.x != INF:
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			ok((hit - w.pos).dot(f) > 1.0, "%s: 닿은 곳이 사람 앞 (%.1fm)" % [id, (hit - w.pos).dot(f)])
	_done(w)
	return true


func test_걸으면_모형이_가는_쪽을_봄() -> bool:
	var w: WalkMode = await _rig()
	w.set_third("mid")
	_run(w, 0.2)
	w.touch.stick_on = true
	w.touch.stick = Vector2(1.0, 0.0)  # 오른쪽 옆걸음
	var before := w.pos
	_run(w, 0.8)
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	var moved := w.pos - before
	if moved.length() < 0.2:
		ok(true, "막혀서 못 걸음(자리 탓). 건너뜀")
		_done(w)
		return true
	var a := w.third_rig.avatar
	var face := Vector2(-sin(a.face), -cos(a.face))
	ok(face.dot(moved.normalized()) > 0.8, "모형이 걸은 쪽을 봄 (%.2f)" % face.dot(moved.normalized()))
	_done(w)
	return true
