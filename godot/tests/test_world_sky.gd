extends TestCase
## 하늘과 구름(12월 8일 그래픽 올리기 9). 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/9_하늘


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_구름이_천천히_흐름() -> bool:
	var w := _world("field")
	await frames(2)
	var d0 := float(w.sky_mat.get_shader_parameter("drift"))
	w._process(0.3)
	w._process(0.3)
	var d1 := float(w.sky_mat.get_shader_parameter("drift"))
	ok(d1 > d0, "구름이 흐름 (%.4f -> %.4f)" % [d0, d1])
	ok(d1 - d0 < 0.05, "천천히")
	return true


func test_하늘은_시간을_쓰지_않음() -> bool:
	# 하늘 셰이더가 TIME 을 쓰면 고도가 하늘을 매 프레임 다시 그림(폰에 무거움). 흐름은 world.gd 가 값으로 넣음
	var used := false
	for line in (load("res://world/sky.gdshader") as Shader).code.split("\n"):
		used = used or line.split("//")[0].contains("TIME")
	ok(not used, "sky.gdshader 에 TIME 없음(풀이 글 밖)")
	return true


func test_쌍안경에서만_구름을_부드럽게() -> bool:
	eq(WorldRoot.sky_zoom(52.0), 0.0, "맨눈은 예전 그대로")
	eq(WorldRoot.sky_zoom(35.0), 0.0, "3인칭도 그대로")
	eq(WorldRoot.sky_zoom(29.0), 0.0, "가꾸기도 그대로")
	eq(WorldRoot.sky_zoom(14.0), 1.0, "쌍안경은 끝까지")
	var w := _world("field")
	var cam := Camera3D.new()
	add_node(cam)
	cam.current = true
	cam.fov = 14.0
	await frames(2)
	eq(float(w.sky_mat.get_shader_parameter("zoom")), 1.0, "쌍안경이면 하늘에 들어감")
	cam.fov = 52.0
	await frames(2)
	eq(float(w.sky_mat.get_shader_parameter("zoom")), 0.0, "내리면 돌아옴")
	# 부드럽게 읽는 길은 반 크기 밉맵을 씀
	ok((load("res://assets/textures/rich/rich_cloud.png") as Texture2D).get_image().has_mipmaps(), "띠 그림에 밉맵이 있음")
	return true
