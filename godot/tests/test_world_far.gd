extends TestCase
## 먼 산의 공기 원근과 햇빛 테(12월 8일 그래픽 올리기 10). 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/10_먼산


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_먼_산_재질() -> bool:
	for zid in ["field", "stream", "forest", "coast"]:
		var w := _world(zid)
		await frames(1)
		ok(w.far.mat is ShaderMaterial, "%s: 먼 산은 공기 원근 셰이더" % zid)
		w.free()
	return true


func test_때에_따라_빛깔과_테() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_time(0.36)  # 낮
	var day_rim := float(w.far.mat.get_shader_parameter("rim"))
	var day_air: Color = w.far.mat.get_shader_parameter("air_color")
	w.set_time(0.92)  # 밤
	var night_rim := float(w.far.mat.get_shader_parameter("rim"))
	var night_air: Color = w.far.mat.get_shader_parameter("air_color")
	ok(day_rim > 0.2, "낮에는 햇빛 테 (%.2f)" % day_rim)
	ok(night_rim < 0.05, "밤에는 테가 거의 없음 (%.2f)" % night_rim)
	ok(night_air.get_luminance() < day_air.get_luminance(), "밤의 공기 빛이 더 어두움")
	return true
