extends TestCase
## 걷기(G4)를 새 세 구역(봄 냇가, 여름 숲, 가을 바닷가)의 진짜 땅에서. 화면 없이 돎.
## 물 높이를 구역에서 읽는지, 처음 자리, 키로 둘레 끝까지, 깊은 물과 구역이 막은 곳, 누른 곳으로 걷기의 길, 탐조대, 쌍안경, 눈높이의 가지.
## 바닷가는 물때로 물이 오르내려서 따로 봄(썰물에 선 갯벌이 밀물에 잠기면 걸어 나옴).
## 구역을 엶은 이 시험의 상태에서만 함(data/release.json 은 건드리지 않음).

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
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	w.set_binoc(false)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


func _face(w: WalkMode, d: Vector2) -> void:
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.04


## 키로 걸으며 매 장면 서는 자리와 눈이 맞는지 셈. [설 수 없는 자리에 선 장면 수, 눈이 잎 속에 든 장면 수]
func _walk(w: WalkMode, sec: float, run := false) -> Array:
	var bad := 0
	var in_leaf := 0
	Input.action_press("move_forward")
	if run:
		Input.action_press("run")
	for i in int(sec / DT):
		w.step(DT)
		if not w.body.can_stand(w.pos.x, w.pos.y):
			bad += 1
		if _leaf_hit(w):
			in_leaf += 1
	Input.action_release("move_forward")
	Input.action_release("run")
	return [bad, in_leaf]


func _leaf_hit(w: WalkMode) -> bool:
	for s: Vector3 in w.body.leaves.near(w.pos.x, w.pos.y):
		if Vector2(s.x, s.y).distance_to(w.pos) < s.z - 1e-3:
			return true
	return false


## from 에서 둘레 끝의 한 점까지 곧장 걸을 수 있는 쪽(그 끝점). 없으면 INF
func _clear_end(w: WalkMode, from: Vector2) -> Vector2:
	var r: float = w.world.field_radius() - 0.4
	for i in 96:
		var e := Vector2.from_angle(TAU * i / 96.0) * r
		if w.nav.line_open(from, e):
			return e
	return Vector2.INF


## 둘레의 들을 0.5m 격자로 훑음: {deep: 물인데 설 수 없는 곳, shallow: 서는 물, blocked: 구역이 막은 곳(field_pace 0)}
func _survey(w: WalkMode) -> Dictionary:
	var out := {"deep": [], "shallow": [], "blocked": 0}
	var r: float = w.world.field_radius()
	var n := int(r / 0.5)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p := Vector2(i, j) * 0.5
			if not w.world.walkable(p.x, p.y):
				continue
			var dp := w.body.depth(p.x, p.y)
			if float(w.world.field_pace(p.x, p.y)) <= 0.0:
				out.blocked += 1
			if dp > 0.0:
				if w.body.can_stand(p.x, p.y):
					out.shallow.append(p)
				else:
					out.deep.append(p)
	return out


## 깊은 곳 하나와, 그쪽을 곧장 볼 수 있는 2~5m 앞의 선 자리
func _approach(w: WalkMode, deep: Array) -> Array:
	var tries := 0
	var near_first := deep.duplicate()  # 서는 자리에서 가까운 깊은 곳부터(바다가 둘레 끝에 있으면 앞쪽 400곳은 닿을 수 없는 먼바다)
	near_first.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(w.pos) < b.distance_to(w.pos))
	for d: Vector2 in near_first:
		tries += 1
		if tries > 400:
			break
		for k in 16:
			var dir := Vector2.from_angle(TAU * k / 16.0)
			for dist in [2.0, 3.0, 4.0, 5.0]:
				var s: Vector2 = d + dir * dist
				if w.body.ok_spot(s.x, s.y) and w.body.depth(s.x, s.y) < 0.0 and w.world.hide_at(s.x, s.y) == "":
					return [s, d]
	return []


