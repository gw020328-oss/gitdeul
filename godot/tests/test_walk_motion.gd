extends TestCase
## 걷는 화면의 멀미와 바라보기 고침(GD-46, 12월 26일 제안). 화면 없이 돎.
## - 누른 곳으로 걸을 때 카메라는 가는 쪽이 많이 어긋났을 때만 천천히 돎. 막대로 걸을 때는 돌지 않음
## - 벽이 가려도 카메라가 한 장면에 튀지 않음(짧은 가림은 넘기고, 당길 때도 여러 장면에 걸쳐)
## - 바라보기: 하늘을 보면 잡히지 않고, 벽 뒤는 잡히지 않고, 창밖은 잡힘
## - 서서 이웃을 바라보면 몸이 그 이웃 쪽으로 돎
## - 둘러보기를 시작하는 첫 장면이 튀지 않음

const DT := 1.0 / 30.0


class _Walker:
	extends RefCounted
	var move_dir := Vector2.ZERO
	var yaw := 0.0
	var moving := false
	var fast := false
	var sit_k := 0.0
	var bob := 0.0
	var body = null
	var pos := Vector2.ZERO
	var look_node: Node3D = null


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w._nav_dirty()
	w.to_spawn()
	w.nav.build_all()
	w.body.walls.rebuild()
	w.body.leaves.rebuild()
	return w


func _done(w: WalkMode) -> void:
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	w.set_binoc(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


func _stand(w: WalkMode, p: Vector2, yaw: float) -> void:
	w.stop_route()
	w.pos = p
	w.yaw = yaw
	w.pitch = -0.04
	w.third_rig.reset()
	_run(w, 0.5)


## 둘레 r 안이 모두 설 수 있고 곧장 걸을 수 있는 자리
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


## 보는 쪽(yaw)에서 왼쪽으로 off 라디안 돈 쪽의 단위 벡터
func _dir(yaw: float, off: float) -> Vector2:
	return Vector2(-sin(yaw + off), -cos(yaw + off))


func _info(x: float, z: float, y: float, node: Node3D = null) -> Dictionary:
	return {"x": x, "z": z, "y": y, "top": 1.0, "sp": "crane", "move": "walker", "state": "idle", "gone": false, "intruder": false, "guest": false, "node": node}


# ---------------------------------------------------------------- 카메라가 저절로 도는 것

func test_누른_곳으로_걸을_때_조금_어긋나면_돌지_않음() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 6.0)
	ok(p.x != INF, "트인 자리가 있음")
	_stand(w, p, 0.0)
	_run(w, 1.3)  # 손으로 둘러본 뒤의 기다림(AUTO_TURN_WAIT)을 넘김
	ok(w.walk_to(p + _dir(0.0, 0.4) * 5.0), "보는 쪽에서 23도 어긋난 곳으로 걸어감")
	_run(w, 1.5)
	ok(w.pos.distance_to(p) > 1.5, "걸었음 (%.1fm)" % w.pos.distance_to(p))
	near(w.yaw, 0.0, 0.001, "가는 쪽이 34도 안이면 카메라가 돌지 않음")
	_done(w)
	return true


func test_누른_곳으로_걸을_때_많이_어긋나면_천천히_돎() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 6.0)
	_stand(w, p, 0.0)
	_run(w, 1.3)
	ok(w.walk_to(p + _dir(0.0, 1.6) * 5.0), "보는 쪽에서 92도 어긋난 곳으로 걸어감")
	_run(w, 0.5)
	var early := absf(angle_difference(0.0, w.yaw))
	ok(early > 0.1, "많이 어긋나면 돎 (%.2f)" % early)
	ok(early <= WalkMode.AUTO_TURN * 0.5 + 0.02, "0.5초에 %.2f 라디안 안으로 천천히 (%.2f)" % [WalkMode.AUTO_TURN * 0.5, early])
	_run(w, 1.7)
	var left := absf(angle_difference(w.yaw, 1.6))
	ok(left > WalkMode.AUTO_TURN_FROM - 0.12, "가는 쪽이 화면에 들어오면 멈춤. 끝까지 따라 돌지 않음 (남은 어긋남 %.2f)" % left)
	ok(left < 1.0, "어긋남이 줄었음 (%.2f)" % left)
	_done(w)
	return true


func test_막대로_비스듬히_걸어도_카메라가_돌지_않음() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.0)
	_run(w, 1.3)
	w.touch.stick_on = true
	w.touch.stick = Vector2(0.7071, -0.7071)
	_run(w, 4.0)
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	ok(w.pos.distance_to(p) > 3.0, "걸었음 (%.1fm)" % w.pos.distance_to(p))
	near(w.yaw, 0.0, 0.001, "4초 비스듬히 걸어도 카메라가 그대로(예전에는 맴돌았음)")
	_done(w)
	return true


# ---------------------------------------------------------------- 가릴 때 카메라가 튀는 것

