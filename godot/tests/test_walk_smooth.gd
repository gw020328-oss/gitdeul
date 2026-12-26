extends TestCase
## 3인칭 카메라가 나무, 벽, 바위, 땅 가까이에서 튀지 않음(GD-46, 12월 26일 규원이 폰에서 봄). 화면 없이 돎.
## 숲과 냇가의 가장 붐비는 자리를 막대로 지나고 그 자리에서 한 바퀴 둘러보며, 1/30초마다 카메라 속도가 바뀐 만큼을 잼.
## 고치기 전에는 여기서 2m/초 넘게 바뀐 것이 자리마다 수십 번이었음. 초당 30장면과 60장면 모두

const JERK := 2.0  # 1/30초 사이에 카메라 속도가 바뀌어도 되는 끝(m/초)
const NOD := 20.0  # 위아래로 보는 각의 빠르기가 바뀌어도 되는 끝(도/초)


func _rig(zid: String) -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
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
	w._nav_dirty()
	w.to_spawn()
	w.body.walls.rebuild()
	w.body.leaves.rebuild()
	w.nav.build_all()
	for n in w.get_tree().get_nodes_in_group(WalkWatch.ACTOR_GROUP):
		n.remove_from_group(WalkWatch.ACTOR_GROUP)
	return w


## 카메라 뒤로 지나갈 길에 나무와 벽이 많은 자리 둘. [출발, 보는 쪽]
func _busy(w: WalkMode) -> Array:
	var fr: float = w.world.field_radius() - 2.0
	var c := []
	for ix in range(-int(fr), int(fr) + 1, 3):
		for iz in range(-int(fr), int(fr) + 1, 3):
			var p := Vector2(ix, iz)
			if p.length() > fr or not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "":
				continue
			for k in 4:
				var yaw := TAU * k / 4.0
				var f := Vector2(-sin(yaw), -cos(yaw))
				if not w.nav.line_open(p, p + f * 6.0):
					continue
				var n := 0
				for t: Dictionary in w.body.leaves.crown_shapes_near(p.x, p.y, 12.0) + w.body.walls.cam_boxes_near(p.x, p.y, 10.0):
					if (t.c as Vector2).distance_to(WalkWalls.closest(t.c, p - f * 6.0, p + f * 4.0)) < float(t.r) + 0.3:
						n += 1
				c.append([n, p, yaw])
	c.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for x in c:
		if out.all(func(o): return (o[0] as Vector2).distance_to(x[1]) > 5.0):
			out.append([x[1], x[2]])
		if out.size() >= 2:
			break
	return out


## 지나고 둘러보며 잰 것: [가장 크게 바뀐 카메라 속도, 가장 크게 바뀐 각의 빠르기, 가장 가까이 당긴 거리]
func _pass(w: WalkMode, p: Vector2, yaw: float, fps: int) -> Array:
	w.stop_route()
	w.pos = p
	w.yaw = yaw
	w.pitch = -0.04
	w.third_rig.reset()
	for i in fps:
		w.step(1.0 / fps)
	w.touch.stick_on = true
	w.touch.stick = Vector2(0.0, -0.7)
	var out := [0.0, 0.0, INF]
	var at := []
	for i in int(7.5 * fps):
		if i == int(3.2 * fps):
			w.touch.stick_on = false
			w.touch.stick = Vector2.ZERO
		if i > int(3.5 * fps):
			w.yaw += TAU / 4.0 / fps  # 손으로 한 바퀴
		w.step(1.0 / fps)
		if i % (fps / 30) != 0:
			continue
		var c := w.cam.transform.origin
		# 손으로 돌린 것은 빼고 봄: 사람을 가운데로, 보는 쪽을 앞으로 둔 자리
		var rel := Basis(Vector3.UP, -w.yaw) * Vector3(c.x - w.pos.x, 0.0, c.z - w.pos.y)
		rel.y = c.y
		at.append([rel, rad_to_deg(asin(clampf(w.cam.transform.basis.z.y, -1.0, 1.0)))])
		out[2] = minf(out[2], w.third_rig.dist)
		var n := at.size()
		if n > 2:
			out[0] = maxf(out[0], (at[n - 1][0] - at[n - 2][0] * 2.0 + at[n - 3][0]).length() * 30.0)
			out[1] = maxf(out[1], absf(at[n - 1][1] - at[n - 2][1] * 2.0 + at[n - 3][1]) * 30.0)
	return out


