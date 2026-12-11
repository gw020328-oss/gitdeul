extends TestCase
## 봄 냇가(G12)의 땅, 물, 흩뿌림, 꽃잎, 빛. 화면 없이 셈만 봄. 냇물 셈이 웹 판과 같은지는 test_world_zone_stream_brook.gd.


func _land() -> StreamLand:
	var c := Content.new()
	return StreamLand.new(WorldHex.SQ3 * WorldHex.R * 3.5, c.vis_wl(), c.vis_h("bank"))


func test_판을_지나는_냇물() -> bool:
	var l := _land()
	var c := Content.new()
	# 판의 둔치 칸 꼭짓점이 냇물 위에 있으면 물 높이 아래로 파임
	for x in [-2.5, -1.0, 0.5, 2.0]:
		var z := l.brook.z_at(x)
		var r := l.shape_vertex(x, z, c.vis_h("bank"), StreamLooks.MEADOW)
		ok(float(r[0]) < c.vis_wl(), "판 안 x=%s 냇물 가운데는 물 아래" % x)
		ok((r[1] as Color).g < StreamLooks.MEADOW.g, "물에 잠긴 바닥은 젖은 빛")
	# 물줄기에서 먼 곳은 그대로
	var far := l.shape_vertex(0.0, 2.0, c.vis_h("bank"), StreamLooks.MEADOW)
	near(far[0], c.vis_h("bank"), 1e-9, "물에서 먼 둔치는 높이 그대로")
	eq(far[1], StreamLooks.MEADOW, "물에서 먼 둔치는 빛깔 그대로")
	# 깊은 물 칸은 이미 더 깊어서 그대로
	var pool := l.shape_vertex(0.0, l.brook.z_at(0.0), c.vis_h("pool"), StreamLooks.MEADOW)
	near(pool[0], c.vis_h("pool"), 1e-9, "깊은 물 칸은 더 파지 않음")
	return true


func test_둘레의_들() -> bool:
	var l := _land()
	var kinds := {}
	for xi in range(-40, 41):
		for zi in range(-40, 41):
			var x := xi * 0.28
			var z := zi * 0.28
			if Vector2(x, z).length() < l.zone_r + 0.5 or Vector2(x, z).length() > l.field_r:
				continue
			l.field_at(x, z)
			kinds[l.fo_kind] = kinds.get(l.fo_kind, 0) + 1
			ok(l.fo_h > -1.0 and l.fo_h < 1.0, "높이가 땅 안쪽")
	for k in ["meadow", "river", "levee", "gravel", "barley", "tilled"]:
		ok(kinds.get(k, 0) > 0, "둘레에 %s 이 있음 (%s)" % [k, kinds])
	# 판 밖의 냇물 가운데는 물 아래, 둑 위는 둔치보다 높음
	l.field_at(8.0, l.brook.z_at(8.0))
	ok(l.fo_h < l.wl, "판 밖 냇물도 물 아래")
	eq(l.fo_kind, "river", "판 밖 냇물")
	var lz := StreamBrook.lev_z(6.0)
	l.field_at(6.0, lz + l.lc)
	var top := l.fo_h
	ok(l.fo_path > 0.5, "둑 위는 길")
	l.field_at(6.0, lz + l.lc - 0.9)
	ok(top > l.fo_h + 0.05, "둑은 둔치보다 높음")
	return true


func test_배치() -> bool:
	var l := _land()
	eq(l.hides.size(), 2, "수중 카메라 자리 둘(탐조대 규칙을 씀)")
	eq(l.cams.size(), 2, "카메라 둘")
	for c: Dictionary in l.cams:
		var st: Vector2 = c.stand
		var wa: Vector2 = c.water
		ok(st.distance_to(WorldHex.center_k(c.cell)) < 1.0, "카메라 자리는 그 칸 곁 %s" % st)
		var bs := l.brook.at(st.x, st.y)
		var bw := l.brook.at(wa.x, wa.y)
		ok(bs.ad > bs.hw + 0.15, "사람은 물 밖 둑에 섬")
		ok(bw.ad < bw.hw, "렌즈는 물줄기 안")
		ok(st.distance_to(wa) < 0.8, "렌즈는 사람 가까이")
	var b := l.brook.at(l.stones.x, l.stones.y)
	ok(b.rif > 0.5, "판 밖 징검다리는 여울에")
	return true