func test_벽이_가려도_카메라가_한_장면에_튀지_않음() -> bool:
	var w: WalkMode = await _rig()
	var hides: Array = w.world.hide_spots()
	ok(hides.size() >= 1, "탐조대가 있음")
	var h: Vector2 = hides[0]
	var fwd := (-h).normalized()
	var win := atan2(-fwd.x, -fwd.y)
	# 탐조대 왼벽 바깥 2.2m 에 서서 벽과 나란히 봄: 카메라 뒤가 트여 있음
	var out := h + _dir(win, PI * 0.5) * 2.2
	ok(w.body.ok_spot(out.x, out.y), "탐조대 옆에 설 수 있음")
	_stand(w, out, win)
	_run(w, 1.0)
	var d0: float = w.third_rig.dist
	ok(d0 > 6.0, "벽과 나란히 보면 카메라가 물러나 있음 (%.1fm)" % d0)
	w.yaw = win + PI * 0.5  # 탐조대를 등지게 홱 돌림: 카메라 자리에 탐조대의 벽이 옴
	var last := d0
	var worst := 0.0
	var held := 0.0
	var low := d0
	var t := 0.0
	for i in 60:
		w.step(DT)
		t += DT
		var d: float = w.third_rig.dist
		worst = maxf(worst, last - d)
		low = minf(low, d)
		if t <= WalkThird.PULL_WAIT - DT:
			held = maxf(held, d0 - d)
		last = d
	ok(held < 0.05, "가림이 %.2f초 이어지기 전에는 카메라를 당기지 않음 (%.2fm)" % [WalkThird.PULL_WAIT, held])
	ok(low < d0 - 0.4, "가림이 이어지면 당김 (%.1fm -> 가장 가까이 %.1fm)" % [d0, low])
	# 예전에는 막힌 데까지 한 장면에 당겼음(8m 에서 0.3m 로). 이제는 한 장면에 남은 거리의 PULL_IN x dt 만큼만
	ok(worst <= d0 * WalkThird.PULL_IN * DT + 0.05, "한 장면에 다 당기지 않음 (가장 큰 한 장면 %.2fm, 끝 %.2fm)" % [worst, d0 * WalkThird.PULL_IN * DT])
	_done(w)
	return true


# ---------------------------------------------------------------- 바라보기

func test_하늘을_보면_바라봐지지_않음() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.0)
	var at := p + _dir(0.0, 0.0) * 6.0
	var gy: float = w.body.ground(at.x, at.y)
	var list := [_info(at.x, at.y, gy)]
	var eye: float = w.stand_y() + w.cfg.eye
	var half := deg_to_rad(w.cfg.binoc_fov * 0.5)
	var level := {"pitch": -0.1, "eye_y": eye, "half": half}
	var sky := {"pitch": 0.9, "eye_y": eye, "half": half}
	ok(not (w.watch.pick(list, p, 0.0, 1.0, false)[0] as Dictionary).is_empty(), "위아래를 안 보면(3인칭) 예전처럼 잡힘")
	ok(not (w.watch.pick(list, p, 0.0, 1.0, false, level)[0] as Dictionary).is_empty(), "쌍안경으로 똑바로 보면 잡힘")
	ok((w.watch.pick(list, p, 0.0, 1.0, false, sky)[0] as Dictionary).is_empty(), "쌍안경으로 하늘(위로 52도)을 보면 안 잡힘")
	# 걷는 화면이 넘기는 값: 3인칭 중간 시점은 위아래를 보지 않고, 쌍안경을 들면 봄
	_run(w, 0.2)
	w.set_binoc(true)
	_run(w, 1.0)
	ok(w.third_rig.fp_k() > 0.5, "쌍안경을 들면 눈자리")
	w.pitch = 0.9
	var hit := 0
	for i in 30:
		w.step(DT)
		w.pitch = 0.9
		if w.look_sp != "":
			hit += 1
	eq(hit, 0, "쌍안경으로 하늘을 보는 동안 아무 이웃도 잡히지 않음")
	_done(w)
	return true


