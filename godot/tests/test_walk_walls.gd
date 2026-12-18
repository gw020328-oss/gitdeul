extends TestCase
## 구조물의 벽과 기둥(WalkWalls). 12월 7일 보고: 탐조대를 걸어서 통과함.
## 탐조대는 앞벽(판을 보는 쪽)과 옆벽을 지나가지 못하고 트인 뒤로만 들어감. 안에 들면 관측 규칙(hide, observer.hide)은 그대로.
## 처음 자리에서 누른 곳으로 걷기로 탐조대 안까지 감. 들녘의 울타리, 볏단, 솟대, 푯말과 정자의 기둥도 막음.
## 정자 마루 위에서는 눈높이가 마루만큼 올라감. 화면 없이 돎.

const DT := 1.0 / 30.0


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
	if zid == "coast":
		var dl := Cfg.num("dayLen")
		world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)  # 첫날 한낮, 썰물
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.to_spawn()
	w.nav.reset()
	w.nav.build_all()
	return w


func _done(w: WalkMode, zid: String) -> void:
	for a in ["move_forward", "run"]:
		Input.action_release(a)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	if zid != "field":
		Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


## from 에서 to 쪽으로 sec 초 곧장 걸음(키). [탐조대 안에 든 장면 수, 앞벽 안쪽으로 넘은 가장 깊은 거리]
func _walk_at(w: WalkMode, from: Vector2, to: Vector2, sec: float) -> int:
	w.stop_route()
	w.pos = from
	var d := (to - from).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.04
	var inside := 0
	Input.action_press("move_forward")
	for i in int(sec / DT):
		w.step(DT)
		if w.hide != "":
			inside += 1
	Input.action_release("move_forward")
	return inside


func _hide_walls(zid: String) -> bool:
	var w: WalkMode = await _rig(zid)
	var walls: WalkWalls = w.body.walls
	walls.rebuild()
	var hides: Array = w.world.hide_spots()
	ok(hides.size() >= 1, "%s: 탐조대가 있음 (%d)" % [zid, hides.size()])
	eq(int(walls.by_name.get("bird_hide", 0)), 3 * hides.size(), "%s: 탐조대마다 벽 셋(양옆, 앞)" % zid)
	var start := w.pos
	var sides := 0
	for h: Vector2 in hides:
		var fwd := (-h).normalized()  # 앞벽이 보는 쪽(판 가운데)
		var side := Vector2(-fwd.y, fwd.x)
		ok(w.body.ok_spot(h.x, h.y), "%s: 탐조대 가운데에 설 수 있음" % zid)
		ok(not w.body.clear(h.x + fwd.x * 0.95, h.y + fwd.y * 0.95), "%s: 앞벽 자리는 막힘" % zid)
		ok(not w.body.clear(h.x + side.x * 1.11, h.y + side.y * 1.11), "%s: 옆벽 자리는 막힘" % zid)
		# 앞에서 곧장: 앞벽에 막힘
		var f := w.body.nearest_ok(h + fwd * 2.4)
		if f.x != INF:
			eq(_walk_at(w, f, h, 1.5), 0, "%s: 앞에서 곧장 걸으면 탐조대에 들지 못함" % zid)
			ok((w.pos - h).dot(fwd) > 0.95, "%s: 앞벽 밖에 멈춤 (%.2fm)" % [zid, (w.pos - h).dot(fwd)])
		# 옆에서 곧장: 옆벽에 막힘(옆이 설 수 있는 땅일 때)
		for sg: float in [-1.0, 1.0]:
			var s := h + side * 2.2 * sg
			if w.body.ok_spot(s.x, s.y):
				sides += 1
				eq(_walk_at(w, s, h, 1.5), 0, "%s: 옆에서 곧장 걸으면 탐조대에 들지 못함" % zid)
				ok(absf((w.pos - h).dot(side)) > 1.11, "%s: 옆벽 밖에 멈춤 (%.2fm)" % [zid, absf((w.pos - h).dot(side))])
		# 뒤(들머리)에서 곧장: 들어감
		var b := h - fwd * 2.0
		var b_ok := w.body.ok_spot(b.x, b.y)
		ok(b_ok, "%s: 탐조대 뒤(들머리) 앞에 설 수 있음" % zid)
		if b_ok:
			ok(_walk_at(w, b, h, 3.0) > 0, "%s: 뒤로 걸어 들어가면 탐조대 안 (%.2fm)" % [zid, w.pos.distance_to(h)])
		# 처음 자리에서 누른 곳으로 걷기로 탐조대 안까지
		w.pos = start
		ok(w.nav.route(start, h).size() > 0, "%s: 처음 자리에서 탐조대까지 길이 있음" % zid)
		w.walk_to(h, false)
		var through := 0
		for i in int(90.0 / DT):
			w.step(DT)
			if absf((w.pos - h).dot(side)) < 0.9 and (w.pos - h).dot(fwd) > 0.95 and (w.pos - h).dot(fwd) < 1.2:
				through += 1
			if not w.routing():
				break
		w.step(DT)
		ok(w.hide != "", "%s: 처음 자리에서 걸어서 탐조대 안에 듦 (%.2fm 남음)" % [zid, w.pos.distance_to(h)])
		ok(bool(w.observer().hide), "%s: 탐조대 안이면 observer.hide" % zid)
		eq(through, 0, "%s: 가는 길에 앞벽을 지나가지 않음" % zid)
	ok(sides >= 1, "%s: 옆에서 걸어 보기를 한 번 넘게 함 (%d)" % [zid, sides])
	_done(w, zid)
	return true