func _smooth(zid: String) -> bool:
	var w: WalkMode = await _rig(zid)
	var spots := _busy(w)
	eq(spots.size(), 2, "%s: 붐비는 자리 둘" % zid)
	var near := INF
	for s in spots:
		for fps in [30, 60]:
			var r := _pass(w, s[0], s[1], fps)
			var tag := "%s (%.0f, %.0f) %d장면" % [zid, s[0].x, s[0].y, fps]
			ok(r[0] < JERK, "%s: 카메라가 튀지 않음 (%.2fm/초)" % [tag, r[0]])
			ok(r[1] < NOD, "%s: 보는 각이 튀지 않음 (%.1f도/초)" % [tag, r[1]])
			near = minf(near, r[2])
	ok(near < 5.0, "%s: 그 사이 가림을 피해 당겼음 (%.1fm)" % [zid, near])
	w.touch.stick_on = false
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")
	return true


func test_숲에서_튀지_않음() -> bool:
	return await _smooth("forest")


func test_냇가에서_튀지_않음() -> bool:
	return await _smooth("stream")


## 탐조대에 들어가 눈높이로 보다가 걸어 나올 때도 한 번에 제 거리까지 물러나지 않음(고치기 전에는 0.5초에 8m, 가장 빠를 때 20m/초 넘음)
func test_탐조대에_드나들_때_튀지_않음() -> bool:
	var w: WalkMode = await _rig("field")
	var h: Vector2 = w.world.hide_spots()[0]
	var b := h.normalized()  # 창은 바깥쪽을 봄
	var p := h + b * 6.0
	if not w.body.ok_spot(p.x, p.y):
		p = h - b * 6.0
	for fps in [30, 60]:
		w.stop_route()
		w.pos = p
		w.yaw = atan2(b.x, b.y)
		w.pitch = -0.04
		w.third_rig.reset()
		for i in fps:
			w.step(1.0 / fps)
		var fast := 0.0
		var seen := 0.0
		var wait := 0.0  # 머리 가까이 온 뒤 눈높이로 다 옮겨 갈 때까지(그동안 창 아래 판자가 화면을 채움)
		var close := INF  # 들어서며 가장 가까이 당긴 거리(머리에서)
		var back := 0.0  # 눈높이로 옮기기 전에 거기서 도로 물러난 만큼
		w.walk_to(h)
		for i in int(14.0 * fps):
			if i == int(9.0 * fps):
				w.walk_to(p)
			var was := w.cam.transform.origin
			w.step(1.0 / fps)
			fast = maxf(fast, was.distance_to(w.cam.transform.origin) * fps)
			seen = maxf(seen, w.hide_view.k)
			var d := w.cam.transform.origin.distance_to(Vector3(w.pos.x, w.third_rig.base_y + 1.25, w.pos.y))
			if seen < 1.0 and d < 1.5:
				wait += 1.0 / fps
			if seen == 0.0:
				close = minf(close, d)
				back = maxf(back, d - close)
		eq(seen, 1.0, "%d장면: 눈높이로 옮겨 갔음" % fps)
		eq(w.hide_view.k, 0.0, "%d장면: 다시 3인칭" % fps)
		ok(back < 0.6, "%d장면: 들어서며 당겼다가 도로 물러나지 않음 (%.2fm)" % [fps, back])
		ok(wait < 1.3, "%d장면: 창 아래 판자 앞에 오래 머물지 않음 (%.2f초)" % [fps, wait])
		ok(fast < 13.0, "%d장면: 카메라가 한 번에 물러나지 않음 (%.1fm/초)" % [fps, fast])
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")
	return true
