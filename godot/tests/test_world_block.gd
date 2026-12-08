extends TestCase
## 흙 단면(12월 7일 그래픽 올리기 7). 가꾸는 화면에서 판이 두툼한 육각 덩어리로 보이는지 값으로 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/7_흙단면


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_가꾸는_화면은_흙_덩어리() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	ok(t.skirt != null and t.skirt.mesh.get_surface_count() == 1, "흙 단면 그물이 있음")
	w.set_mode("tend")
	ok(t.skirt.visible and t.base_shadow.visible, "가꾸는 화면: 흙 단면과 바닥 그늘")
	var shown := 0
	for mi in t.ring_chunks:
		shown += 1 if mi.visible else 0
	eq(shown, 0, "가꾸는 화면: 둘레의 땅은 그리지 않음")
	ok(t.board_mi.visible and t.rim_line.visible, "판과 테두리는 그대로")
	w.set_mode("walk")
	ok(not t.skirt.visible and not t.base_shadow.visible, "걷는 화면: 흙 단면 없음")
	for mi in t.ring_chunks:
		ok(mi.visible, "걷는 화면: 둘레가 다 보임")
	return true


func test_단면의_꼴() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	var arr := t.skirt.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bot := 1e9
	var outward := true
	for i in pos.size():
		bot = minf(bot, pos[i].y)
		outward = outward and Vector2(nor[i].x, nor[i].z).dot(Vector2(pos[i].x, pos[i].z)) > 0.0
	ok(outward, "법선이 모두 바깥을 봄")
	near(bot, Terrain.SKIRT_BOT * Terrain.U, 0.3, "바닥 높이(m)")
	# 윗줄은 판 그물의 바깥 꼭짓점과 같은 자리(틈이 없음): 판 높이와 견줌
	var worst := 0.0
	for i in range(0, pos.size(), 5):
		worst = maxf(worst, absf(pos[i].y - t.height_at(pos[i].x, pos[i].z)))
	ok(worst < 0.05, "윗줄이 땅에 붙음 (가장 큰 틈 %.3fm)" % worst)
	# 판의 가장자리 띠 밖까지 둘러 띠가 처마처럼 튀어나오지 않음: 단면이 구역 테두리보다 바깥에 있음
	var r_min := 1e9
	for i in pos.size():
		r_min = minf(r_min, Vector2(pos[i].x, pos[i].z).length())
	ok(r_min > t.zone_r * Terrain.U * 0.8, "단면은 판 가장자리에 있음")
	# 앞면(고도는 시계 방향)이 바깥을 봄
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var a := pos[idx[0]]
	var b := pos[idx[1]]
	var c := pos[idx[2]]
	ok((c - a).cross(b - a).dot(nor[idx[0]]) > 0.0, "앞면이 바깥")
	return true


func test_칸을_바꾸면_단면도_따라감() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	var before := t.skirt.mesh
	w.update_cells(PackedStringArray(["4,0"]), {"4,0": "water"})
	ok(t.skirt.mesh != before and t.skirt.mesh.get_surface_count() == 1, "가장자리 칸을 바꾸면 단면을 다시 지음")
	return true


func test_바닷가와_냇가의_물은_판_안만() -> bool:
	var w := _world("coast")
	await frames(2)
	var tide := w.zone_extra.get_node("TideWater") as MeshInstance3D
	var tm := tide.material_override as ShaderMaterial
	w.set_mode("tend")
	w.zone.process(w, w.zone_extra, 0.016)
	eq(float(tm.get_shader_parameter("cut_on")), 1.0, "가꾸는 화면: 바다는 판 안만")
	eq(int(tm.get_shader_parameter("cut_rings")), w.terrain.rings, "판의 겹 수")
	w.set_mode("walk")
	w.zone.process(w, w.zone_extra, 0.016)
	eq(float(tm.get_shader_parameter("cut_on")), 0.0, "걷는 화면: 바다가 다 보임")
	w.build("stream")
	await frames(1)
	var ring := w.zone_extra.get_node_or_null("BrookRing") as MeshInstance3D
	ok(ring != null, "둘레의 냇물이 있음")
	w.set_mode("tend")
	w.zone.process(w, w.zone_extra, 0.016)
	ok(not ring.visible, "가꾸는 화면: 둘레의 냇물은 숨음")
	w.set_mode("walk")
	w.zone.process(w, w.zone_extra, 0.016)
	ok(ring.visible, "걷는 화면: 둘레의 냇물이 보임")
	return true