func test_들녘_탐조대는_뒤로만_드나듦() -> bool:
	return await _hide_walls("field")


func test_숲_탐조대는_뒤로만_드나듦() -> bool:
	return await _hide_walls("forest")


func test_바닷가_탐조대는_뒤로만_드나듦() -> bool:
	return await _hide_walls("coast")


func test_들녘_울타리_볏단_솟대_푯말을_막음() -> bool:
	var w: WalkMode = await _rig("field")
	var walls: WalkWalls = w.body.walls
	walls.rebuild()
	for nm in ["fence", "straw_sheaves", "straw_sheaves_b", "straw_sheaves_c", "straw_sheaves_d", "sotdae", "sign_post"]:
		ok(int(walls.by_name.get(nm, 0)) > 0, "들녘: %s 를 막음 (%d)" % [nm, int(walls.by_name.get(nm, 0))])
	var n := 0
	var open := 0
	for k in walls.grid:
		for seg in walls.grid[k]:
			var m: Vector2 = (seg[0] + seg[1]) * 0.5
			n += 1
			if w.body.clear(m.x, m.y):
				open += 1
	ok(n > 0, "막힘 조각이 있음 (%d)" % n)
	eq(open, 0, "막힘 조각 가운데는 몸이 들어가지 못함")
	print("  field 벽과 기둥: %s" % str(walls.by_name))
	_done(w, "field")
	return true


func test_정자는_기둥만_막고_가운데에_들어감() -> bool:
	var w: WalkMode = await _rig("field")
	var Z: Dictionary = Game.state.z.field
	var key := ""
	for k in Z.tiles:
		var c := WorldHex.center_k(String(k)) * Terrain.U
		if String(k) != "0,0" and w.body.ok_spot(c.x, c.y) and w.body.depth(c.x, c.y) < -0.05 and c.length() > 4.0:
			key = String(k)
			break
	ok(key != "", "정자를 놓을 마른 칸")
	Z.tiles[key] = "pavilion"
	Bus.land.emit("field", PackedStringArray([key]), true)
	await frames(2)
	var walls: WalkWalls = w.body.walls
	walls.rebuild()
	eq(int(walls.by_name.get("pavilion", 0)), 4, "정자의 기둥 넷")
	var c := WorldHex.center_k(key) * Terrain.U
	ok(w.body.ok_spot(c.x, c.y), "정자 가운데에 설 수 있음")
	w.nav.reset()
	w.nav.build_all()
	w.pos = w.body.nearest_ok(c + (Vector2.ZERO - c).normalized() * 3.5)
	w.walk_to(c, false)
	for i in int(20.0 / DT):
		w.step(DT)
		if not w.routing():
			break
	w.step(DT)
	eq(w.hide, "pavilion", "걸어서 정자 가운데에 듦 (%.2fm 남음)" % w.pos.distance_to(c))
	# 마루 위에서는 눈높이가 마루만큼 올라감(눈이 마루에 묻히지 않게)
	var g := w.body.ground(w.pos.x, w.pos.y)
	var fy := walls.floor_y(w.pos.x, w.pos.y)
	ok(fy - g > 0.25 and fy - g < 0.4, "정자 마루가 땅보다 높음 (%.2fm)" % (fy - g))
	for i in int(1.0 / DT):
		w.step(DT)
	near(w.eye_y, fy + w.cfg.eye, 0.08, "마루 위의 눈높이(1인칭 눈자리, 쌍안경을 들면 카메라가 가는 곳) = 마루 + 선 눈높이")
	ok(walls.floor_y(c.x + 3.0, c.y + 3.0) == -INF, "정자 밖은 마루가 아님")
	_done(w, "field")
	return true
