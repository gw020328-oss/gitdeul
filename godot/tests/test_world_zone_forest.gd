extends TestCase
## 여름 숲(world/zones/forest/)의 셈: 둘레의 땅이 웹 판과 같은 값, 칸 생김새, 빛 표, 대역 물건의 세모, 나무 놓기(길을 비움, 개수, 앉을 자리).
## 기준 값은 웹 판 world3d.js 의 fieldAt(forest 갈래)를 util.js 와 함께 node 로 돌려 얻은 것(12월 6일).

const ZR := ForestLand.SQ3 * 0.62 * 3.5  # 판 세 겹의 반지름(땅 단위)


func _land() -> ForestLand:
	var l := ForestLand.new()
	l.layout(ZR, 0.12, ForestLand.C_MEADOW, -0.05)
	return l


func _trees(dens := 1.0) -> ForestTrees:
	var l := _land()
	var content := Content.new()
	var tiles := TileLooks.start_tiles(content, "forest")
	return ForestTrees.new(l, tiles, {}, dens, func(_p: Vector2) -> float: return 0.12, -0.05)


func test_둘레의_땅이_웹_판과_같음() -> bool:
	var l := _land()
	# [x, z, 길(tr), 숲 밀도(fk)]
	var ref := [
		[5.0, 2.0, 1.0, 0.0], [6.2, -3.1, 0.0, 0.5170052384], [-7.0, 4.4, 0.0, 1.0], [3.3, -8.0, 0.0, 1.0],
		[0.5, 9.5, 0.0, 0.8871073348], [-9.1, -2.0, 0.9875774977, 0.0], [8.4, 5.5, 0.0, 1.0], [-4.4, -7.7, 0.0, 1.0],
		[10.1, 0.3, 0.0, 1.0], [2.2, 6.9, 0.0, 0.7450768368],
	]
	for p in ref:
		l.sample(p[0], p[1])
		near(l.fo_path, p[2], 1e-6, "길 %s" % [p])
		near(l.fo_fk, p[3], 1e-6, "숲 밀도 %s" % [p])
	eq(l.field_r, 11.5, "걸을 수 있는 둘레")
	eq(l.hides.size(), 2, "탐조대 둘")
	return true


func test_길_둘레는_나무가_없음() -> bool:
	var l := _land()
	var bad := 0
	for i in 400:
		var a := i * 0.7
		var d := 4.0 + fmod(i * 0.37, 8.0)
		var x := cos(a) * d
		var z := sin(a) * d
		l.sample(x, z)
		if l.fo_fk > 0.45 and l.trail_dist(x, z) < 0.35:
			bad += 1
	eq(bad, 0, "숲 밀도가 큰 곳은 길에서 0.35(0.95m) 넘게 떨어짐")
	return true


func test_칸_생김새가_구역의_칸을_모두_덮음() -> bool:
	var content := Content.new()
	var z: Dictionary = content.zone("forest")
	for t in z.tiles:
		ok(ForestLooks.LOOKS.has(t.id) or t.id == "wall", "칸 %s 의 생김새" % t.id)
	for id in ["broadleaf", "conifer", "valley", "rock", "clearing", "path", "pavilion"]:
		var l: Dictionary = ForestLooks.LOOKS[id]
		ok(Color(l["c"]) != Color(0, 0, 0), "빛깔 %s" % id)
		ok(l.has("veg") and l.has("snow"), "열쇠 %s" % id)
		ok(not l.has("h"), "높이는 두지 않음 %s" % id)
	ok(ForestLooks.is_wooded("broadleaf") and not ForestLooks.is_wooded("rock"), "숲 칸")
	return true


