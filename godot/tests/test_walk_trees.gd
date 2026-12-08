extends TestCase
## 나무 무리 앞에서 멈춤(WalkLeaves). 12월 8일 폰 시험(1.0.5): 새 들녘 판에서 막대를 4초 남짓 밀었더니 침엽수 덤불 속으로 들어가
## 화면이 초록 원뿔과 눈으로 가득 참. 눈 소나무의 가장 넓은 아랫가지(눈 덮인 치마)는 무릎 높이(0.25~0.6m)라 예전 띠(0.6m부터)가 빠뜨렸고,
## 가지 끝 0.23m 앞(몸 반지름)까지 다가가 눈이 가지에 닿을 듯했음.
## 여기서는 네 구역의 판에서 나무 무리마다 가운데를 향해 막대로, 키로, 누른 곳으로 걷기로 걸어 들어가 봄:
## 걷는 동안 모든 장면에서 몸이 어느 나무의 가지(땅 위 0.15~1.75m에 퍼진 모형의 꼭짓점) 끝에서도 MIN_GAP 넘게,
## 잎이 땅까지 내려온 작은 침엽수(들녘 눈 소나무)에서는 HEDGE_GAP 넘게 떨어져 있음. 폰 크기 그림: 배포_대기/GD46_고도_화면/12월8일_폰시험_고침/r1208_tree_*.
## 숲에서는 설 수 있는 땅이 처음 자리에서 거의 다 이어져 있음(나무 사이 길이 막히지 않음). 화면 없이 돎.

const DT := 1.0 / 30.0
const MIN_GAP := 0.3  # 몸 반지름(0.23m)과 가지 간격(WalkLeaves.GAP 0.2m)에서 밀어내기의 남는 몫을 뺀 것
const HEDGE_GAP := 1.1  # 잎이 땅까지 내려온 작은 침엽수(WalkLeaves.HEDGE, 들녘 눈 소나무 1.0m)에서는 이만큼
const LO := 0.15
const HI := 1.75

var trees := []  # [Vector2 줄기 자리, 가지 반지름(m), 떨어져야 할 거리(m)]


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
		world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)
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
	w.nav.reset()
	w.nav.build_all()
	_collect(w)
	return w


func _done(w: WalkMode, zid: String) -> void:
	Input.action_release("move_forward")
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	if zid != "field":
		Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


## 판(cell_items)과 둘레(MultiMesh)의 키 큰 나무: 줄기 막힘이 있는 것만. 가지 반지름은 모형의 꼭짓점에서 바로 잼(WalkLeaves 를 거치지 않음)
func _collect(w: WalkMode) -> void:
	trees.clear()
	var sc = w.world.scatter
	for k in sc.cell_items:
		for it in sc.cell_items[k]:
			var m = sc.meshes.get(String(it[0]))
			if m is Mesh:
				_tree(w, m, it[1], String(it[0]))
	for n in (sc.ring_root as Node).find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mm.instance_count == 0:
			continue
		var buf := mm.buffer
		var stride := buf.size() / mm.instance_count
		for i in mm.instance_count:
			var o := i * stride
			var b := Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10]))
			_tree(w, mm.mesh, mmi.global_transform * Transform3D(b, Vector3(buf[o + 3], buf[o + 7], buf[o + 11])), String(mmi.name).rsplit("_", true, 2)[0])


func _tree(w: WalkMode, m: Mesh, xf: Transform3D, nm: String) -> void:
	var o := Vector2(xf.origin.x, xf.origin.z)
	var trunk := false
	for s: Vector3 in w.world.solids_near(o.x, o.y):
		if s.z <= WalkLeaves.TRUNK_MAX and Vector2(s.x, s.y).distance_to(o) < WalkLeaves.TRUNK_NEAR:
			trunk = true
	if not trunk:
		return
	var sy := xf.basis.y.length()
	var side := maxf(xf.basis.x.length(), xf.basis.z.length())
	var arr_lo := INF
	var arr_hi := -INF
	var pts := PackedVector3Array()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			pts.append_array(arr[Mesh.ARRAY_VERTEX])
	for p in pts:
		arr_lo = minf(arr_lo, p.y)
		arr_hi = maxf(arr_hi, p.y)
	if pts.is_empty() or (arr_hi - arr_lo) * sy < WalkLeaves.TALL:
		return
	var r := 0.0
	for p in pts:
		var h := (p.y - arr_lo) * sy
		if h >= LO and h <= HI:
			r = maxf(r, Vector2(p.x, p.z).length() * side)
	trees.append([o, r, HEDGE_GAP if WalkLeaves.HEDGE.has(nm) else MIN_GAP])


## 나무마다 (가지 끝까지의 거리 - 떨어져야 할 거리)의 가장 작은 값. 0 아래면 너무 가까움
func _gap(p: Vector2) -> float:
	var best := INF
	for t in trees:
		var o: Vector2 = t[0]
		if absf(o.x - p.x) < 4.0 and absf(o.y - p.y) < 4.0:
			best = minf(best, o.distance_to(p) - float(t[1]) - float(t[2]))
	return best


## 줄기 자리가 2m 안에 least 그루 넘게 모인 나무 무리의 가운데(들 안만, 서로 3m 넘게 떨어진 것)
func _clumps(w: WalkMode, most: int, least: int) -> Array[Vector2]:
	var fr: float = w.world.field_radius() - 1.5
	var out: Array[Vector2] = []
	for t in trees:
		var c: Vector2 = t[0]
		if c.length() > fr:
			continue
		var sum := Vector2.ZERO
		var n := 0
		for t2 in trees:
			if (t2[0] as Vector2).distance_to(c) < 2.0:
				sum += t2[0]
				n += 1
		var cc := sum / n
		var far := true
		for q in out:
			if q.distance_to(cc) < 3.0:
				far = false
		if far and n >= least:
			out.append(cc)
		if out.size() >= most:
			break
	return out


