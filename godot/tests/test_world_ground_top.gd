extends TestCase
## 위에서 본 땅(GD-0, 12월 19일): 들녘의 풀 깔개, 부드러운 눈, 둥근 물가, 판 밖 너른 들, 품질 단계마다의 풀 양. 화면 없이 값만 봄


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


## 들녘만 켬. 다른 구역으로 다시 지으면 꺼지고 너른 들도 예전 셰이더
func test_들녘만_켬() -> bool:
	var w := _world("field")
	await frames(1)
	var m := w.terrain.material
	eq(float(m.get_shader_parameter("thatch")), 1.0, "들녘: 풀 깔개")
	eq(float(m.get_shader_parameter("snow_soft")), 1.0, "들녘: 부드러운 눈")
	ok(m.get_shader_parameter("straw_tex") is Texture2D, "들녘: 풀 깔개 무늬")
	eq(float(w.terrain.water_material.get_shader_parameter("shore_ice")), 1.0, "들녘: 물가 살얼음")
	var plain := w.far.get_node_or_null("Plain") as MeshInstance3D
	ok(plain != null and plain.material_override == m, "들녘: 너른 들도 땅 셰이더")
	var field_tone = m.get_shader_parameter("thatch_tone0")
	for z in ["forest", "stream", "coast"]:
		w.build(z)
		await frames(1)
		# GD-0 세 구역의 땅: 숲과 냇가는 풀 깔개를 새 풀빛으로 씀(들녘의 마른 풀빛이 아님). 바닷가는 제 땅 셰이더라 끔
		var tm := w.terrain.material
		if z == "coast":
			eq(float(tm.get_shader_parameter("thatch")), 0.0, z + ": 풀 깔개 끔")
		else:
			eq(float(tm.get_shader_parameter("thatch")), 1.0, z + ": 새 풀빛 풀 깔개")
			ok(tm.get_shader_parameter("thatch_tone0") is Vector3 and tm.get_shader_parameter("thatch_tone0") != field_tone, z + ": 풀 깔개 빛깔이 들녘과 다름")
			ok(float(tm.get_shader_parameter("zone_floor")) > 0.5, z + ": 구역의 땅 바닥")
		eq(float(w.terrain.material.get_shader_parameter("snow_soft")), 0.0, z + ": 부드러운 눈 끔")
		eq(float(w.terrain.water_material.get_shader_parameter("shore_ice")), 0.0, z + ": 살얼음 끔")
		var p2 := w.far.get_node_or_null("Plain") as MeshInstance3D
		ok(p2 == null or p2.material_override != w.terrain.material, z + ": 너른 들은 먼 들 셰이더")
	return true


## 풀밭 가운데 물 칸 하나: 가운데는 물 높이 아래로 파이고, 칸 가장자리 둘레(꼭짓점 쪽 포함)는 땅이라 물가가 둥긂.
## 칸의 규칙은 그대로(그 칸은 물 칸)
func test_둥근_물가() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	var ch := {}
	for nb in WorldHex.neighbors("0,0"):
		ch[nb] = "grass"
	t.update_cells(ch)
	# 둥근 물가는 이웃 칸의 꼭짓점도 다시 셈. 그래도 칸 하나 바꾸기는 16ms 안(test_world_build 와 같은 약속)
	var ms := t.update_cells({"0,0": "water"})
	ok(ms < 16.0, "칸 하나 바꾸기 16ms 안 (%.2fms)" % ms)
	eq(w.tile_at(0.0, 0.0), "water", "칸은 그대로 물")
	var c := WorldHex.center_k("0,0")
	ok(t.sample_u(c.x, c.y) < t.wl - 0.1, "가운데는 물 높이 아래")
	# 둘레 0.98R 열두 곳: 꼭짓점 쪽(물 칸 안)은 모두 땅, 변 쪽(이웃 땅 칸)은 둥글게 부풀어도 얕음
	var wet := 0
	var low := 0.0
	for i in 12:
		var a := deg_to_rad(30.0 * i)
		var p := c + Vector2(cos(a), sin(a)) * WorldHex.R * 0.98
		var dh := t.sample_u(p.x, p.y) - t.wl
		if WorldHex.at_k(p.x, p.y) == "0,0":
			if dh < 0.0:
				wet += 1
		else:
			low = minf(low, dh)
	eq(wet, 0, "육각 꼭짓점 여섯 곳이 모두 땅(꼭짓점까지 물이 차지 않음)")
	ok(low > -0.05, "변 바깥으로 부푼 물은 얕음 (%.3f)" % low)
	ok(t.board_water != null, "판의 물이 있음")
	return true


## 풀 무더기(grass_mat)는 품질 단계마다 줄고, 걷는 화면에서만 멀리서 눌러 사라짐
func test_풀_양과_멀리서_사라짐() -> bool:
	var w := _world("field")
	await frames(1)
	var n := {}
	for tier in [Quality.PC_MID, Quality.PHONE_MID, Quality.PHONE_LOW]:
		w.apply_quality(tier)
		var c := 0
		var mmi: MultiMeshInstance3D = w.scatter.board_mmi.get("grass_mat")
		if mmi != null:
			c += mmi.multimesh.instance_count
		for root in [w.scatter.ring_root, w.scatter.far_root]:
			for ch in root.get_children():
				if str(ch.name).begins_with("grass_mat_"):
					c += (ch as MultiMeshInstance3D).multimesh.instance_count
		n[tier] = c
	ok(n[Quality.PC_MID] > n[Quality.PHONE_MID] and n[Quality.PHONE_MID] > n[Quality.PHONE_LOW] and n[Quality.PHONE_LOW] > 0,
		"단계마다 줄어듦 (%d, %d, %d)" % [n[Quality.PC_MID], n[Quality.PHONE_MID], n[Quality.PHONE_LOW]])
	var mat := (w.scatter.meshes["grass_mat"] as Mesh).surface_get_material(0) as ShaderMaterial
	w.set_mode("walk")
	eq(float(mat.get_shader_parameter("fade_on")), 1.0, "걷는 화면: 멀리서 사라짐")
	ok(float(mat.get_shader_parameter("fade_far")) < w.scatter.vis_end["grass"], "조각이 꺼지기 전에 다 사라짐")
	w.set_mode("tend")
	eq(float(mat.get_shader_parameter("fade_on")), 0.0, "가꾸는 화면: 판 전체가 보임")
	return true
