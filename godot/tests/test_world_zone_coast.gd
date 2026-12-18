extends TestCase
## 가을 바닷가 땅(바닷가 세션): 구역이 서는가, 물이 물때를 따라 오르내리는가, 물건이 놓이는가. 화면 없이.

const U := Terrain.U


func _world() -> Node:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build("coast")  # _ready 는 저장의 구역(들녘)을 지으므로 바닷가로 다시 지음
	return w


func test_바닷가_구역이_섬() -> bool:
	var w = _world()
	ok(w.zone is CoastZone, "바닷가 구역")
	eq(w.zone.fallback_from, "", "들녘으로 물러나지 않음")
	ok(w.zone.replaces_water(), "땅의 기본 물을 대신함")
	eq(w.terrain.board_water, null, "땅의 기본 물이 없음")
	ok(w.zone_extra.get_node_or_null("TideWater") != null, "물때의 물이 있음")
	eq(w.terrain.hides.size(), 2, "탐조대 둘")
	return true


func test_물이_물때를_따름() -> bool:
	var w = _world()
	w.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0)
	w.zone.process(w, w.zone_extra, 0.0)
	var tw: TideWater = w.zone_extra.get_node("TideWater")
	near(tw.position.y, -0.115 * U, 1e-4, "썰물의 물 면")
	near(w.water_level(), -0.115 * U, 1e-4, "WorldRoot.water_level 도 같음")
	w.zone.fixed_level = Tide.level(2, 0.4 * 420.0, 420.0)
	w.zone.process(w, w.zone_extra, 0.0)
	near(tw.position.y, 0.015 * U, 1e-4, "밀물의 물 면")
	var sh: ShaderMaterial = w.terrain.material
	near(float(sh.get_shader_parameter("water_level")), 0.015 * U, 1e-4, "땅 셰이더의 물높이")
	return true


func test_갯골은_늘_물_갯벌은_드나듦() -> bool:
	var w = _world()
	var zr: float = w.terrain.zone_r
	var cx := CoastField.creek_x1(0.0, zr)
	var creek: float = w.terrain.sample_u(cx, 0.0)
	var flat: float = w.terrain.sample_u(-(zr + 1.0), 0.0)
	var low := Tide.level(1, 0.4 * 420.0, 420.0)
	var high := Tide.level(2, 0.4 * 420.0, 420.0)
	ok(creek < low, "갯골은 썰물에도 물밑 %f < %f" % [creek, low])
	ok(flat > low, "갯벌은 썰물에 드러남 %f > %f" % [flat, low])
	ok(flat < high, "갯벌은 밀물에 잠김 %f < %f" % [flat, high])
	return true


func test_걷는_빠르기() -> bool:
	var w = _world()
	w.zone.fixed_level = 0.015
	var zr: float = w.terrain.zone_r
	eq(w.field_pace(-(w.terrain.field_r - 0.5) * U, 0.0), 0.0, "바다 끝은 못 감")
	var dn := WorldHex.center_k("3,-3") * U  # 처음 땅의 모래 언덕
	near(w.field_pace(dn.x, dn.y), 1.0, 1e-6, "마른 언덕은 그대로")
	eq(w.field_pace(0.0, 0.0), 0.0, "가운데 갯골은 깊어 못 들어감")
	var pace: float = w.zone.walk_pace(w.terrain, CoastField.creek_x1(0.0, zr), 0.0)
	eq(pace, 0.0, "깊은 갯골은 못 들어감")
	return true


func test_물건이_놓임() -> bool:
	var w = _world()
	var sc: Scatter = w.scatter
	var by := {}
	for k in sc.cell_items:
		for it in sc.cell_items[k]:
			by[it[0]] = by.get(it[0], 0) + 1
	ok(by.get("crab_hole", 0) > 0, "게 구멍이 놓임")
	ok(by.get("saltwort", 0) > 0, "칠면초가 놓임")
	ok(by.get("farm_frame", 0) > 0, "양식장 틀이 놓임")
	ok(w.zone.seal_spots.size() == 2, "물범 바위 둘")
	var n := 0
	for k in w.zone.crab_holes:
		n += (w.zone.crab_holes[k] as Array).size()
	ok(n > 5, "게 구멍 자리가 G6에게 감: %d" % n)
	return true


func test_먼_풍경() -> bool:
	var w = _world()
	var f: CoastFar = w.zone_extra.get_node("CoastFar")
	ok(f.tris > 1000, "먼 산과 섬이 있음")
	w.set_mode("tend")
	w.zone.process(w, w.zone_extra, 0.0)
	ok(f.visible, "가꾸는 화면에서도 먼 풍경이 보임(GD-0 넓은 땅 위의 가꿀 구역)")
	w.set_mode("walk")
	w.zone.process(w, w.zone_extra, 0.0)
	ok(f.visible, "걷는 화면에서는 보임")
	return true


func test_물범_바위_자리는_x_z_방향_꼴() -> bool:
	# 이웃(actors)이 Vector3(x, z, 방향)으로 읽음. 둘째 값이 높이면 물범이 엉뚱한 자리에 눕는다
	var w = _world()
	eq(w.zone.seal_spots.size(), 2, "바위 둘")
	for rk: Vector3 in w.zone.seal_spots:
		var h: float = w.height_at(rk.x, rk.y)
		ok(h > Tide.level(1, 0.4 * 420.0, 420.0) * U, "썰물에 드러나는 높이 (%.2f m)" % h)
		ok(h < Tide.level(2, 0.4 * 420.0, 420.0) * U, "밀물에는 잠기는 높이 (%.2f m)" % h)
	return true


func test_구역을_지우면_갯벌_카메라의_화면도_지워짐() -> bool:
	# 창을 열지 않고 떠나면 떠도는 화면이 남아 확인이 오류 줄로 끝났음(GD-46)
	var before := _loose_views()
	var w := WorldRoot.new()
	tree.root.add_child(w)
	w.build("coast")
	ok(_loose_views() > before, "창을 열기 전에는 화면이 따로 있음")
	w.free()
	eq(_loose_views(), before, "구역과 함께 지워짐")
	return true


func _loose_views() -> int:
	var n := 0
	for id in Node.get_orphan_node_ids():
		if instance_from_id(id) is SubViewport:
			n += 1
	return n