## how: "stick"(막대를 앞으로), "key"(앞으로 키), "tap"(누른 곳으로 걷기). 걷는 동안 가장 가까운 가지 끝까지의 가장 작은 거리
func _walk_in(w: WalkMode, from: Vector2, to: Vector2, how: String) -> float:
	w.stop_route()
	w.pos = from
	var d := (to - from).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.04
	if how == "stick":
		w.touch.stick_on = true
		w.touch.stick = Vector2(0.0, -1.0)
	elif how == "key":
		Input.action_press("move_forward")
	else:
		w.walk_to(to, false)
	var worst := INF
	for i in int(4.0 / DT):
		w.step(DT)
		worst = minf(worst, _gap(w.pos))
	Input.action_release("move_forward")
	w.touch.stick_on = false
	w.touch.stick = Vector2.ZERO
	w.stop_route()
	return worst


func _zone(zid: String, most: int, least := 2) -> bool:
	var w: WalkMode = await _rig(zid)
	var cs := _clumps(w, most, least)
	ok(trees.size() > 0 and cs.size() > 0, "%s: 나무 무리가 있음 (나무 %d, 무리 %d)" % [zid, trees.size(), cs.size()])
	var tries := 0
	var worst := INF
	var moved := 0
	for c in cs:
		for ang: float in [0.3, 2.4, 4.5]:
			var from := w.body.nearest_ok(c + Vector2(cos(ang), sin(ang)) * 4.0)
			if from.x == INF or from.distance_to(c) < 2.5 or from.distance_to(c) > 6.0 or _gap(from) < 0.0:
				continue
			for how in ["stick", "key", "tap"]:
				var g := _walk_in(w, from, c, how)
				tries += 1
				worst = minf(worst, g)
				if w.pos.distance_to(from) > 0.5:
					moved += 1
				if g < 0.0:
					ok(false, "%s: 무리 %s 로 %s 걸어 들기에서 떨어져야 할 거리보다 %.2fm 더 다가감" % [zid, c, how, -g])
	var hedges := 0
	for t in trees:
		if float(t[2]) == HEDGE_GAP:
			hedges += 1
	print("  %s: 나무 %d(땅까지 잎 %d), 무리 %d, 걸어 들기 %d번(움직인 것 %d), 떨어져야 할 거리에서 남은 가장 작은 값 %.2fm, 잎 막힘 %d" % [zid, trees.size(), hedges, cs.size(), tries, moved, worst, w.body.leaves.count])
	ok(tries >= 3, "%s: 걸어 들기를 세 번 넘게 함 (%d)" % [zid, tries])
	ok(moved >= tries / 2, "%s: 무리 쪽으로 걸어가긴 함 (%d / %d)" % [zid, moved, tries])
	ok(worst >= 0.0, "%s: 막대, 키, 누른 곳 모두 가지 끝에서 %.1fm(눈 소나무는 %.1fm) 넘게 떨어져 멈춤 (남은 가장 작은 값 %.2fm)" % [zid, MIN_GAP, HEDGE_GAP, worst])
	if zid == "field":
		ok(hedges >= 20, "field: 눈 소나무를 땅까지 잎이 내려온 침엽수로 봄 (%d)" % hedges)
	if zid == "forest":
		w.to_spawn()
		_connected(w)
	_done(w, zid)
	return true


## 숲: 들 안의 설 수 있는 칸(0.5m) 가운데 처음 자리에서 이어진 몫
func _connected(w: WalkMode) -> void:
	var fr: float = w.world.field_radius()
	var start := w.nav.to_cell(w.pos)
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	while q.size() > 0:
		var c: Vector2i = q.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n):
				continue
			var p := w.nav.to_world(n)
			if p.length() > fr or not w.body.ok_spot(p.x, p.y):
				continue
			seen[n] = true
			q.append(n)
	var total := 0
	var c0 := w.nav.to_cell(Vector2.ZERO)
	var k := int(fr / WalkNav.CELL) + 1
	for i in range(-k, k + 1):
		for j in range(-k, k + 1):
			var p := w.nav.to_world(c0 + Vector2i(i, j))
			if p.length() <= fr and w.body.ok_spot(p.x, p.y):
				total += 1
	var share := float(seen.size()) / maxf(1.0, total)
	print("  forest: 처음 자리에서 이어진 칸 %d / 설 수 있는 칸 %d (%.1f%%)" % [seen.size(), total, share * 100.0])
	ok(share >= 0.95, "forest: 설 수 있는 땅의 95%% 넘게가 처음 자리에서 이어짐 (%.1f%%)" % (share * 100.0))
	# 누른 곳으로 걷기: 처음 자리에서 들의 끝 여섯 쪽까지 길이 있음
	var routes := 0
	for i in 6:
		var a := TAU * i / 6.0
		var e := w.body.nearest_ok(Vector2(cos(a), sin(a)) * (fr - 2.0))
		if e.x != INF and w.nav.route(w.pos, e).size() > 0:
			routes += 1
	ok(routes >= 5, "forest: 처음 자리에서 들의 끝 여섯 쪽 가운데 다섯 쪽 넘게 길이 있음 (%d)" % routes)


func test_들녘_소나무_무리_앞에서_멈춤() -> bool:
	return await _zone("field", 8)


func test_숲_나무_무리_앞에서_멈추고_길은_이어짐() -> bool:
	return await _zone("forest", 10)


func test_냇가_나무_앞에서_멈춤() -> bool:
	return await _zone("stream", 6)


func test_바닷가_나무_앞에서_멈춤() -> bool:
	return await _zone("coast", 6, 1)  # 바닷가 해송은 한 그루씩 섬