func _zone_walk(zid: String, sp_id: String) -> bool:
	var w: WalkMode = await _rig(zid)
	eq(w.zone_id, zid, "%s: 걷는 화면이 구역을 앎" % zid)
	near(w.body.water_y, float(w.world.water_level()), 1e-6, "%s: 물 높이를 구역에서 읽음 (%.3fm)" % [zid, w.body.water_y])
	var spawn := w.pos
	ok(w.body.ok_spot(spawn.x, spawn.y) and w.body.depth(spawn.x, spawn.y) < 0.0, "%s: 처음 자리는 마른 땅 (%.1f, %.1f)" % [zid, spawn.x, spawn.y])
	ok(w.active(), "%s: 걷는 조작을 받음" % zid)
	# 키로 둘레 끝까지
	var fr: float = w.world.field_radius()
	var e := _clear_end(w, spawn)
	if zid != "forest":
		ok(e.x != INF, "%s: 처음 자리에서 둘레 끝까지 막힘 없는 쪽이 있음" % zid)
	else:
		print("  forest: 처음 자리에서 둘레 끝까지 곧은 길 %s (나무가 빽빽하면 없음. 누른 곳으로 걷기로 끝까지 감)" % ("있음" if e.x != INF else "없음"))
	if e.x != INF:
		w.pos = spawn
		_face(w, (e - spawn).normalized())
		var res := _walk(w, 30.0)
		var r := w.pos.length()
		ok(r > fr - 1.5 and r < fr, "%s: 키로 둘레 끝까지 감 (%.1fm, 끝 %.1fm)" % [zid, r, fr])
		eq(res[0], 0, "%s: 걷는 내내 설 수 있는 자리" % zid)
		eq(res[1], 0, "%s: 걷는 내내 눈이 잎 밖" % zid)
	# 물
	var sv := _survey(w)
	print("  %s: 깊은 물 %d곳, 서는 물 %d곳, 구역이 막은 곳 %d곳(0.5m 격자), 눈높이 가지 %d그루(가장 넓은 %.2fm)" % [zid, sv.deep.size(), sv.shallow.size(), sv.blocked, w.body.leaves.count, w.body.leaves.widest])
	if zid != "forest":
		ok(sv.deep.size() > 0, "%s: 들어갈 수 없는 물이 있음" % zid)
	if not sv.shallow.is_empty():
		var s0: Vector2 = sv.shallow[0]
		ok(w.body.pace(s0.x, s0.y) < 1.0, "%s: 얕은 물은 느림 (%.2f배)" % [zid, w.body.pace(s0.x, s0.y)])
	var ap := _approach(w, sv.deep)
	if not sv.deep.is_empty():
		ok(ap.size() == 2, "%s: 깊은 물 앞에 설 자리" % zid)
	if ap.size() == 2:
		w.pos = ap[0]
		_face(w, (Vector2(ap[1]) - Vector2(ap[0])).normalized())
		var res2 := _walk(w, 6.0, true)
		eq(res2[0], 0, "%s: 깊은 물 쪽으로 뛰어도 물에 들어가지 않음 (멈춘 곳 %.1fm 앞)" % [zid, w.pos.distance_to(ap[1])])
		# 누른 곳으로 걷기: 깊은 물 건너편을 누르면 돌아가거나 가장 가까운 물가에 섬
		w.pos = ap[0]
		var far := Vector2(ap[1]) + (Vector2(ap[1]) - Vector2(ap[0])).normalized() * 4.0
		w.walk_to(far, false)
		var bad := 0
		for i in int(40.0 / DT):
			w.step(DT)
			if not w.body.can_stand(w.pos.x, w.pos.y):
				bad += 1
			if not w.routing():
				break
		eq(bad, 0, "%s: 깊은 물 건너편을 눌러도 물에 들지 않음" % zid)
		ok(not w.routing(), "%s: 누른 곳으로 걷기가 끝남" % zid)
	# 누른 곳으로 걷기: 처음 자리에서 맞은편 둘레 끝까지
	var opp := -spawn.normalized() if spawn.length() > 0.5 else Vector2.RIGHT
	var goal := Vector2.INF
	for k in 16:  # 맞은편부터 돌려 가며 둘레 끝에 설 수 있는 쪽을 찾음(맞은편이 바다면 다음 쪽)
		var ang := (k + 1) / 2 * (TAU / 16.0) * (1.0 if k % 2 == 1 else -1.0)
		goal = w.body.nearest_ok(opp.rotated(ang) * (fr - 1.5))
		if goal.x != INF:
			break
	ok(goal.x != INF, "%s: 맞은편 둘레 끝에 설 자리" % zid)
	if goal.x != INF:
		w.pos = spawn
		w.walk_to(goal, true)
		var bad2 := 0
		var leaf2 := 0
		for i in int(90.0 / DT):
			w.step(DT)
			if not w.body.can_stand(w.pos.x, w.pos.y):
				bad2 += 1
			if _leaf_hit(w):
				leaf2 += 1
			if not w.routing():
				break
		ok(w.pos.distance_to(goal) < 1.2, "%s: 누른 곳(맞은편 둘레 끝)까지 걸어감 (%.1fm 남음)" % [zid, w.pos.distance_to(goal)])
		eq(bad2, 0, "%s: 누른 곳으로 걷는 내내 설 수 있는 자리" % zid)
		eq(leaf2, 0, "%s: 누른 곳으로 걷는 내내 눈이 잎 밖" % zid)
	# 탐조대
	var hides: Array = w.world.hide_spots()
	ok(hides.size() >= 1, "%s: 탐조대가 있음 (%d)" % [zid, hides.size()])
	for h: Vector2 in hides:
		ok(w.body.ok_spot(h.x, h.y), "%s: 탐조대 안에 설 수 있음 (%.1f, %.1f)" % [zid, h.x, h.y])
	if not hides.is_empty():
		var h0: Vector2 = hides[0]
		w.pos = w.body.nearest_ok(h0 + (Vector2.ZERO - h0).normalized() * 4.0)
		w.walk_to(h0, false)
		for i in int(40.0 / DT):
			w.step(DT)
			if not w.routing():
				break
		w.step(DT)
		ok(w.hide != "", "%s: 걸어서 탐조대 안에 듦 (%.2fm)" % [zid, w.pos.distance_to(h0)])
		ok(bool(w.observer().hide), "%s: 탐조대 안이면 observer.hide" % zid)
	# 쌍안경으로 멀리서(18m)
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.reset_phase()
	Game.state.z[zid].here[sp_id] = {"cell": "0,0"}
	var pair := _open_pair(w, 18.0)
	ok(pair.size() == 2, "%s: 18m 떨어진 두 자리" % zid)
	if pair.size() == 2 and Game.sim.can_record(zid, sp_id):
		var si := WalkStandIns.new()
		si.top_level = true
		w.add_child(si)
		var q: Vector2 = pair[1]
		si.add_one(sp_id, q, w.body.ground(q.x, q.y), 0.0)
		var rec0 := float(Game.state.rec[sp_id])
		w.pos = pair[0]
		_face(w, (q - w.pos).normalized())
		w.pitch = -0.05
		w.set_binoc(true)
		for i in int(4.2 / DT):
			w.step(DT)
		ok(w.fov < 20.0, "%s: 쌍안경 시야 (%.1f도)" % [zid, w.fov])
		eq(float(Game.state.rec[sp_id]), rec0 + 1.0, "%s: 쌍안경으로 18m 에서 %s 를 도감에 적음" % [zid, sp_id])
		w.set_binoc(false)
	_done(w, zid)
	return true


