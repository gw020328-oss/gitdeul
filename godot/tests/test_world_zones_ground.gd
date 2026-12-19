extends TestCase
## 세 구역의 땅(GD-0). 화면 없이 지은 값만 봄: 꼭짓점의 풀이 덮는 정도(알파), 가꾸는 화면에서만 서는 둘레의 나무,
## 품질 단계마다 더한 작은 것의 양, 들녘은 예전 그대로인지


func _world(zid: String, tier: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.zone_id = zid
	w.apply_quality(tier)
	return w


## 칸 가운데에 가장 가까운 꼭짓점의 빛깔(알파 = 풀이 덮는 정도)
func _vertex_at(t: Terrain, key: String) -> Color:
	var c := WorldHex.center_k(key)
	var best := -1
	var bd := 1e9
	for i in t.n:
		var d := Vector2(t.vx[i] - c.x, t.vz[i] - c.y).length_squared()
		if d < bd:
			bd = d
			best = i
	return t.vcol[best]


func test_단계마다_값() -> bool:
	for t in [Quality.PHONE_LOW, Quality.PHONE_MID, Quality.PC_LOW, Quality.PC_MID, Quality.PC_HIGH]:
		var v := WorldTier.values(t)
		ok(v.has("cover") and v.has("tend_trees"), "%s 에 cover, tend_trees" % t)
	# 폰은 땅 위의 것을 더하지 않음(그리기와 세모를 늘리지 않음), 단계가 낮을수록 적음
	eq(float(WorldTier.values(Quality.PHONE_LOW)["cover"]), 0.0, "폰 낮음 0")
	eq(float(WorldTier.values(Quality.PHONE_MID)["cover"]), 0.0, "폰 보통 0")
	ok(float(WorldTier.values(Quality.PC_LOW)["cover"]) < float(WorldTier.values(Quality.PC_MID)["cover"]), "PC 낮음이 보통보다 적음")
	ok(not bool(WorldTier.values(Quality.PHONE_MID)["tend_trees"]) and bool(WorldTier.values(Quality.PC_MID)["tend_trees"]), "가꾸는 화면 둘레 나무는 PC 보통부터")
	return true


func test_들녘은_알파를_넘기지_않음() -> bool:
	var w := _world("field", Quality.PC_MID)
	await frames(1)
	ok(not w.terrain.zone.keep_alpha(), "들녘은 keep_alpha 거짓")
	# 둘레(판 그물에 들지 않은 꼭짓점)의 알파는 예전처럼 1
	var all_one := true
	for i in range(0, w.terrain.n, 37):
		if not w.terrain.dyn[i] and w.terrain.vcol[i].a != 1.0:
			all_one = false
	ok(all_one, "들녘 둘레의 알파는 1")
	eq(w.scatter.tend_root.get_child_count(), 0, "들녘은 가꾸는 화면 둘레 나무 없음")
	return true


func test_숲_바닥() -> bool:
	var w := _world("forest", Quality.PC_MID)
	await frames(1)
	var t := w.terrain
	# 칸마다 풀이 덮는 정도가 다름: 벤 자리(풀밭) > 활엽수림 > 침엽수림
	var tiles := {"1,2": "clearing", "-2,0": "conifer", "0,1": "broadleaf"}
	for k in tiles:
		eq(str(t.tiles.get(k, "")), tiles[k], "처음 땅의 " + k)
	var a_clear := _vertex_at(t, "1,2").a
	var a_broad := _vertex_at(t, "0,1").a
	var a_conif := _vertex_at(t, "-2,0").a
	ok(a_clear > 0.7, "벤 자리는 풀이 덮음 %.2f" % a_clear)
	ok(a_conif < 0.2, "침엽수림은 솔잎 바닥 %.2f" % a_conif)
	ok(a_broad < a_clear and a_broad > a_conif, "활엽수림은 그 사이 %.2f" % a_broad)
	# 둘레: 고리 길 안쪽 풀밭은 덮이고, 숲 쪽(고리 길 바깥)은 숲 바닥
	var land: ForestLand = (t.zone as ForestZone).land
	var a := land.view_a + 1.0
	t.field_at(cos(a) * (land.rt - 0.6), sin(a) * (land.rt - 0.6))
	var in_a := t.fo_c.a
	t.field_at(cos(a) * (land.rt + 3.0), sin(a) * (land.rt + 3.0))
	var out_a := t.fo_c.a
	ok(in_a > out_a + 0.3, "길 안쪽 풀밭 %.2f, 바깥 숲 바닥 %.2f" % [in_a, out_a])
	# 걷는 규칙(길, 숲 밀도)은 그대로: 길 위는 fo_path 가 큼
	t.field_at(cos(a) * land.ring_r(a), sin(a) * land.ring_r(a))
	ok(t.fo_path > 0.5, "고리 길 위는 길")
	return true


func test_숲_가꾸는_화면의_둘레_나무() -> bool:
	var w := _world("forest", Quality.PC_MID)
	await frames(1)
	var root: Node3D = w.scatter.tend_root
	ok(root.get_child_count() > 0, "가꾸는 화면 둘레 나무의 MultiMesh 가 있음")
	# 놓는 목록은 구역에 다시 물어 봄(화면 없이는 MultiMesh 의 버퍼를 읽을 수 없음)
	var bag := {}
	w.terrain.zone.tend_extras(w.scatter, bag)
	var land: ForestLand = (w.terrain.zone as ForestZone).land
	var n := 0
	var min_r := 1e9
	var max_k := 0.0
	for k in bag:
		for it in bag[k]:
			var xf: Transform3D = it[1]
			n += 1
			min_r = minf(min_r, Vector2(xf.origin.x, xf.origin.z).length())
			max_k = maxf(max_k, xf.basis.get_scale().y)
	ok(n > 50, "가꾸는 화면 둘레 나무 %d" % n)
	# 판의 나무와 같은 배율(ForestTrees.BOARD_K 에 1.3배까지. 가장 큰 서어나무 모형 8m 로 3.4m 아래)
	ok(max_k <= ForestTrees.BOARD_K * 1.3 + 0.001, "판과 같은 크기 %.3f" % max_k)
	# 칸을 가리지 않게 판 끝에서 2.5m 넘게 떨어짐
	ok(min_r > w.board_extent() + 2.5, "가장 가까운 나무 %.1fm, 판 끝 %.1fm" % [min_r, w.board_extent()])
	w.set_mode("tend")
	ok(root.visible, "가꾸는 화면에서 보임")
	w.set_mode("walk")
	ok(not root.visible, "걷는 화면에서 숨김")
	# 걸을 수 있는 자리와 막힘에는 들지 않음
	var sol_before := w.scatter.ring_solids.size()
	ok(sol_before > 0 and land.zone_r > 0.0, "둘레 막힘은 예전 셈")
	var wp := _world("forest", Quality.PHONE_MID)
	await frames(1)
	eq(wp.scatter.tend_root.get_child_count(), 0, "폰은 둘레 나무 없음(그리기를 늘리지 않음)")
	return true


func test_냇가_풀과_물가() -> bool:
	var w := _world("stream", Quality.PC_MID)
	await frames(1)
	var t := w.terrain
	ok(t.zone.keep_alpha(), "냇가는 풀이 덮는 정도를 넘김")
	# 둔치는 풀이 덮고 여울과 깊은 물(물에 잠긴 바닥)은 풀이 없음
	var bank := ""
	for k in t.tiles:
		if t.tiles[k] == "bank" and WorldHex.dist_k(k) == 2:
			bank = k
			break
	var a_bank := _vertex_at(t, bank).a
	ok(a_bank > 0.5, "둔치 %s 풀 %.2f" % [bank, a_bank])
	eq(_vertex_at(t, "0,0").a, 0.0, "깊은 물 바닥은 풀 없음")
	# 물가: 물줄기 가장자리 바로 바깥은 안쪽 들보다 풀이 적음(자갈과 젖은 흙)
	var z: StreamZone = t.zone
	var land := z.land
	var x0 := land.zone_r + 3.0
	var b := land.brook.at(x0, land.brook.z_at(x0))
	var zc := land.brook.z_at(x0)
	var n_edge := 0.0
	var n_far := 0.0
	for i in 12:
		var x := x0 + i * 0.17
		var bb := land.brook.at(x, land.brook.z_at(x))
		t.field_at(x, land.brook.z_at(x) + float(bb.hw) + 0.06)
		n_edge += t.fo_c.a
		t.field_at(x, land.brook.z_at(x) + float(bb.hw) + 0.9)
		n_far += t.fo_c.a
	ok(n_edge < n_far, "물가 풀 %.2f < 들 풀 %.2f" % [n_edge / 12.0, n_far / 12.0])
	ok(b != null and zc == zc, "냇물 자리")
	return true


func test_냇가_폰은_흩뿌림이_그대로() -> bool:
	var w := _world("stream", Quality.PC_MID)
	await frames(1)
	var t := w.terrain
	var land: StreamLand = (t.zone as StreamZone).land
	var with_c := StreamScatter.new(land, t.sample_u, 0.6)
	with_c.cover = 1.0
	var no_c := StreamScatter.new(land, t.sample_u, 0.6)
	no_c.cover = 0.0
	var more := 0
	for k in t.tiles:
		var a: Array = no_c.board_cell(k, t.tiles[k])
		var b: Array = with_c.board_cell(k, t.tiles[k])
		more += b.size() - a.size()
		# 더하지 않은 것(폰)의 목록은 모두 더한 목록에 같은 자리로 있음(예전 것의 자리가 바뀌지 않음)
		var seen := {}
		for it in b:
			seen["%s|%s" % [it[0], str((it[1] as Transform3D).origin)]] = true
		var all_in := true
		for it in a:
			if not seen.has("%s|%s" % [it[0], str((it[1] as Transform3D).origin)]):
				all_in = false
		ok(all_in, "칸 %s 의 예전 것은 그대로" % k)
	ok(more > 100, "PC 는 풀과 들꽃과 물가 자갈을 더함 %d" % more)
	eq(float(WorldTier.values(Quality.PHONE_MID)["cover"]), 0.0, "폰 보통은 더하지 않음")
	return true


func test_바닷가_물_면의_금() -> bool:
	var w := _world("coast", Quality.PHONE_MID)
	await frames(1)
	var cz := w.terrain.zone as CoastZone
	var tm := cz._tide.material_override as ShaderMaterial
	# 땅 무늬는 terrain.gd 가 넣은 것을 바닷가 셰이더도 씀(새 무늬를 만들지 않음)
	ok(w.terrain.material.get_shader_parameter("ground_det") is Texture2D, "바닷가 땅에 땅 무늬")
	w.set_mode("tend")
	await frames(2)
	eq(float(tm.get_shader_parameter("tend_lines")), 1.0, "물 면이 칸의 금을 그음")
	eq(float(tm.get_shader_parameter("tend_on")), 1.0, "가꾸는 화면")
	for k in CoastZone.TEND_KEYS:
		eq(tm.get_shader_parameter(k), w.terrain.material.get_shader_parameter(k), "물 면의 %s 가 땅과 같음" % k)
	w.set_mode("walk")
	await frames(2)
	eq(float(tm.get_shader_parameter("tend_on")), 0.0, "걷는 화면에서는 금 없음")
	return true


func test_폰은_풀_깔개를_덜_읽음() -> bool:
	# 숲과 냇가는 폰의 가벼운 길에서 풀 깔개 무늬를 덜 읽음(straw_lite 0). 들녘은 예전대로(값을 넣지 않아 기본 1)
	for zid in ["forest", "stream"]:
		var w := _world(zid, Quality.PHONE_MID)
		await frames(1)
		eq(float(w.terrain.material.get_shader_parameter("straw_lite")), 0.0, "%s 의 straw_lite" % zid)
	var wf := _world("field", Quality.PHONE_MID)
	await frames(1)
	ok(wf.terrain.material.get_shader_parameter("straw_lite") == null, "들녘은 straw_lite 를 넣지 않음")
	return true


func test_폰_둘레의_눈() -> bool:
	# 눈이 없는 구역의 둘레는 예전 가벼운 셰이더 그대로(눈 요철 무늬를 읽지 않음). 들녘만 눈 요철 한 장을 더한 것
	for zid in ["forest", "stream"]:
		var w := _world(zid, Quality.PHONE_MID)
		await frames(1)
		w.set_mode("tend")
		eq(w.ring_material.shader, WorldRoot.RING_SHADER, "%s 둘레는 tend_ring" % zid)
	var wf := _world("field", Quality.PHONE_MID)
	await frames(1)
	wf.set_mode("tend")
	eq(wf.ring_material.shader, WorldRoot.RING_SNOW_SHADER, "들녘 둘레는 tend_ring_snow")
	return true
