extends TestCase
## 걷는 화면의 시선(GD-46, 12월 26일 규원이 폰에서 봄): 쌍안경과 사진기를 들어도 화면 가운데에 있던 것이 가운데에 남고, 3인칭에서 지평선 위까지 올려다봄.
## 1인칭과 이웃의 셈은 그대로. 진짜 땅의 여러 자리에서 올려다보기는 test_walk_sight_up_a.gd, _b.gd. 화면 없이 돎.

const DT := 1.0 / 30.0


func _rig(zid: String = "field") -> WalkMode:
	for a in ["move_forward", "move_back", "move_left", "move_right", "turn_left", "turn_right", "run"]:
		Input.action_release(a)
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	if zid != "field":
		Game.state.z[zid].open = true
		Game.sim.set_zone(zid)
		var world = main.get_node("World")
		if str(world.zone_id) != zid:
			world.build(zid)
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.nav.build_all()
	w.body.walls.rebuild()
	w.body.leaves.rebuild()
	for n in w.get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		n.remove_from_group(WalkWatch.ACTOR_GROUP)
	return w


func _done(w: WalkMode, zid: String = "field") -> void:
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	w.set_binoc(false)
	w.set_cam(false)
	w.cam_ready = false
	w.set_first_person(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	if zid != "field":
		Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


func _stand(w: WalkMode, p: Vector2, yaw: float, pitch: float = -0.04) -> void:
	w.stop_route()
	w.pos = p
	w.yaw = yaw
	w.pitch = pitch
	w.third_rig.reset()
	_run(w, 0.7)


func _open_spot(w: WalkMode, r: float) -> Vector2:
	for ring in range(0, 24):
		for i in maxi(1, ring * 6):
			var p := Vector2.from_angle(TAU * i / maxf(1.0, ring * 6.0)) * ring
			var good: bool = w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == ""
			for j in 8:
				var q := p + Vector2.from_angle(TAU * j / 8.0) * r
				good = good and w.body.ok_spot(q.x, q.y) and w.nav.line_open(p, q)
			if good:
				return p
	return Vector2(INF, INF)


## 끄는 길이(화면 높이의 배. 위가 +)를 손가락과 같은 길로
func _drag(w: WalkMode, h: float) -> void:
	for i in 40:
		w.look(Vector2(0.0, -h / 40.0 * WalkTouch.LOOK_PER_H), true)
		w.step(DT)


## 올려다보는 각(도)
func _up(w: WalkMode) -> float:
	return rad_to_deg(asin(clampf(-w.cam.transform.basis.z.y, -1.0, 1.0)))


## 화면 가운데에서 점 p 까지의 각(도)
func _off(w: WalkMode, p: Vector3) -> float:
	return rad_to_deg((-w.cam.transform.basis.z).angle_to(p - w.cam.transform.origin))


func _neighbour(w: WalkMode, p: Vector2, up: float = 0.0) -> Node3D:
	var s := WalkStandIns.new()
	s.top_level = true
	w.add_child(s)
	var n := s.add_one("crane", p, w.body.ground(p.x, p.y) + up, 0.0)
	n.set("h", 1.2)
	return n


## 아무 이웃이 없을 때 쌍안경: 내려다보던 중이면 보던 쪽의 먼 데, 지평선 위를 보던 중이면 그 위를 그대로. 내리면 들기 전으로
func test_아무도_없이_쌍안경을_들면_먼_데() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	for i in 8:
		for pitch in [-0.45, -0.04, 0.35]:
			var yaw := TAU * i / 8.0
			_stand(w, p, yaw, pitch)
			w.set_binoc(true)
			_run(w, 1.0)
			ok(_up(w) > -2.5, "%d도 %.2f: 발 앞의 땅이 아님 (%.1f도)" % [i * 45, pitch, _up(w)])
			if pitch < 0.0:
				near(_up(w), rad_to_deg(WalkThird.FAR_LOOK), 0.1, "%d도 %.2f: 먼 데" % [i * 45, pitch])
			near(angle_difference(w.yaw, yaw), 0.0, 1e-4, "보던 쪽은 그대로")
			w.set_binoc(false)
			_run(w, 0.6)
			near(w.pitch, pitch, 1e-4, "내리면 들기 전의 각")
	for h in [0.55, 0.62, 1.0]:
		_stand(w, p, 0.0)
		_drag(w, h)
		_run(w, 0.5)
		var up := _up(w)
		ok(up > 5.0, "지평선 위를 봄 (%.0f도)" % up)
		w.set_binoc(true)
		_run(w, 1.0)
		ok(_up(w) > up - 0.2, "올려다보던 각에서 내려오지 않음 (%.1f -> %.1f도)" % [up, _up(w)])
		w.set_binoc(false)
		_run(w, 0.6)
	_done(w)
	return true


## 가까운 키 큰 이웃은 머리가 쌍안경에 들어오고 몸 가운데도 남음. 작거나 먼 이웃은 몸 가운데 그대로
func test_키_큰_이웃은_머리까지() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	var half := w.cfg.binoc_fov * 0.5
	# [키, 거리, 올려 보는가]
	for c in [[1.51, 5.0, true], [1.51, 14.0, false], [1.16, 4.0, true], [0.37, 3.0, false], [0.32, 3.0, false], [0.75, 6.0, false]]:
		_stand(w, p, 0.0)
		var n := _neighbour(w, p + Vector2(0.0, -float(c[1])))
		n.set("h", float(c[0]))
		_run(w, 0.2)
		w.set_binoc(true)
		_run(w, 1.2)
		var mid := _off(w, WalkWatch.body_mid(n))
		var head := _off(w, n.global_position + Vector3(0.0, float(c[0]), 0.0))
		ok(mid < half, "%s: 몸 가운데가 화면 안 (%.1f도)" % [c, mid])
		ok(head < half * 0.85, "%s: 머리가 화면 안 (%.1f도)" % [c, head])
		ok(mid > 1.0 if c[2] else mid < 0.5, "%s: 머리가 잘릴 때만 올림 (%.1f도)" % [c, mid])
		w.set_binoc(false)
		_run(w, 0.5)
		n.get_parent().free()
		w.look_node = null
		w.watch.reset()
	_done(w)
	return true


## 사진기는 가까운 것도 찍으므로: 아무 이웃이 없으면 든 뒤의 화면 가운데가 들기 전과 같은 땅의 자리
func test_사진기는_가운데의_땅이_그대로() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	ok(p.x != INF, "트인 자리가 있음")
	w.cam_ready = true
	var mid := w.get_viewport().get_visible_rect().size * 0.5
	for lens in ["사진기"]:
		for pitch in [-0.45, -0.04, 0.35]:
			_stand(w, p, 0.5, pitch)
			var a := w.ground_hit(mid)
			var cam0 := w.cam.transform
			ok(a.x != INF, "가운데가 땅")
			w.set_cam(true)
			_run(w, 1.0)
			var b := w.ground_hit(mid)
			# 가운데에 풀이나 볏단이 있으면 거기가 가운데이므로, 땅이 어긋나면 눈길이 가운데의 것을 지나는지로 봄
			ok(a.distance_to(b) < 0.4 or _off(w, _closest(cam0, w.cam.transform)) < 0.5, "%s %.2f: 땅의 자리가 가까움 (%.2fm)" % [lens, pitch, a.distance_to(b)])
			w.set_cam(false)
			_run(w, 1.0)
			ok(w.cam.transform.origin.distance_to(cam0.origin) < 0.05, "%s %.2f: 내리면 들기 전의 자리" % [lens, pitch])
			ok(w.cam.transform.basis.z.angle_to(cam0.basis.z) < 0.01, "%s %.2f: 내리면 들기 전의 각" % [lens, pitch])
	_done(w)
	return true


## 앞의 눈길에서 뒤의 눈길에 가장 가까운 점
func _closest(a: Transform3D, b: Transform3D) -> Vector3:
	var d := -a.basis.z
	var pts := Geometry3D.get_closest_points_between_segments(a.origin, a.origin + d * 60.0, b.origin, b.origin - b.basis.z * 60.0)
	return pts[0]


## 바라보던 이웃, 멀어서 아직 안 잡힌 이웃, 비껴 선 이웃: 든 뒤 화면 가운데
func test_들면_이웃이_가운데에() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	var room := w.cfg.binoc_fov * WalkThird.HEAD_ROOM  # 키 큰 이웃은 머리가 들어오게 이만큼까지 올려 봄
	for c in [[4.0, 0.0], [6.0, 0.0], [6.0, 18.0], [6.0, -18.0], [14.0, 0.0], [14.0, 8.0]]:
		for pitch in [-0.04, 0.35]:
			_stand(w, p, 0.0, pitch)
			var q := p + Vector2(0.0, -float(c[0])).rotated(deg_to_rad(float(c[1])))
			var n := _neighbour(w, q)
			_run(w, 0.2)
			var before := w.cam.transform
			var off0 := _off(w, WalkWatch.body_mid(n))
			w.set_binoc(true)
			w.step(DT)
			ok(before.basis.z.angle_to(w.cam.transform.basis.z) < 0.15, "%s: 첫 장면에 튀지 않음" % [c])
			var worst := 0.0
			for i in 36:
				w.step(DT)
				worst = maxf(worst, _off(w, WalkWatch.body_mid(n)))
			ok(worst < maxf(off0, room) + 2.0, "%s %.2f: 옮겨 가는 동안 이웃이 가운데에서 멀어지지 않음 (%.1f -> %.1f도)" % [c, pitch, off0, worst])
			ok(_off(w, WalkWatch.body_mid(n)) < (room + 0.5 if float(c[0]) < 7.0 else 1.0), "%s %.2f: 이웃이 가운데 (%.1f도)" % [c, pitch, _off(w, WalkWatch.body_mid(n))])
			eq(w.look_node, n, "%s: 쌍안경으로 그 이웃을 바라봄" % [c])
			w.set_binoc(false)
			_run(w, 0.5)
			n.get_parent().free()
			w.look_node = null
			w.watch.reset()
	_done(w)
	return true


## 가운데에 먼 이웃을 두고 들면, 곁(30도 옆)에서 바라봐지던 이웃 쪽으로 몸이 돌지 않음(바닷가의 물범과 칠게). 가운데에 아무도 없으면 곁의 이웃 쪽으로
func test_곁의_이웃보다_가운데의_이웃() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	for side in [27.0, -27.0]:
		for far in [true, false]:
			_stand(w, p, 0.0)
			var by := _neighbour(w, p + Vector2(0.0, -4.0).rotated(deg_to_rad(side)))
			var mid := _neighbour(w, p + Vector2(0.0, -12.0)) if far else null
			_run(w, 0.2)
			eq(w.look_node, by, "%s: 들기 전에는 곁의 이웃이 바라봐짐" % side)
			w.set_binoc(true)
			_run(w, 0.7)
			var want: Node3D = mid if far else by
			ok(_off(w, WalkWatch.body_mid(want)) < 6.0, "%s %s: 그 이웃이 가운데 (%.1f도)" % [side, far, _off(w, WalkWatch.body_mid(want))])
			eq(w.look_node, want, "%s %s: 쌍안경으로 바라봐짐" % [side, far])
			if far:
				near(w.yaw, 0.0, 1e-4, "%s: 보던 쪽 그대로" % side)
			w.set_binoc(false)
			_run(w, 0.5)
			by.get_parent().free()
			if mid != null:
				mid.get_parent().free()
			w.look_node = null
			w.watch.reset()
	_done(w)
	return true


## 자리나 보는 쪽이 바뀐 바로 그 장면에 들어도, 앞 장면의 카메라와 이웃이 아니라 지금 보는 쪽으로
func test_돌아선_그_장면에_들어도_지금_보는_쪽() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	for turned in [0.3, 0.8, 1.6, PI, -1.6]:
		for who in [true, false]:
			_stand(w, p + Vector2(1.5, 0.0), 0.0)
			var old := _neighbour(w, p + Vector2(1.5, -4.0))
			_run(w, 0.2)
			eq(w.look_node, old, "앞 장면에 바라보던 이웃")
			var ahead := _neighbour(w, p + Vector2(0.0, -8.0).rotated(-turned)) if who else null
			w.pos = p
			w.yaw = turned
			var alone := w.watch.pick(w.actor_list(), p, turned, 0.0, false)[0] as Dictionary
			w.set_binoc(true)
			_run(w, 0.7)
			if who or alone.is_empty():
				near(angle_difference(w.yaw, turned), 0.0, 1e-3, "%.1f %s: 보는 쪽 그대로" % [turned, who])
			if who:
				ok(_off(w, WalkWatch.body_mid(ahead)) < 6.0, "%.1f: 앞의 이웃이 가운데 (%.1f도)" % [turned, _off(w, WalkWatch.body_mid(ahead))])
				ahead.get_parent().free()
			w.set_binoc(false)
			_run(w, 0.5)
			old.get_parent().free()
			w.look_node = null
			w.watch.reset()
	_done(w)
	return true


## 하늘을 볼 때 들면 하늘이 그대로. 가운데의 나는 새는 가운데에. 발치의 이웃에게 끌려 내려가지 않음
func test_하늘을_보다_들면_하늘() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.0)
	var low := _neighbour(w, p + Vector2(0.0, -6.0))
	_drag(w, 1.0)
	_run(w, 0.5)
	var up0 := _up(w)
	ok(up0 > 30.0, "올려다봄 (%.0f도)" % up0)
	w.set_binoc(true)
	_run(w, 1.0)
	ok(_up(w) > 25.0, "들어도 위를 봄 (%.0f도)" % _up(w))
	w.set_binoc(false)
	_run(w, 0.6)
	near(_up(w), up0, 0.5, "내리면 올려다보던 각")
	low.get_parent().free()
	w.look_node = null
	w.watch.reset()
	var cam := w.cam.transform
	var at := cam.origin - cam.basis.z * 20.0
	var bird := _neighbour(w, Vector2(at.x, at.z), at.y - w.body.ground(at.x, at.z) - 0.6)
	bird.set("state", "fly")
	w.set_binoc(true)
	_run(w, 1.0)
	ok(_off(w, WalkWatch.body_mid(bird)) < 1.0, "나는 새가 가운데 (%.1f도)" % _off(w, WalkWatch.body_mid(bird)))
	bird.get_parent().free()
	_done(w)
	return true