## 둘레에서 dist 떨어진, 둘 다 마른 땅이고 사이가 트인 두 자리
func _open_pair(w: WalkMode, dist: float) -> Array:
	for rr: float in [3.0, 6.0, 9.0, 12.0]:
		for i in 48:
			var p := Vector2.from_angle(TAU * i / 48.0) * rr
			if not w.body.ok_spot(p.x, p.y) or w.body.depth(p.x, p.y) >= 0.0 or w.world.hide_at(p.x, p.y) != "":
				continue
			for j in 24:
				var q := p + Vector2.from_angle(TAU * j / 24.0) * dist
				if w.world.walkable(q.x, q.y) and w.body.ok_spot(q.x, q.y) and w.body.depth(q.x, q.y) < 0.0 and w.nav.line_open(p, q):
					return [p, q]
	return []


func test_봄_냇가에서_걷기() -> bool:
	return await _zone_walk("stream", "mandarin")


func test_여름_숲에서_걷기() -> bool:
	return await _zone_walk("forest", "chipmunk")


func test_가을_바닷가에서_걷기() -> bool:
	return await _zone_walk("coast", "spoonbill")


func test_숲의_가지는_눈높이에서_막음() -> bool:
	var w: WalkMode = await _rig("forest")
	var lv: WalkLeaves = w.body.leaves
	lv.rebuild()
	ok(lv.count > 0, "숲의 나무에서 눈높이 가지를 읽음 (%d그루, 가장 넓은 %.2fm)" % [lv.count, lv.widest])
	var tried := 0
	for k in lv.grid:
		for s: Vector3 in lv.grid[k]:
			if s.z > 0.4 and tried < 20:
				tried += 1
				var p := Vector2(s.x, s.y) + Vector2(s.z * 0.8, 0.0)
				ok(not w.body.clear(p.x, p.y), "가지 둘레 안(%.2fm)은 막힘" % (s.z * 0.8))
	ok(tried > 0, "넓게 퍼진 가지가 있음")
	_done(w, "forest")
	return true


