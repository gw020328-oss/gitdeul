extends TestCase
## 가꾸는 화면의 땅(GD-0 넓은 땅 위의 가꿀 구역, 12월 19일). 판이 흙 덩어리로 떠 있지 않고 넓은 땅의 일부로 보이는지 값으로 봄.
## 예전 test_world_block.gd(흙 단면)를 갈음함. 그림은 tools/shots/sets.json 의 tend_land 묶음


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_가꾸는_화면도_넓은_땅() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	w.set_mode("tend")
	for nm in ["Skirt", "BaseShadow", "RimLine"]:
		ok(t.get_node_or_null(nm) == null, "흙 덩어리 몫이 없음: " + nm)
	var shown := 0
	for mi in t.ring_chunks:
		shown += 1 if mi.visible else 0
	eq(shown, t.ring_chunks.size(), "가꾸는 화면: 둘레의 땅이 다 보임")
	ok(t.board_mi.visible and w.scatter.ring_root.visible, "판과 둘레의 흩뿌림이 보임")
	ok(w.far.visible and w.scatter.far_root.visible, "PC 보통: 먼 들과 먼 숲이 보임")
	var m := t.material
	eq(float(m.get_shader_parameter("tend_on")), 1.0, "땅 셰이더가 구역 테두리와 칸의 금을 그림")
	eq(int(m.get_shader_parameter("zone_rings")), t.rings, "구역의 겹 수")
	near(float(m.get_shader_parameter("hex_r")), WorldHex.R, 1e-6, "칸의 크기는 WorldHex 와 같음")
	# 둘레 안개: 구역 밖에서 시작해 걸을 수 있는 들의 끝(먼 들이 시작하는 곳)에서 다 참
	var r0 := float(m.get_shader_parameter("tl_haze_r0"))
	var r1 := float(m.get_shader_parameter("tl_haze_r1"))
	ok(r0 > w.zone_radius(), "안개는 구역 밖에서 시작 (%.1fm, 구역 %.1fm)" % [r0, w.zone_radius()])
	ok(r1 <= t.r_in * Terrain.U and r1 > r0, "먼 들이 시작하기 전에 다 참 (%.1fm)" % r1)
	eq(float(w.far.mat.get_shader_parameter("tend_on")), 1.0, "먼 들도 같은 안개")
	eq(float(t.water_material.get_shader_parameter("tend_on")), 1.0, "물도 같은 안개")
	eq(w.env.fog_mode, Environment.FOG_MODE_DEPTH, "가꾸는 화면은 깊이 안개")
	return true


func test_걷는_화면은_그대로() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_mode("tend")
	w.set_mode("walk")
	var t := w.terrain
	eq(float(t.material.get_shader_parameter("tend_on")), 0.0, "땅 셰이더의 가꾸기 몫이 꺼짐")
	eq(float(t.material.get_shader_parameter("fade_on")), 0.0, "둘레를 지우지 않음")
	eq(float(w.far.mat.get_shader_parameter("tend_on")), 0.0, "먼 들의 안개가 꺼짐")
	eq(float(t.water_material.get_shader_parameter("tend_on")), 0.0, "물의 안개가 꺼짐")
	eq(w.env.fog_mode, Environment.FOG_MODE_EXPONENTIAL, "걷는 화면은 예전 안개")
	near(w.env.fog_density, float(w.zone.env_values().get("walk_fog", 0.0033)) * WorldRoot.GRADE["fog"], 1e-6, "안개 짙기")
	near(w.env.fog_aerial_perspective, 0.48, 1e-6, "공기 원근")
	near(w.sun.directional_shadow_max_distance, 56.0, 1e-6, "그림자 거리")
	var big := 0
	for c in w.scatter.ring_root.get_children():
		if str(c.get_meta("vis", "")) == "big":
			big += 1
			ok(c.visible, "걷는 화면: 둘레의 큰 것이 보임 " + str(c.name))
	ok(big > 0, "둘레에 큰 것이 있음 (%d)" % big)
	return true