## 쌍안경과 사진기를 바꿔 들면 보던 눈길 그대로
func test_바꿔_들면_눈길_그대로() -> bool:
	var w: WalkMode = await _rig()
	_stand(w, _open_spot(w, 9.0), 0.0)
	w.cam_ready = true
	w.set_binoc(true)
	_run(w, 1.0)
	w.look(Vector2(0.0, -1.5))
	_run(w, 0.2)
	var up := _up(w)
	w.set_cam(true)
	_run(w, 0.5)
	near(_up(w), up, 0.2, "쌍안경에서 사진기로")
	w.set_binoc(true)
	_run(w, 0.5)
	near(_up(w), up, 0.2, "사진기에서 쌍안경으로")
	w.set_binoc(false)
	_run(w, 0.6)
	near(_up(w), -30.0, 1.0, "내리면 3인칭의 처음 각")
	_done(w)
	return true


func test_기본과_아래쪽은_그대로이고_위로_끝까지() -> bool:
	var v: Dictionary = WalkThird.VIEWS.mid
	# 고치기 전의 식과 같은 값(PITCH_LO~PITCH_HI)
	for i in 17:
		var x := lerpf(WalkThird.PITCH_LO, WalkThird.PITCH_HI, i / 16.0)
		near(WalkThird.look_pitch(v, x), 0.52 - (x + 0.04) * 0.6, 1e-5, "예전 범위의 카메라 자리")
		near(WalkThird.view_down(v, x), 0.52 - (x + 0.04) * 0.6, 1e-5, "예전 범위의 각")
	var hi := WalkThird.pitch_hi(v)
	near(WalkThird.view_down(v, hi), -WalkThird.UP_MAX, 1e-4, "끝에서 꼭 UP_MAX(헛도는 끌기가 없음)")
	var last := INF
	for i in 60:
		var d := WalkThird.view_down(v, lerpf(WalkThird.PITCH_LO, hi, i / 59.0))
		ok(d < last, "끌수록 올라감")
		last = d
	ok((hi + 0.04) / WalkTouch.LOOK_PER_H < 0.75, "기본에서 끝까지 화면 높이의 0.75배 안 (%.2f)" % ((hi + 0.04) / WalkTouch.LOOK_PER_H))
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.4)
	near(_up(w), -30.0, 1.0, "기본은 30도 내려다봄")
	_drag(w, 2.0)
	_run(w, 0.6)
	near(_up(w), rad_to_deg(WalkThird.UP_MAX), 0.5, "위 끝")
	_drag(w, -3.0)
	_run(w, 0.6)
	near(_up(w), -44.0, 1.0, "아래 끝은 44도")
	_done(w)
	return true