func test_들녘_소나무_곁에서_눈이_잎_밖() -> bool:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	var Z: Dictionary = Game.state.z.field
	Z.tiles["1,-1"] = "wood"  # 소나무 숲 칸(veg pine)
	Bus.land.emit("field", PackedStringArray(["1,-1"]), true)
	Game.set_mode(Game.MODE_WALK)
	await frames(3)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	var lv: WalkLeaves = w.body.leaves
	lv.rebuild()
	var pines := []
	for k in lv.grid:
		for s: Vector3 in lv.grid[k]:
			if w.world.tile_at(s.x, s.y) == "wood":
				pines.append(s)
	ok(pines.size() >= 3, "소나무 칸의 나무에서 눈높이 가지를 읽음 (%d그루)" % pines.size())
	if not pines.is_empty():
		var s: Vector3 = pines[0]
		ok(s.z > 0.3, "소나무 가지는 줄기(0.2m)보다 넓게 퍼짐 (%.2fm)" % s.z)
		# 소나무 쪽으로 걸어 붙어도 눈이 가지 둘레 밖에 머묾
		var c := Vector2(s.x, s.y)
		var from := w.body.nearest_ok(c + Vector2(0.0, 3.0))
		w.pos = from
		_face(w, (c - from).normalized())
		var res := _walk(w, 4.0)
		eq(res[1], 0, "소나무 쪽으로 걸어도 눈이 가지 밖")
		ok(w.pos.distance_to(c) >= s.z, "가지 둘레에서 멈춤 (%.2fm)" % w.pos.distance_to(c))
		print("  field: 소나무 %d그루, 눈높이 가지 반지름 %.2f~%.2fm, 줄기 가운데에서 %.2fm 에 멈춤" % [pines.size(), pines.map(func(v): return v.z).min(), pines.map(func(v): return v.z).max(), w.pos.distance_to(c)])
	_done(w, "field")
	return true