func test_폰은_가볍게() -> bool:
	var w := _world("field")
	await frames(1)
	w.apply_quality(Quality.PHONE_MID)
	w.set_mode("tend")
	var t := w.terrain
	ok(t.ring_chunks[0].material_override == w.ring_material and w.ring_material.shader == WorldRoot.RING_SNOW_SHADER, "둘레는 가벼운 땅 셰이더(들녘은 눈 요철 한 장을 더한 것)")
	eq(float(w.ring_material.get_shader_parameter("tend_on")), 1.0, "가벼운 재질에도 가꾸는 화면의 값")
	eq(int(w.ring_material.get_shader_parameter("zone_rings")), t.rings, "겹 수가 옮겨짐")
	ok(not w.far.visible and not w.scatter.far_root.visible, "먼 들과 먼 숲은 그리지 않음")
	near(float(t.material.get_shader_parameter("tl_haze_max")), 1.0, 1e-6, "들의 끝에서 안개에 다 잠김")
	for c in w.scatter.ring_root.get_children():
		var vis := str(c.get_meta("vis", ""))
		if vis in ["small", "grass", "big"]:
			ok(not c.visible, "둘레의 작은 것과 큰 것은 숨음 " + str(c.name))
		elif c.visible:
			eq((c as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "둘레의 것은 그림자 없음 " + str(c.name))
	w.set_mode("walk")
	ok(t.ring_chunks[0].material_override == t.material, "걷는 화면: 둘레도 판과 같은 재질")
	ok(w.far.visible and w.scatter.far_root.visible, "걷는 화면: 먼 들과 먼 숲")
	var shadowed := 0
	for c in w.scatter.ring_root.get_children():
		ok(c.visible, "걷는 화면: 둘레가 다 보임 " + str(c.name))
		shadowed += 1 if (c as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
	ok(shadowed > 0, "걷는 화면: 그림자가 돌아옴 (%d)" % shadowed)
	return true


func test_둘레의_큰_것은_가꾸는_화면에서_숨음() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_mode("tend")
	var hidden := 0
	var small := 0
	for c in w.scatter.ring_root.get_children():
		if str(c.get_meta("vis", "")) == "big":
			hidden += 0 if c.visible else 1
			ok(not c.visible, "실제 크기의 큰 것은 숨음 " + str(c.name))
		elif c.visible:
			small += 1
	ok(hidden > 0 and small > 0, "큰 것 %d개 숨고 작은 것 %d개 남음" % [hidden, small])
	return true


func test_카메라를_밀면_안개도_물러남() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_mode("tend")
	w.set_tend_view(40.0)
	var near_begin := w.env.fog_depth_begin
	w.set_tend_view(70.0)
	near(w.env.fog_depth_begin - near_begin, 30.0, 1e-3, "안개는 판 너머부터")
	ok(w.env.fog_depth_end > w.env.fog_depth_begin, "끝이 시작보다 멂")
	ok(w.env.fog_density > 0.0 and w.env.fog_density < 1.0, "가장 먼 곳도 땅이 비침")
	return true


func test_바닷가와_냇가의_물은_판_밖까지() -> bool:
	var w := _world("coast")
	await frames(2)
	var tide := w.zone_extra.get_node("TideWater") as MeshInstance3D
	var tm := tide.material_override as ShaderMaterial
	for m in ["tend", "walk"]:
		w.set_mode(m)
		w.zone.process(w, w.zone_extra, 0.016)
		eq(float(tm.get_shader_parameter("cut_on")), 0.0, m + ": 바다를 판에서 자르지 않음")
	w.set_mode("tend")
	eq(float(tm.get_shader_parameter("tend_on")), 1.0, "바다도 둘레 안개")
	w.build("stream")
	await frames(1)
	var ring := w.zone_extra.get_node_or_null("BrookRing") as MeshInstance3D
	ok(ring != null, "둘레의 냇물이 있음")
	for m in ["tend", "walk"]:
		w.set_mode(m)
		w.zone.process(w, w.zone_extra, 0.016)
		ok(ring.visible, m + ": 둘레의 냇물이 보임")
	return true


func test_칸을_바꿔도_구역의_꼴은_그대로() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_mode("tend")
	var t := w.terrain
	var rings := t.rings
	w.update_cells(PackedStringArray(["3,0"]), {"3,0": "water"})
	eq(int(t.material.get_shader_parameter("zone_rings")), rings, "겹 수 그대로")
	eq(float(t.material.get_shader_parameter("tend_on")), 1.0, "가꾸는 화면 그대로")
	return true
