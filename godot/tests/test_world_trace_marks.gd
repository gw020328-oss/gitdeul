extends TestCase
## 규칙의 흔적과 폐비닐을 땅에 그림(world/trace_marks.gd, GD-46). 네 구역 모두에서 흔적 수만큼 그려지고 찾으면 사라짐.


func _world(zid: String) -> WorldRoot:
	Game.new_game("", "")
	if zid != "field":
		Game.state.z[zid].open = true
		Game.sim.set_zone(zid)
	var w: WorldRoot = load("res://world/world.tscn").instantiate()
	w.follow_clock = false
	w.zone_id = zid
	add_node(w)
	w.build(zid)
	return w


func _done() -> void:
	Game.state.zone = "field"
	Game.new_game("", "")


## 판 가운데 둘레의 마른 땅 몇 자리에 흔적을 놓음
func _put(w: WorldRoot, zid: String, kinds: Array) -> void:
	var Z: Dictionary = Game.state.z[zid]
	Z.traces = []
	Z.trash = []
	var keys: Array = Z.tiles.keys()
	keys.sort()
	var n := 0
	for k in keys:
		if n >= kinds.size():
			break
		if Z.tiles[k] in ["water", "house", "greenhouse", "pavilion"]:
			continue
		var c := WorldHex.center_k(k)
		Z.traces.append({"sp": "crane", "type": "passed", "what": kinds[n], "cell": k, "x": c.x, "z": c.y, "found": false})
		n += 1
	Z.trash.append({"cell": keys[0], "x": WorldHex.center_k(keys[0]).x + 0.2, "z": WorldHex.center_k(keys[0]).y, "got": false})
	Bus.objects.emit()


func test_네_구역에서_흔적_수만큼_그려지고_찾으면_사라짐() -> bool:
	for zid in ["field", "stream", "forest", "coast"]:
		var w := _world(zid)
		var tm: TraceMarks = w.trace_marks
		ok(tm != null and tm.get_parent() == w, zid + ": 땅에 붙음")
		_put(w, zid, ["footprint", "feather", "dropping"])
		eq(tm.trace_count(), 3, zid + ": 흔적 셋")
		eq(tm.trash_count(), 1, zid + ": 폐비닐 하나")
		var mk: Dictionary = tm.marks[0]
		ok(mk.ring != null, zid + ": 규칙의 흔적에는 고리")
		ok(tm.marks.filter(func(x): return x.kind == "trash" and x.ring == null).size() == 1, zid + ": 폐비닐에는 고리 없음")
		var model := (mk.node as Node3D).get_node("Model") as MeshInstance3D
		ok(model != null and model.mesh.get_surface_count() == 1, zid + ": 모형은 그물 하나(그리기 한 번)")
		ok(model.mesh.get_aabb().size.length() > 0.05, zid + ": 모형에 크기가 있음")
		var p: Vector3 = (mk.node as Node3D).position
		var t: Dictionary = Game.state.z[zid].traces[0]
		near(p.x, float(t.x) * Terrain.U, 0.01, zid + ": 흔적 자리 x")
		near(p.z, float(t.z) * Terrain.U, 0.01, zid + ": 흔적 자리 z")
		ok(p.y >= w.height_at(p.x, p.z) - 0.01, zid + ": 땅 위")
		# 찾으면 사라짐
		ok(Game.sim.find_trace(zid, 0) != null, zid + ": 찾음")
		eq(tm.trace_count(), 2, zid + ": 찾은 흔적은 그리지 않음")
		ok(Game.sim.pick_trash(zid, 0), zid + ": 주움")
		eq(tm.trash_count(), 0, zid + ": 주운 폐비닐은 그리지 않음")
		w.queue_free()
		await frames(1)
	_done()
	return true


func test_여덟_가지_모형() -> bool:
	for what in ["footprint", "feather", "dropping", "burrow", "nibble", "tower", "nest"]:
		for kind in ["bird", "mammal", "crab"]:
			var m := TraceMarks.build_model(what, kind, false, 7)
			eq(m.get_surface_count(), 1, "%s %s: 면 하나" % [what, kind])
			var tris := ForestProps.triangles(m)
			ok(tris > 0 and tris < 3000, "%s %s: 세모 %d" % [what, kind, tris])
	ok(ForestProps.triangles(TraceMarks.build_trash(3)) > 0, "폐비닐")
	return true


func test_소리는_공중의_물결_고리() -> bool:
	var w := _world("field")
	_put(w, "field", ["sound"])
	var mk: Dictionary = w.trace_marks.marks[0]
	ok((mk.node as Node3D).get_node_or_null("Sound") != null, "소리는 땅에 놓을 것이 없어 물결 판")
	ok((mk.node as Node3D).get_node_or_null("Model") == null, "모형 없음")
	ok(float(mk.top.y) > float((mk.node as Node3D).position.y) + 1.5, "돋보기는 물결 위")
	_done()
	return true


func test_흔적_둘레의_풀을_비움() -> bool:
	var w := _world("field")
	_put(w, "field", ["footprint"])
	var t: Dictionary = Game.state.z.field.traces[0]
	var k := WorldHex.at_k(float(t.x), float(t.z))
	ok(w.scatter.clearings.has(k), "흔적 칸의 풀을 비움")
	var at: Vector2 = Vector2(float(t.x), float(t.z)) * Terrain.U
	var left := 0
	for it in w.scatter.cell_items.get(k, []):
		var o: Vector3 = it[1].origin
		if Vector2(o.x, o.z).distance_to(at) < TraceMarks.CLEAR_R:
			left += 1
	eq(left, 0, "흔적 둘레에 풀이 남지 않음")
	_done()
	return true


func test_걷는_화면에서만_보임() -> bool:
	var w := _world("field")
	Bus.mode.emit(Game.MODE_TEND)
	ok(not w.trace_marks.visible, "가꾸는 화면에서는 숨김")
	Bus.mode.emit(Game.MODE_WALK)
	ok(w.trace_marks.visible, "걷는 화면에서 보임")
	Bus.mode.emit(Game.MODE_TEND)
	_done()
	return true