func test_밀물에_잠기면_걸어_나옴() -> bool:
	var w: WalkMode = await _rig("coast")
	var world = w.world
	var dl := Cfg.num("dayLen")
	var low := w.body.water_y
	# 썰물에 설 수 있고, 밀물에는 잠기는 갯벌
	var high_u := Tide.MEAN + Tide.AMP
	var cands: Array[Vector2] = []
	for i in 3000:
		var p := Vector2.from_angle(i * 2.39996) * (1.0 + 0.01 * i)
		if w.body.ok_spot(p.x, p.y):
			cands.append(p)
	world.zone.fixed_level = high_u
	w.body.sync_water()
	var spot := Vector2.INF
	for p in cands:
		if not w.body.can_stand(p.x, p.y) and w.body.nearest_ok(p, 30.0).x != INF:
			spot = p
			break
	world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)
	w.body.sync_water()
	ok(spot.x != INF, "썰물에 드러나고 밀물에 깊게 잠기는 갯벌이 있음")
	if spot.x == INF:
		_done(w, "coast")
		return true
	w.pos = spot
	w.step(DT)
	ok(w.body.can_stand(spot.x, spot.y), "썰물: 갯벌에 섬")
	world.zone.fixed_level = high_u
	w.step(DT)
	ok(w.body.water_y > low + 0.2, "밀물: 물 높이가 오름 (%.2fm 에서 %.2fm)" % [low, w.body.water_y])
	ok(not w.nav.ready, "물 높이가 바뀌어 길 찾기 격자를 다시 지음")
	ok(not w.body.can_stand(spot.x, spot.y), "밀물: 그 자리는 이제 설 수 없음")
	# 가장 가까운 설 자리 쪽으로 걸어 나옴
	var out := w.body.escape_spot()
	ok(out.x != INF, "걸어 나갈 곳이 있음 (%.1fm)" % (spot.distance_to(out) if out.x != INF else -1.0))
	if out.x != INF:
		# 물가에서 먼 쪽으로는 못 감
		w.body.move((spot - out).normalized(), 0.05)
		eq(w.pos, spot, "잠긴 자리에서 물가와 먼 쪽으로는 못 감")
		_face(w, (out - spot).normalized())
		var t := 0.0
		Input.action_press("move_forward")
		for i in int(40.0 / DT):
			w.step(DT)
			t += DT
			if w.body.can_stand(w.pos.x, w.pos.y):
				break
		Input.action_release("move_forward")
		ok(w.body.can_stand(w.pos.x, w.pos.y), "물가로 걸어 나옴 (%.1fm, %.1f초)" % [w.pos.distance_to(spot), t])
		print("  coast: 썰물 물 높이 %.2fm, 밀물 %.2fm. 잠긴 갯벌에서 %.1fm 를 %.1f초에 걸어 나옴" % [low, w.body.water_y, w.pos.distance_to(spot), t])
	_done(w, "coast")
	return true


# ---------------------------------------------------------------- 시작할 때 눈앞 (12월 7일 그림)

## 게임과 찍는 도구가 가는 길 그대로: 들녘에서 걷는 화면을 켠 뒤 구역을 바꾸고 다시 걷는 화면으로
func _start_in(zid: String) -> WalkMode:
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
	if zid != "field":
		w.pos = Vector2(5.8, -5.0)  # 들녘에서 걷던 자리
		Game.set_mode(Game.MODE_TEND)
		Game.state.z[zid].open = true
		Game.sim.set_zone(zid)
		var world = main.get_node("World")
		if str(world.zone_id) != zid:
			world.build(zid)
		if zid == "coast":
			var dl := Cfg.num("dayLen")
			world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)
		await frames(2)
		Game.set_mode(Game.MODE_WALK)
		await frames(2)
		w.switch.finish()
	w.step(0.0)
	return w


## 화면의 눈높이 띠(세로 35~70%)에서 쏜 빛줄기가 5m 안에서 줄기, 바위, 집, 눈높이 가지에 맞는 몫
func _screen_blocked(w: WalkMode, obs: Array[Vector3]) -> float:
	var vs := w.get_viewport().get_visible_rect().size
	var hit := 0
	var n := 0
	for xi in range(1, 20):
		for yi in range(7, 15):
			var sp := Vector2(vs.x * xi / 20.0, vs.y * yi / 20.0)
			var o := w.cam.project_ray_origin(sp)
			var d := w.cam.project_ray_normal(sp)
			n += 1
			if _ray_hits(w, o, d, obs):
				hit += 1
	return float(hit) / n


