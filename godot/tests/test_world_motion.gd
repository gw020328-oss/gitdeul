extends TestCase
## 바람과 눈발(12월 7일 그래픽 올리기 3). 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/3_바람


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func _mat(w: WorldRoot, nm: String) -> Material:
	var m: Mesh = w.scatter.meshes[nm]
	return m.surface_get_material(0)


func test_풀과_나무는_흔들리고_돌은_가만히() -> bool:
	var w := _world("field")
	await frames(1)
	for nm in ["grass_tuft", "reed_clump", "snow_pine"]:
		var m := _mat(w, nm) as ShaderMaterial
		ok(m != null and m.shader == PropLook.PROP_SHADER, "%s: 물건 셰이더" % nm)
		if m != null:
			ok(float(m.get_shader_parameter("sway")) > 0.0, "%s: 바람에 흔들림" % nm)
	for nm in ["stone_small", "straw_sheaves", "farm_hut"]:
		var m := _mat(w, nm) as ShaderMaterial
		ok(m != null, "%s: 물건 셰이더" % nm)
		if m != null:
			eq(float(m.get_shader_parameter("sway")), 0.0, "%s: 움직이지 않음" % nm)
	# 갈대가 풀보다 크게 흔들림
	ok(float((_mat(w, "reed_clump") as ShaderMaterial).get_shader_parameter("sway")) > float((_mat(w, "grass_tuft") as ShaderMaterial).get_shader_parameter("sway")), "갈대가 풀보다 크게")
	return true


func test_들녘에만_눈이_옴() -> bool:
	var w := _world("field")
	await frames(1)
	ok(w.snowfall != null and w.snowfall.is_inside_tree(), "들녘은 눈발이 있음")
	eq(w.snowfall.multimesh.instance_count, Snowfall.COUNT[w.tier], "품질 단계의 송이 수")
	w.set_time(0.36)
	var day: Color = w.snowfall.mat.get_shader_parameter("tint")
	w.set_time(0.9)
	var night: Color = w.snowfall.mat.get_shader_parameter("tint")
	ok(night.get_luminance() < day.get_luminance() * 0.6, "밤의 눈송이는 어두움")
	w.apply_quality(Quality.PHONE_LOW)
	eq(w.snowfall.multimesh.instance_count, Snowfall.COUNT[Quality.PHONE_LOW], "폰 낮음은 송이가 적음")
	for zid in ["stream", "forest", "coast"]:
		w.build(zid)
		ok(w.snowfall == null and w.get_node_or_null("Snowfall") == null, "%s: 눈이 오지 않음" % zid)
	return true