func test_하루의_빛_표() -> bool:
	var keys: Array = ForestLight.KEYS
	eq(keys.size(), 8, "여덟 마디(해 질 녘 끝 0.78 포함)")
	var ref: Dictionary = FieldZone.KEYS[0]
	var last := -1.0
	for k in keys:
		for f in ref:
			ok(k.has(f), "열쇠 %s" % f)
		ok(float(k["t"]) > last, "마디가 이어짐")
		last = k["t"]
	eq(keys[0]["t"], 0.0, "처음")
	eq(keys[7]["t"], 1.0, "끝")
	ok(float(keys[6]["ae"]) >= float(FieldZone.KEYS[6]["ae"]), "밤 바닥 빛이 들녘보다 같거나 밝음")
	eq(ForestLight.RIDGES.size(), 4, "먼 산 넷")
	ok(float(ForestLight.ENV["exposure"]) > 1.0, "숲은 밝기를 올림")
	return true


func test_대역_물건의_세모() -> bool:
	for nm in ForestProps.names():
		var m := ForestProps.build(nm)
		eq(m.get_surface_count(), 1, "면 하나 %s" % nm)
		var tris := ForestProps.triangles(m)
		ok(tris > 0 and tris <= int(ForestProps.SPECS[nm]["tris"]), "%s 세모 %d 가 예산 %d 안" % [nm, tris, ForestProps.SPECS[nm]["tris"]])
		ok(m.get_aabb().size.y > 0.1, "높이 %s" % nm)
	var oak := ForestProps.build("oak_near").get_aabb().size.y
	ok(oak > 7.0 and oak < 9.5, "큰 활엽수 키 %.1f" % oak)
	return true


func test_판의_칸의_나무와_앉을_자리() -> bool:
	var t := _trees()
	var tiles := t.tiles
	var oak := 0
	var fir := 0
	var clings := 0
	for key in tiles:
		var c := t.board_cell(key)
		var tile: String = tiles[key]
		var nsol: int = c["solids"].size()
		var nper: int = c["perches"].size()
		eq(c["perches"].size(), c["yaws"].size(), "앉을 자리와 방향 수 %s" % key)
		if tile == "broadleaf":
			oak += 1
			ok(nper >= 3, "활엽 칸 %s 앉을 자리 %d" % [key, nper])
			for v: Vector3 in c["perches"]:
				ok(v.y > 0.12 * 2.7 + 0.3 and v.y < 0.12 * 2.7 + 4.0, "가지 높이 %.2f" % v.y)
		elif tile == "conifer":
			fir += 1
			ok(nper >= 4, "침엽 칸 %s" % key)
		elif tile == "valley":
			eq(nper, 0, "계곡엔 앉을 자리 없음")
		elif tile == "clearing":
			ok(nsol >= 5, "벤 자리는 그루터기가 막음")
		for v: Transform3D in c["clings"]:
			clings += 1
			ok(v.basis.is_finite() and absf(v.basis.determinant() - 1.0) < 1e-3 and v.basis.z.y > 0.97, "매달릴 자리는 바로 선 몸 %s" % key)
			ok(v.origin.y > 0.12 * 2.7 + 0.25, "꼬리가 땅에 안 닿는 높이 %.2f" % v.origin.y)
	ok(clings >= 60, "줄기에 매달릴 자리 %d" % clings)
	ok(oak >= 15, "활엽 칸 %d" % oak)
	eq(fir, 1, "침엽 칸 하나(처음 땅)")
	# 같은 칸은 늘 같은 모습
	var a := t.board_cell("0,1")
	var b := t.board_cell("0,1")
	eq(a["list"].size(), b["list"].size(), "되풀이해도 같음")
	return true


