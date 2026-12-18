extends TestCase
## 땅 짓기(G2): 판과 둘레, 칸 바꾸기, 흩뿌림, 화면 오가기, 묻는 함수, 품질 단계.

const U := Terrain.U


func _terrain(sub: int) -> Terrain:
	var t: Terrain = add_node(Terrain.new())
	var c := Content.new()
	t.build(c, "field", TileLooks.start_tiles(c, "field"), {}, sub)
	return t


func test_판과_둘레() -> bool:
	var t := _terrain(4)
	ok(t.n > 1000, "꼭짓점이 있음")
	ok(t.board_tris.size() > 0 and t.out_idx.size() > 0, "판 그물과 둘레의 세모가 있음")
	ok(t.ring_chunks.size() >= 8 and t.ring_chunks.size() <= 16, "둘레는 조각 8~16개 (%d)" % t.ring_chunks.size())
	# 판 가운데(논)는 높이 0 둘레, 숲 칸은 그보다 높음
	near(t.height_at(0, 0), 0.0, 0.25, "가운데 논의 높이(m)")
	var wood := WorldHex.center_k("-3,1") * U
	ok(t.height_at(wood.x, wood.y) > t.height_at(0, 0), "숲은 논보다 높음")
	# 땅에 끊긴 곳이 없음: 0.3m 걸음마다 높이 차이가 0.4m 아래
	var prev := t.height_at(-30, 0)
	var worst := 0.0
	for i in range(1, 200):
		var h := t.height_at(-30 + i * 0.3, 3.0)
		worst = maxf(worst, absf(h - prev))
		prev = h
	ok(worst < 0.4, "땅이 이어짐 (가장 큰 차이 %.3fm)" % worst)
	return true


func test_칸_바꾸기() -> bool:
	var t := _terrain(5)
	var ring_meshes := []
	for mi in t.ring_chunks:
		ring_meshes.append(mi.mesh)
	var c := WorldHex.center_k("0,0") * U
	var ms := t.update_cells({"0,0": "water"})
	ok(ms < 16.0, "칸 하나 바꾸기가 16ms 안 (%.2fms)" % ms)
	ok(t.height_at(c.x, c.y) < t.wl * U, "물 칸은 물 높이 아래로 파임")
	ok(t.board_water != null, "판의 물이 생김")
	var same := true
	for i in t.ring_chunks.size():
		same = same and t.ring_chunks[i].mesh == ring_meshes[i]
	ok(same, "둘레의 조각은 다시 짓지 않음")
	t.update_cells({"0,0": "paddy"})
	near(t.height_at(c.x, c.y), 0.0, 0.25, "되돌리면 다시 논 높이")
	return true


func test_흩뿌림() -> bool:
	var t := _terrain(4)
	var s: Scatter = add_node(Scatter.new())
	s.setup(t, Quality.values(Quality.PC_MID))
	s.build_all()
	ok(s.counts.get("board", 0) > 100, "판에 흩뿌림 (%d)" % s.counts.get("board", 0))
	ok(s.counts.get("Ring", 0) > 500, "둘레에 흩뿌림 (%d)" % s.counts.get("Ring", 0))
	ok(s.board_mmi.has("farm_hut"), "집 칸에 농막")
	ok(s.board_mmi.has("snow_pine"), "숲 칸에 소나무")
	ok(not s.board_solids.get("-3,1", []).is_empty(), "숲 칸의 나무 줄기는 걸어서 못 지나감")
	# 판의 소나무는 웹 판의 크기(키 1.9~2.8m)로. 칸의 폭(2.9m)보다 크면 가꾸는 화면에서 뒤 칸을 가림
	var pines := 0
	for k in s.cell_items:
		for it in s.cell_items[k]:
			if it[0] != "snow_pine":
				continue
			pines += 1
			var hgt: float = (it[1] as Transform3D).basis.y.length() * 6.66
			ok(hgt > 1.85 and hgt < 2.9, "소나무 키 %.2fm" % hgt)
	eq(pines, 5 * 7, "숲 일곱 칸에 다섯 그루씩")
	# 숲 칸을 풀밭으로 바꾸면 그 칸의 소나무가 사라짐
	var pines_before: int = s.board_mmi["snow_pine"].multimesh.instance_count
	t.update_cells({"-3,1": "grass"})
	s.update_board(PackedStringArray(["-3,1"]))
	ok(s.board_mmi["snow_pine"].multimesh.instance_count < pines_before, "칸을 바꾸면 흩뿌림도 바뀜")
	# 폰 낮음은 덜 흩뿌림
	var s2: Scatter = add_node(Scatter.new())
	s2.setup(t, Quality.values(Quality.PHONE_LOW))
	s2.build_all()
	ok(s2.counts["Ring"] < s.counts["Ring"], "폰 낮음은 둘레의 흩뿌림이 적음")
	ok(s2.vis_end["small"] < s.vis_end["small"], "폰 낮음은 작은 것을 더 가까이서 끔")
	return true


func test_세계_뿌리() -> bool:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	await frames(1)
	var hit := []
	var on_land := func(_zid: String, keys: PackedStringArray, _all: bool) -> void: hit.append(keys)
	ok(w.terrain != null and w.scatter != null and w.far != null, "땅, 흩뿌림, 먼 땅")
	eq(w.get_node("Env").get_class(), "WorldEnvironment", "WorldEnvironment 하나")
	ok(w.walkable(0, 0), "판 가운데는 걸을 수 있음")
	ok(not w.walkable(200, 0), "들 밖은 못 걸음")
	ok(w.field_pace(w.field_radius() - 0.1, 0) < 0.4, "들의 끝에서 느려짐")
	eq(w.tile_at(0, 0), "paddy", "칸 묻기")
	for h in w.hide_spots():
		eq(w.hide_at(h.x, h.y), "hide", "탐조대 안")
	# 판으로 들어오는 둑길 위
	var t: Terrain = w.terrain
	var fz: FieldZone = w.zone
	var p := Vector2((t.zone_r + 2.0) * t.ca - fz.road_v(t.zone_r + 2.0) * t.sa, (t.zone_r + 2.0) * t.sa + fz.road_v(t.zone_r + 2.0) * t.ca) * U
	ok(w.on_path(p.x, p.y), "둑길 위는 길")
	# 화면 오가기: 두 화면 모두 먼 땅과 둘레의 흩뿌림이 보임(GD-0 넓은 땅 위의 가꿀 구역. 자세한 것은 test_world_tend_land.gd)
	w.set_mode("walk")
	ok(w.far.visible and w.scatter.ring_root.visible, "걷는 화면은 다 보임")
	w.set_mode("tend")
	ok(w.far.visible and w.scatter.ring_root.visible, "가꾸는 화면도 넓은 땅이 보임")
	eq(float(t.material.get_shader_parameter("tend_on")), 1.0, "가꾸는 화면의 구역 테두리와 칸의 금")
	# 하루의 빛
	w.set_time(0.9)
	var night: float = w.sun.light_energy
	w.set_time(0.36)
	ok(night < w.sun.light_energy * 0.5, "밤은 낮의 절반보다 어두움")
	# Bus.land 로 칸이 바뀜
	Bus.land.connect(on_land)
	Bus.land.emit("field", PackedStringArray(["1,0"]), false)
	Bus.land.disconnect(on_land)
	eq(hit.size(), 1, "알림이 감")
	return true