func test_물_그물과_물빛() -> bool:
	var l := _land()
	# 냇물을 가로지르는 작은 격자
	var vx := PackedFloat32Array()
	var vz := PackedFloat32Array()
	var vh := PackedFloat32Array()
	var n := 12
	for j in n:
		for i in n:
			var x := -1.0 + i * 0.18
			var z := l.brook.z_at(0.0) - 1.0 + j * 0.18
			vx.append(x)
			vz.append(z)
			vh.append(l.brook.carve(l.brook.at(x, z)))
	var tris := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			tris.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
	var m := StreamWater.build_mesh(l.brook, vx, vz, vh, tris)
	ok(m != null, "물 그물이 섬")
	var arr := m.surface_get_arrays(0)
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var dmax := 0.0
	for p in uv2:
		ok(p.x >= 0.0 and p.y >= 0.0 and p.y <= 1.0, "깊이와 빠르기의 범위")
		dmax = maxf(dmax, p.x)
	near(dmax, l.brook.at(0.0, l.brook.z_at(0.0)).dc, 0.02, "가장 깊은 곳은 냇물 가운데 깊이")
	ok(uv[0].x > 0.5, "흐르는 쪽이 +x")
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	near(pos[0].y, l.wl * 2.7, 1e-5, "물은 물 높이(m)에 평평")
	ok(StreamWater.build_mesh(l.brook, vx, vz, PackedFloat32Array(Array(vh).map(func(_h): return 0.1)), tris) == null, "물 없는 땅이면 그물 없음")
	var tex := StreamWater.ripple_texture()
	eq(tex.get_width(), 64, "물결 그림 64")
	var mat := StreamWater.material(false)
	eq(mat.get_shader_parameter("caustics"), 0.0, "폰 낮음은 어른거리는 빛을 끔")
	ok(mat.shader.code.contains("UV2"), "셰이더가 구운 깊이를 읽음")
	return true


func test_물고기_물빛() -> bool:
	var l := _land()
	var bed := func(_x: float, _z: float) -> float: return -0.6
	var wy := l.wl * 2.7
	var top: Dictionary = StreamWater.fish_look(l.brook, bed, 0.0, 0.0, wy - 0.05)
	var deep: Dictionary = StreamWater.fish_look(l.brook, bed, 0.0, 0.0, wy - 0.5)
	ok(top.amount < deep.amount, "깊을수록 물빛이 짙게 섞임")
	ok(deep.amount <= 0.75, "섞는 양은 0.75 넘지 않음")
	ok(top.visible and deep.visible, "0.6m 안은 보임")
	ok(not StreamWater.fish_look(l.brook, bed, 0.0, 0.0, wy - 0.8).visible, "더 깊으면 묻힘")
	near(top.room, wy + 0.6, 1e-6, "설 수 있는 물의 깊이")
	return true


