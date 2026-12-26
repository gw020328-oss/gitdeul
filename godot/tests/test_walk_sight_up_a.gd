extends TestCase
## 3인칭에서 올려다보기를 진짜 땅에서(GD-46): 들녘, 냇가. 나눠 돌릴 수 있게 구역 둘씩 파일을 나눔(test_walk_sight.gd 와 한 묶음). 화면 없이 돎.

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


## 올려다보는 각(도)
func _up(w: WalkMode) -> float:
	return rad_to_deg(asin(clampf(-w.cam.transform.basis.z.y, -1.0, 1.0)))


## 네 구역의 여러 자리와 여덟 쪽에서 올려다봄: 카메라가 땅과 물 위에 있고, 벽 속이 아니고, 올린 각이 그대로이고, 모형이 코앞에 보이지 않음
func _up_zone(zid: String) -> bool:
	var w: WalkMode = await _rig(zid)
	var spots: Array = w.world.hide_spots().duplicate()
	var fr: float = w.world.field_radius() - 1.0
	for i in 400:
		if spots.size() >= 14:
			break
		var p := Vector2.from_angle(i * 2.4) * fr * sqrt(i / 400.0 + 0.002)
		if i % 9 == 0 and w.body.ok_spot(p.x, p.y):
			spots.append(p)
	ok(spots.size() >= 8, "%s: 볼 자리 (%d)" % [zid, spots.size()])
	var low := INF
	var want := rad_to_deg(WalkThird.UP_MAX)
	for p: Vector2 in spots:
		for i in 8:
			_stand(w, p, TAU * i / 8.0)
			var head := Vector3(p.x, w.stand_y() + 1.25, p.y)
			var last := -90.0
			for k in 24:
				w.look(Vector2(0.0, -0.06), true)
				w.step(DT)
				var c := w.cam.transform.origin
				low = minf(low, c.y - w.body.ground(c.x, c.z))
				if last > 0.0:
					ok(_up(w) > last - 0.01, "%s: 올리는 동안 눈길이 도로 내려가지 않음" % zid)
				last = _up(w)
				if w.third_rig.avatar.visible:
					ok(c.distance_to(head) > WalkThird.HEAD_CLEAR, "%s: 모형이 코앞이면 숨김" % zid)
			_run(w, 0.5)
			near(_up(w), want, 0.5, "%s (%.0f, %.0f) %d도: 올린 각 그대로" % [zid, p.x, p.y, i * 45])
			var cam := w.cam.transform.origin
			for b: Dictionary in w.body.walls.cam_boxes_near(p.x, p.y, 12.0):
				ok(not WalkWalls.in_box(b, cam, 0.05), "%s: 카메라가 벽 속이 아님" % zid)
	# 하늘을 보다 드는 한 장면의 셈(나무와 집을 멀리까지 찾음)이 장면을 끊지 않음
	var t0 := Time.get_ticks_usec()
	w.set_binoc(true)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	ok(ms < 60.0, "%s: 드는 셈 %.1fms" % [zid, ms])
	print("  %s 드는 셈 %.1fms" % [zid, ms])
	ok(low > 0.3, "%s: 카메라가 땅(물)에서 0.3m 넘게 위 (%.2fm)" % [zid, low])
	print("  %s 올려다보기: 자리 %d, 가장 낮은 카메라 %.2fm" % [zid, spots.size(), low])
	_done(w, zid)
	return true


func test_올려다보기_들녘() -> bool:
	return await _up_zone("field")


func test_올려다보기_냇가() -> bool:
	return await _up_zone("stream")