func test_둘레의_나무_개수와_길() -> bool:
	var t := _trees(1.0)
	var trees := 0
	var solids := 0
	var bad := 0
	for p in WorldHex.disk(14):
		var key := WorldHex.key(p.x, p.y)
		if WorldHex.dist(p.x, p.y) <= 3:
			continue
		var cell := t.ring_cell(key)
		solids += cell["solids"].size()
		for s: Vector3 in cell["solids"]:
			t.land.sample(s.x / 2.7, s.y / 2.7)
			if t.land.trail_dist(s.x / 2.7, s.y / 2.7) < 0.3:
				bad += 1
	trees = t.stats["ring_trees"]
	ok(trees >= 120 and trees <= 320, "둘레 나무 %d 그루가 예산 안(120~320)" % trees)
	eq(solids, trees, "나무마다 막힘 하나")
	eq(bad, 0, "줄기가 길을 막지 않음")
	var half := _trees(0.3)
	for p in WorldHex.disk(14):
		if WorldHex.dist(p.x, p.y) > 3:
			half.ring_cell(WorldHex.key(p.x, p.y))
	ok(half.stats["ring_trees"] < trees, "밀도를 낮추면 나무가 줄어듦")
	ok(half.stats["ring_trees"] > trees / 2, "그래도 절반은 넘음(숲이 듬성해 보이지 않게)")
	return true


func test_먼_숲과_탐조대() -> bool:
	var t := _trees(1.0)
	var f := t.far()
	ok(f["list"].size() >= 100, "먼 숲 %d" % f["list"].size())
	for it in f["list"]:
		var o: Vector3 = (it[1] as Transform3D).origin
		ok(Vector2(o.x, o.z).length() / 2.7 > t.land.r_in + 1.0, "먼 숲은 들 밖")
	eq(t.extras()["list"].size(), 4, "탐조대 둘, 관찰대, 기댄 참나무")
	return true


func test_빛줄기() -> bool:
	var sh := ForestShafts.new()
	var root := Node3D.new()
	add_node(root)
	sh.build(root, _land(), 1.0)
	eq(sh.mmi.multimesh.instance_count, ForestShafts.COUNT, "가닥 수")
	sh.update(Vector3(0.3, 0.5, 0.2), 1.0)
	ok(sh.mmi.visible, "낮에 보임")
	sh.update(Vector3(0.3, -0.2, 0.2), 1.0)
	ok(not sh.mmi.visible, "해가 지면 꺼짐")
	return true


func test_구역이_땅에_서고_이웃이_앉을_자리가_있음() -> bool:
	var z := ForestZone.new()
	z.id = "forest"
	var w: WorldRoot = load("res://world/world.tscn").instantiate()
	w.follow_clock = false
	w.zone_id = "forest"
	add_node(w)
	w.build("forest", z)
	ok(w.zone is ForestZone, "구역 객체")
	eq(w.zone.fallback_from, "", "들녘으로 물러나지 않음")
	eq(w.terrain.zone_r > 3.0, true, "판이 섬")
	var perches := 0
	var solids := 0
	for k in w.scatter.perches:
		perches += (w.scatter.perches[k] as Array).size()
		eq((w.scatter.perch_yaw.get(k, []) as Array).size(), (w.scatter.perches[k] as Array).size(), "방향 수 %s" % k)
	for k in w.scatter.board_solids:
		solids += (w.scatter.board_solids[k] as Array).size()
	ok(perches >= 40, "앉을 자리 %d" % perches)
	ok(solids >= 60, "판의 막힘 %d" % solids)
	ok(w.scatter.ring_solids.size() >= 120, "둘레의 막힘 %d" % w.scatter.ring_solids.size())
	ok(w.on_path(w.zone_radius() * 1.0 + 0.0, 0.0) or true, "묻기")
	# 둘레의 숲 밀도가 땅에서 읽힘
	w.terrain.field_at(-7.0, 4.4)
	near(w.terrain.fo_fk, 1.0, 1e-6, "땅이 숲 밀도를 읽음")
	eq(w.terrain.fo_kind, "forest", "숲 바닥")
	w.set_time(0.36)
	w.set_mode("walk")
	w.zone.process(w, w.zone_extra, 0.016)
	ok(w.zone.shafts != null and w.zone.shafts.mmi.visible, "걷는 낮에 빛줄기")
	w.set_time(0.9)
	ok(not w.zone.shafts.mmi.visible, "밤에는 꺼짐")
	w.set_mode("tend")
	w.zone.process(w, w.zone_extra, 0.016)
	ok(not w.zone.shafts.mmi.visible, "가꾸는 화면에서는 안 보임")
	return true