func test_흩뿌림() -> bool:
	var c := Content.new()
	var l := _land()
	var tiles := TileLooks.start_tiles(c, "stream")
	var sc := StreamScatter.new(l, func(x: float, z: float) -> float:
		var b := l.brook.at(x, z)
		return minf(c.vis_h(tiles.get(WorldHex.at_k(x, z), "bank")), l.brook.carve(b)), 1.0)
	var names := {}
	var total := 0
	for k in tiles:
		var list := sc.board_cell(k, tiles[k])
		total += list.size()
		for it in list:
			names[it[0]] = names.get(it[0], 0) + 1
			ok(StreamScatter.PROPS.has(it[0]), "아는 물건 %s" % it[0])
			ok(it[1] is Transform3D and it[2] is Color, "목록 한 줄의 꼴")
	for nm in ["willow", "pebbles", "village_house", "river_grass", "stepping_stone"]:
		ok(names.get(nm, 0) > 0, "판에 %s (%s)" % [nm, names])
	ok(sc.solids.has("-2,-1"), "물가 숲의 버드나무는 걸음을 막음")
	ok(sc.perches.has("0,-1"), "버드나무에 앉는 자리")
	ok(total < 900, "판의 물건 수가 넉넉하되 많지 않음 (%d)" % total)
	var weir := sc.board_cell("0,0", "weir", {"fishway": true})
	ok(weir.any(func(it): return it[0] == "weir") and weir.any(func(it): return it[0] == "fishway"), "보와 물고기 길")
	var ring := 0
	for p in WorldHex.disk(7):
		var k := WorldHex.key(p.x, p.y)
		if not tiles.has(k):
			ring += sc.field_cell(k).size()
	ok(ring > 200, "둘레의 들에도 놓임 (%d)" % ring)
	ok(sc.extras().any(func(it): return it[0] == "stepping_stone"), "판 밖 징검다리")
	for nm in StreamScatter.props():
		var path := String(StreamScatter.props()[nm].path)
		if StreamScatter.PROPS[nm].has("path"):
			ok(ResourceLoader.exists(path), "빌려 쓰는 glb 가 있음 %s (%s)" % [nm, path])
		else:
			ok(path.ends_with(nm + ".glb"), "glb 자리 %s" % nm)
	return true


func test_꽃잎과_빛() -> bool:
	var l := _land()
	var p := StreamPetals.new()
	add_node(p)
	p.setup(l.brook, l.field_r, 0.6)
	eq(p.multimesh.instance_count, 42, "꽃잎 수는 흩뿌림 배율을 따름")
	var x0: float = p.petals[0].x
	p.step(1.0)
	ok(p.petals[0].x > x0 or p.petals[0].x < -p.span + 1.0, "꽃잎이 흐르는 쪽으로 감")
	var k := LightKeys.at(0.36, StreamLight.KEYS)
	ok((k["top"] as Color).b > (k["top"] as Color).r, "봄 낮 하늘은 푸름")
	eq(StreamLight.KEYS.size(), FieldZone.KEYS.size(), "빛 마디 수가 들녘과 같음")
	eq(StreamLight.RIDGES.size(), FieldZone.RIDGES.size(), "먼 산 겹 수가 들녘과 같음")
	return true


func _world() -> Node:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	w.zone_id = "stream"
	return add_node(w)