func _ray_hits(w: WalkMode, o: Vector3, d: Vector3, obs: Array[Vector3]) -> bool:
	var o2 := Vector2(o.x, o.z)
	var d2 := Vector2(d.x, d.z)
	var hl := d2.length()
	if hl < 1e-4:
		return false
	for s in obs:
		var c := Vector2(s.x, s.y)
		if c.distance_to(o2) - s.z > 5.0:
			continue
		# 위에서 본 빛줄기와 원이 처음 만나는 곳(빛줄기의 길이 t)
		var f := o2 - c
		var a := d2.dot(d2)
		var b := 2.0 * f.dot(d2)
		var cc := f.dot(f) - s.z * s.z
		var disc := b * b - 4.0 * a * cc
		if disc < 0.0:
			continue
		var t := (-b - sqrt(disc)) / (2.0 * a)
		if t < 0.0:
			t = 0.0 if cc < 0.0 else -1.0
		if t < 0.0 or t * hl > 5.0:
			continue
		var y := o.y + d.y * t
		var g := w.body.ground(o.x + d.x * t, o.z + d.z * t)
		if y >= g and y <= g + 1.9:
			return true
	return false


func _open_start(zid: String) -> bool:
	var w: WalkMode = await _start_in(zid)
	eq(w.zone_id, zid, "%s: 걷는 화면이 구역을 앎" % zid)
	ok(w.body.ok_spot(w.pos.x, w.pos.y) and w.body.depth(w.pos.x, w.pos.y) < 0.0, "%s: 처음 자리는 마른 땅 (%.1f, %.1f)" % [zid, w.pos.x, w.pos.y])
	var want: String = String(Game.content.zone(zid).cfg.get("spawn", "0,0"))
	var base := w.body.spawn_spot(Game.state.z[zid].tiles.keys(), want)
	ok(w.pos.distance_to(base) <= WalkView.SEARCH + 0.01, "%s: 웹 판의 처음 자리 둘레에서 시작 (%.1fm)" % [zid, w.pos.distance_to(base)])
	var obs := WalkView.obstacles(w.body)
	var old := WalkView.measure(Vector2(5.8, -5.0), atan2(5.8, -5.0), obs)
	if zid != "field":
		print("  %s: 고치기 전 자리(들녘에서 걷던 5.8, -5.0)는 가로 시야 %.0f%% 가림, 가운데 %.1fm" % [zid, float(old.blocked) * 100.0, float(old.near)])
	var m := WalkView.measure(w.pos, w.yaw, obs)
	var sb := _screen_blocked(w, obs)
	print("  %s: 시작 (%.1f, %.1f), 가로 시야 %.0f%% 가림, 가운데 가장 가까운 것 %.1fm, 화면 눈높이 띠 %.0f%% 가림" % [zid, w.pos.x, w.pos.y, float(m.blocked) * 100.0, float(m.near), sb * 100.0])
	ok(WalkView.is_open(m), "%s: 시작할 때 눈앞이 트임 (가로 시야 %.0f%% 가림, 가운데 %.1fm)" % [zid, float(m.blocked) * 100.0, float(m.near)])
	ok(sb <= 0.25, "%s: 화면 눈높이 띠에서 5m 안에 가리는 것이 4분의 1 아래 (%.0f%%)" % [zid, sb * 100.0])
	var fwd := Vector2(-sin(w.yaw), -cos(w.yaw))
	var center_ang := rad_to_deg(absf(fwd.angle_to(-w.pos))) if w.pos.length() > 0.5 else 0.0
	ok(center_ang <= 61.0, "%s: 판 가운데 쪽을 봄 (%.0f도)" % [zid, center_ang])
	if zid == "forest":
		var trees := 0
		for s in obs:
			var v := Vector2(s.x, s.y) - w.pos
			if v.length() < 15.0 and absf(rad_to_deg(fwd.angle_to(v))) < 41.0:
				trees += 1
		ok(trees >= 8, "forest: 숲답게 앞 15m 안에 나무가 보임 (%d)" % trees)
	Game.set_mode(Game.MODE_TEND)
	if zid != "field":
		Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")
	return true


func test_시작할_때_눈앞이_트임_들녘() -> bool:
	return await _open_start("field")


func test_시작할_때_눈앞이_트임_냇가() -> bool:
	return await _open_start("stream")


func test_시작할_때_눈앞이_트임_숲() -> bool:
	return await _open_start("forest")


func test_시작할_때_눈앞이_트임_바닷가() -> bool:
	return await _open_start("coast")
