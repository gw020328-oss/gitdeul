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
	eq(l.hides.size(), 2, "탐조대 둘")
	for h in l.hides:
		ok(h.length() > l.zone_r and h.length() < l.field_r, "탐조대는 판 밖, 들 안 %s" % h)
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
		ok(String(StreamScatter.props()[nm].path).ends_with(nm + ".glb"), "glb 자리 %s" % nm)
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
	var k := StreamLight.at(0.36)
	ok((k["top"] as Color).b > (k["top"] as Color).r, "봄 낮 하늘은 푸름")
	eq(StreamLight.KEYS.size(), LightKeys.KEYS.size(), "빛 마디 수가 들녘과 같음")
	eq(StreamLight.RIDGES.size(), FarLand.RIDGES.size(), "먼 산 겹 수가 들녘과 같음")
	return true