func test_땅에_끼운_냇가() -> bool:
	var w = _world()
	await frames(1)
	w.build("stream")  # 저장된 구역(Game.state.zone)이 앞서므로 냇가로 다시 지음
	await frames(1)
	ok(w.zone is StreamZone, "냇가 구역 객체 (%s)" % w.zone)
	eq(w.zone.fallback_from, "", "들녘으로 물러나지 않음")
	var t: Terrain = w.terrain
	var l: StreamLand = w.zone.land
	ok(t.board_water == null and t.ring_water == null, "땅의 기본 물은 짓지 않음")
	var extra: Node3D = w.zone_extra
	ok(extra.get_node_or_null("BrookBoard") != null, "판의 냇물")
	ok(extra.get_node_or_null("BrookRing") != null, "둘레의 냇물")
	ok(extra.get_node_or_null("Petals") != null, "꽃잎")
	# 냇물이 판을 가로지름: 판의 가운데 줄을 따라 물 높이 아래
	var wl_m: float = w.water_level()
	var under := 0
	for i in 21:
		var x := -10.0 + i
		var zc := l.brook.z_at(x / 2.7) * 2.7
		if w.height_at(x, zc) < wl_m:
			under += 1
	ok(under >= 20, "판과 둘레를 지나는 물줄기 (%d / 21)" % under)
	# 물에서 먼 둔치는 물 위
	ok(w.height_at(0.0, 5.0) > wl_m, "둔치는 물 위")
	# 땅이 이어짐(판 가장자리에서 둘레로)
	var prev: float = w.height_at(-30, 1.5)
	var worst := 0.0
	for i in range(1, 200):
		var h: float = w.height_at(-30 + i * 0.3, 1.5)
		worst = maxf(worst, absf(h - prev))
		prev = h
	ok(worst < 0.4, "땅이 이어짐 (가장 큰 차이 %.3fm)" % worst)
	# 물과 걷기와 물고기
	var mid := Vector2(0.0, l.brook.z_at(0.0) * 2.7)
	var wa: Dictionary = w.water_at(mid.x, mid.y)
	ok(wa.depth > 0.05, "물 깊이(m) %.3f" % wa.depth)
	var pool := WorldHex.center_k("0,0") * 2.7
	eq(w.field_pace(pool.x, pool.y), 0.0, "깊은 소에는 못 들어감")
	ok(w.field_pace(0.0, 5.0) > 0.99, "둔치는 그냥 걸음")
	var fl: Dictionary = w.zone.fish_look(mid.x, mid.y, wl_m - 0.1)
	ok(fl.has("tint") and fl.visible, "물고기 물빛")
	# 흩뿌림: 진짜 물건
	var names := {}
	for k in w.scatter.cell_items:
		for it in w.scatter.cell_items[k]:
			names[it[0]] = true
	for nm in ["willow", "pebbles", "village_house", "river_grass"]:
		ok(names.has(nm), "판에 %s (%s)" % [nm, names.keys()])
	ok(w.scatter.board_solids.get("-2,-1", []).size() > 0, "버드나무가 걸음을 막음")
	ok(w.scatter.ring_solids.size() > 0, "둘레에도 막는 것")
	# 칸 바꾸기: 둔치를 깊은 물로 바꾸면 판의 냇물이 다시 지어짐
	var before: Mesh = extra.get_node("BrookBoard").mesh
	var ms: float = w.update_cells(PackedStringArray(["1,0"]), {"1,0": "pool"})
	ok(ms < 30.0, "칸 바꾸기 %.1fms" % ms)
	var after = extra.get_node_or_null("BrookBoard")
	ok(after != null and after.mesh != before, "판의 냇물을 다시 지음")
	# 화면 오가기
	w.set_mode("walk")
	w.zone.process(w, extra, 0.5)
	ok(extra.get_node("Petals").visible, "걷는 화면에 꽃잎")
	w.set_mode("tend")
	w.zone.process(w, extra, 0.5)
	ok(not extra.get_node("Petals").visible, "가꾸는 화면에는 꽃잎 없음")
	w.set_time(0.71)
	ok(true, "때 바꾸기")
	return true


## 물에 뜨는 원앙이 오는 물가 숲 칸 곁에는 늘 냇물이 있음(12월 7일 원앙이 땅에 묻힌 일).
## 이웃(G6)이 떠 있는 새를 가까운 물로 옮겨 띄울 때 기대는 약속: 칸 가운데에서 2칸(5.4m) 안에 깊이 0.125m 넘는 물
func test_물가_숲_곁의_물() -> bool:
	var w = _world()
	await frames(1)
	w.build("stream")
	await frames(1)
	var land := ActorLand.new(w)
	var n := 0
	for k in w.terrain.tiles:
		if String(w.terrain.tiles[k]) != "bankwood":
			continue
		n += 1
		var c := WorldHex.center_k(k) * 2.7
		var wp := land.nearest_water(c, 2.0 * 2.7, 0.035 * 2.7 + 0.03, 0.27)
		ok(wp != Vector2.INF, "물가 숲 %s 곁에 물" % k)
		if wp != Vector2.INF:
			ok(land.is_water(wp.x, wp.y), "그 자리는 떠 있는 새가 뜰 물 (%s)" % k)
			ok(c.distance_to(wp) < 2.5, "물가 숲 %s 에서 물까지 %.2fm" % [k, c.distance_to(wp)])
	ok(n >= 2, "처음 판의 물가 숲 칸 %d" % n)
	return true