## 올려다본 채 걸으면 1.2초 뒤부터 천천히 예전 위 끝(16도 내려다봄)으로. 예전 범위에서 정한 각은 그대로
func test_걸으면_앞의_땅이_보이는_데까지() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	_stand(w, p, 0.0)
	_drag(w, 1.0)
	w.touch.stick_on = true
	w.touch.stick = Vector2(0, -0.5)
	_run(w, 1.0)
	near(_up(w), rad_to_deg(WalkThird.UP_MAX), 0.5, "손을 뗀 직후에는 그대로")
	var last := _up(w)
	var most := 0.0
	for i in 90:
		w.step(DT)
		most = maxf(most, last - _up(w))
		last = _up(w)
	ok(most / DT < 60.0, "1초에 60도보다 천천히 (%.0f)" % (most / DT))
	ok(_up(w) < 0.0, "지평선 아래로 돌아옴 (%.0f도)" % _up(w))
	_stand(w, p, 0.0, 0.2)
	w._look_t = 99.0
	_run(w, 1.0)
	near(w.pitch, 0.2, 1e-5, "예전 범위 안의 각은 걸어도 그대로")
	_done(w)
	return true


## 1인칭으로 걷는 사람: 들어도 내려도 보던 각과 쪽이 그대로
func test_1인칭은_그대로() -> bool:
	var w: WalkMode = await _rig()
	w.set_first_person(true)
	var p := _open_spot(w, 9.0)
	var n := _neighbour(w, p + Vector2(1.5, -6.0))
	for pitch in [-0.6, -0.04, 0.8]:
		_stand(w, p, 0.0, pitch)
		w.set_binoc(true)
		_run(w, 1.0)
		eq(w.pitch, pitch, "들어도 그대로")
		eq(w.yaw, 0.0, "보는 쪽도 그대로")
		w.set_binoc(false)
		_run(w, 1.0)
		eq(w.pitch, pitch, "내려도 그대로")
		w.touch.stick_on = true
		w.touch.stick = Vector2(0, -0.5)
		w._look_t = 99.0
		_run(w, 0.5)
		w.touch.stick_on = false
		eq(w.pitch, pitch, "걸어도 그대로")
	eq(w.pitch_range(), Vector2(-WalkCfg.PITCH_MAX, WalkCfg.PITCH_MAX), "1인칭의 범위")
	n.get_parent().free()
	_done(w)
	return true


## 올려다본다고 이웃이 읽는 값과 바라보기가 달라지지 않음
func test_올려다봐도_이웃의_셈은_그대로() -> bool:
	var w: WalkMode = await _rig()
	var p := _open_spot(w, 9.0)
	var n := _neighbour(w, p + Vector2(0.5, -6.0))
	var got := []
	for pitch in [-0.04, WalkThird.pitch_hi(WalkThird.VIEWS.mid)]:
		w.watch.reset()
		_stand(w, p, 0.0, pitch)
		got.append([w.observer(), w.look_sp, w.look_node, w.obs_sp])
	got[0][0].erase("still")
	got[1][0].erase("still")
	eq(got[1], got[0], "observer 와 바라보기가 같음")
	n.get_parent().free()
	_done(w)
	return true
