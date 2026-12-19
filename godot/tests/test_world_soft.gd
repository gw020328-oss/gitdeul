extends TestCase
## 부드러운 빛과 풀(GD-0 look-soft). 화면 없이 값만 봄. 빛은 test_world_grade.gd 에 있음


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func test_풀_포기가_땅_빛깔을_이어받음() -> bool:
	var w := _world("stream")
	await frames(1)
	var s := w.scatter
	ok(PropLook.ground_tint("river_grass") > 0.0, "냇가 풀은 땅 빛깔을 이어받음")
	ok(PropLook.ground_tint("river_grass_b") > 0.0, "여러 꼴도 같음")
	eq(PropLook.ground_tint("glasswort"), 0.0, "붉은 퉁퉁마디는 빛깔 그대로")
	eq(PropLook.ground_tint("oak_tree"), 0.0, "나무는 그대로")
	var avg := s._avg_color("river_grass")
	ok(avg.g > avg.r, "풀 그물의 고른 빛깔은 초록")
	var n := 0
	for p in [Vector3(1.0, 0.0, 2.0), Vector3(-6.0, 0.0, 3.5), Vector3(8.0, 0.0, -5.0)]:
		var g := w.terrain.color_at_u(p.x / Terrain.U, p.z / Terrain.U)
		var c := s._ground_tinted("river_grass", Color(1, 1, 1), p, PropLook.ground_tint("river_grass"))
		var before := avg
		var after := Color(avg.r * c.r, avg.g * c.g, avg.b * c.b)
		ok(_dist(after, g) < _dist(before, g), "놓인 자리의 땅 빛깔 쪽으로 %s" % p)
		n += 1
	eq(n, 3, "세 자리")
	return true


func test_풀은_밑동_그늘이_옅고_법선이_위로() -> bool:
	var w := _world("stream")
	await frames(1)
	var m := w.scatter.meshes["river_grass"].surface_get_material(0) as ShaderMaterial
	ok(m != null, "물건 셰이더")
	if m != null:
		ok(float(m.get_shader_parameter("ao")) <= PropLook.GRASS_AO + 0.0001, "밑동 그늘이 옅음")
		ok(float(m.get_shader_parameter("ground_n")) > 0.0, "법선을 위로 기울임")
	var t := w.scatter.meshes["willow"].surface_get_material(0) as ShaderMaterial
	if t != null:
		ok(float(t.get_shader_parameter("soft_n")) > 0.0, "버드나무 잎 덩이는 둥글게 빛을 받음")
	return true