func test_벽_뒤는_바라봐지지_않고_창밖은_바라봐짐() -> bool:
	var w: WalkMode = await _rig()
	var hides: Array = w.world.hide_spots()
	ok(hides.size() >= 1, "탐조대가 있음")
	var h: Vector2 = hides[0]
	var fwd := (-h).normalized()
	var win := atan2(-fwd.x, -fwd.y)
	_stand(w, h, win)
	eq(w.hide, "hide", "탐조대 안")
	var node := add_node(Node3D.new()) as Node3D
	var sight := {"body": w.body, "x": h.x, "z": h.y, "eye_y": w.stand_y() + w.cfg.eye}
	var seen := {}
	for nm: String in ["창", "왼벽", "뒤", "오른벽"]:
		var off: float = {"창": 0.0, "왼벽": PI * 0.5, "뒤": PI, "오른벽": -PI * 0.5}[nm]
		var at := h + _dir(win, off) * 6.0
		var list := [_info(at.x, at.y, w.body.ground(at.x, at.y), node)]
		var yaw := win + off
		w.watch.reset()
		ok(not (w.watch.pick(list, h, yaw, 0.0, true)[0] as Dictionary).is_empty(), "%s 쪽: 눈길을 안 보면 예전처럼 잡힘" % nm)
		w.watch.reset()
		seen[nm] = not (w.watch.pick(list, h, yaw, 0.0, true, {}, sight)[0] as Dictionary).is_empty()
	ok(seen["창"], "창밖의 이웃은 바라봐짐")
	ok(seen["뒤"], "트인 뒤쪽의 이웃은 바라봐짐")
	ok(not seen["왼벽"], "왼벽 너머의 이웃은 안 바라봐짐")
	ok(not seen["오른벽"], "오른벽 너머의 이웃은 안 바라봐짐")
	# 가려진 이웃을 빼면 그다음 이웃을 고름
	var a_wall := h + _dir(win, PI * 0.5) * 6.0
	var a_open := h + _dir(win, PI * 0.5 + 0.2) * 4.0 + _dir(win, PI) * 3.0  # 왼벽 쪽을 보되 벽 뒤 끝을 지나 트인 데
	var node2 := add_node(Node3D.new()) as Node3D
	var both := [_info(a_wall.x, a_wall.y, w.body.ground(a_wall.x, a_wall.y), node)]
	var eye := Vector3(h.x, float(sight.eye_y), h.y)
	if not WalkWatch.blocked(w.body, eye, Vector3(a_open.x, w.body.ground(a_open.x, a_open.y) + 0.5, a_open.y)):
		both.append(_info(a_open.x, a_open.y, w.body.ground(a_open.x, a_open.y), node2))
		var to := a_open - h
		w.watch.reset()
		var got: Dictionary = w.watch.pick(both, h, atan2(-to.x, -to.y) - 0.15, 0.0, true, {}, sight)[0]
		ok(not got.is_empty() and got.node == node2, "벽 뒤의 이웃을 빼고 보이는 이웃을 고름")
	# 앉아도 창밖이 보임(눈길은 선 눈높이로 잼)
	w.set_sit(true)
	_run(w, 1.5)
	ok(w.eye_y < w.stand_y() + w.cfg.eye - 0.3, "앉으면 눈이 내려감")
	var out := h + _dir(win, 0.0) * 6.0
	var n3 := add_node(Node3D.new()) as Node3D
	n3.global_position = Vector3(out.x, w.body.ground(out.x, out.y), out.y)
	ok(not WalkWatch.blocked(w.body, Vector3(h.x, w.stand_y() + w.cfg.eye, h.y), n3.global_position + Vector3(0, 0.5, 0)), "선 눈높이에서는 창밖이 트임")
	w.set_sit(false)
	_done(w)
	return true


# ---------------------------------------------------------------- 몸 돌리기, 끌기

func test_서서_바라보면_몸이_이웃_쪽으로_돎() -> bool:
	var a := WalkAvatar.new(load(WalkAvatar.find_model(WalkAvatar.MODEL_DIR)) as PackedScene)
	add_node(a)
	var k := _Walker.new()
	k.yaw = 0.0
	a.step(k, Vector3.ZERO, DT)
	near(a.face, 0.0, 0.001, "처음에는 보는 쪽")
	a.face = PI * 0.9  # 등을 짐
	for i in 45:
		a.step(k, Vector3.ZERO, DT)
	near(a.face, PI * 0.9, 0.001, "바라보는 이웃이 없으면 몸은 그대로")
	var n := add_node(Node3D.new()) as Node3D
	n.global_position = Vector3(0.0, 0.0, -5.0)  # 보는 쪽(yaw 0) 5m 앞
	k.look_node = n
	for i in 45:
		a.step(k, Vector3.ZERO, DT)
	ok(absf(angle_difference(a.face, 0.0)) < 0.1, "1.5초에 이웃 쪽으로 돎 (남은 각 %.2f)" % angle_difference(a.face, 0.0))
	# 걷는 동안은 걷는 쪽이 먼저
	k.moving = true
	k.move_dir = Vector2(1.0, 0.0)
	for i in 45:
		a.step(k, Vector3.ZERO, DT)
	ok(absf(angle_difference(a.face, atan2(-1.0, 0.0))) < 0.1, "걸으면 걷는 쪽을 봄")
	a.queue_free()
	return true


func test_둘러보기의_첫_장면이_튀지_않음() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 6.0)
	_stand(w, p, 0.0)
	var vs: Vector2 = w.get_viewport().get_visible_rect().size
	var at := Vector2(vs.x * 0.6, vs.y * 0.5)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = at
	down.pressed = true
	w.touch.feed(down)
	var worst := 0.0
	var usual := 0.0
	var last := w.yaw
	for i in 40:
		var e := InputEventScreenDrag.new()
		e.index = 0
		at += Vector2(2.0, 0.0)
		e.position = at
		e.relative = Vector2(2.0, 0.0)
		w.touch.feed(e)
		w.step(DT)
		var d := absf(angle_difference(last, w.yaw))
		last = w.yaw
		worst = maxf(worst, d)
		usual = d
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = at
	up.pressed = false
	w.touch.feed(up)
	ok(usual > 0.0, "끌면 돎")
	ok(worst < usual * 1.5, "끌기를 시작하는 장면도 다른 장면만큼만 돎 (가장 큰 %.4f, 보통 %.4f 라디안)" % [worst, usual])
	_done(w)
	return true
