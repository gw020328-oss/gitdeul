extends TestCase
## test_walk_hide*.gd 셋이 함께 쓰는 차림(숨는 자리, GD-46). 시험은 없음.

const DT := 1.0 / 30.0


func _rig(zid: String = "field") -> WalkMode:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	if zid != "field":
		Game.state.z[zid].open = true
		Game.sim.set_zone(zid)
		var world = main.get_node("World")
		if str(world.zone_id) != zid:
			world.build(zid)
	main.get_node("Actors").set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.body.walls.rebuild()
	for n in w.get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		n.remove_from_group(WalkWatch.ACTOR_GROUP)
	return w


func _done(w: WalkMode) -> void:
	Input.action_release("move_back")
	w.set_binoc(false)
	w.set_first_person(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	for z in ["stream", "forest", "coast"]:
		Game.state.z[z].open = false
	Game.state.zone = "field"
	w.get_node("../..").free()  # 한 시험에서 둘째로 세우는 판이 앞 판의 이웃을 잡지 않게
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


func _dir(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func _spot(w: WalkMode, kind: String) -> Vector2:
	for s: Array in WalkHide.spots(w.world):
		if s[0] == kind:
			return s[1]
	return Vector2.INF


func _win(p: Vector2) -> float:
	return atan2(p.x, p.y)


func _enter(w: WalkMode, p: Vector2, yaw: float) -> void:
	w.pos = p + Vector2(0.0, 30.0)  # 다른 데 있다가 온 것으로
	w.step(DT)
	w.pos = p
	w.yaw = yaw
	w.pitch = -0.04
	w.still_t = 0.0
	w.third_rig.reset()
	w.watch.reset()


func _stand_in(w: WalkMode, sp: String, p: Vector2) -> Node3D:
	Game.sim.ensure_here("field", sp)
	var s := WalkStandIns.new()
	s.top_level = true
	w.add_child(s)
	return s.add_one(sp, p, w.body.ground(p.x, p.y), 0.0)


func _coming(zid: String, kind: String) -> void:
	var w: WalkMode = await _rig(zid)
	var root: ActorsRoot = w.get_node("../../Actors")
	root.throttle = false
	var h := _spot(w, kind)
	var win := _win(h)
	# 구역의 이웃을 낮에 볼 수 있는 것으로 모두 부름(머묾)
	for id in Game.content.sp:
		var sp: Dictionary = Game.content.sp[id]
		if sp.zone == zid and "day" in sp.dayPart and not Num.truthy(sp.hidden):
			Game.sim.ensure_here(zid, id)
	root.sync()
	for a in root.list:
		a.stage = 2
	await frames(1)  # 앞서 섰던 이웃이 지워지게
	var count := root.list.size()
	_enter(w, h, win)
	_run(w, 14.0)
	ok(w.hide_view.guest == null, "15초 전에는 부르지 않음")
	_run(w, 2.0)
	var g: Actor = w.hide_view.guest
	if kind == "mud_cam":
		ok(g == null, "갯벌 카메라: 새가 이미 7m 앞에 있어 부르지 않음")
	else:
		ok(g != null, "%s %s: 다가올 이웃이 있음" % [zid, kind])
	if g != null:
		var home := w.hide_view._home
		var tile := str(w.world.tile_at(home.x, home.y))
		var d0 := g.p.distance_to(w.hide_view.goal)
		var far0 := g.p.distance_to(h)
		var last := g.p
		var fast := 0.0
		for i in int(40.0 / DT):
			w.step(DT)
			root.update(DT, w.observer())
			fast = maxf(fast, g.p.distance_to(last) / DT)
			last = g.p
		ok(g.p.distance_to(w.hide_view.goal) < d0 * 0.75, "%s: 창 앞으로 옴 (%.1f -> %.1fm)" % [g.sp, d0, g.p.distance_to(w.hide_view.goal)])
		if kind != "water_cam":
			ok(g.p.distance_to(h) < far0, "%s: 숨는 자리에 가까워짐 (%.1f -> %.1fm)" % [g.sp, far0, g.p.distance_to(h)])
		print("    %s %.1f -> %.1fm" % [g.sp, far0, g.p.distance_to(h)])
		ok(fast < 1.3, "%s: 뛰지 않고 제 걸음으로 (가장 빠를 때 %.2fm/s)" % [g.sp, fast])
		if not g.move in ["swim", "shore"]:
			eq(str(w.world.tile_at(w.hide_view.goal.x, w.hide_view.goal.y)), tile, "살던 것과 같은 칸")
		eq(root.list.size(), count, "새로 생기지 않음")
		w.pos = h + _dir(win + PI) * 5.0
		_run(w, 0.2)
		eq(g.home, home, "나가면 살던 자리로")
	_done(w)
