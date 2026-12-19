extends TestCase
## 화면 다듬기(12월 7일 그래픽 올리기 2: 대비와 빛깔). 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/2_대비


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_빛깔_곡선() -> bool:
	var img := WorldRoot.grade_lut().get_image()
	eq(img.get_width(), 256, "256칸")
	var prev := -1.0
	for i in 256:
		var c := img.get_pixel(i, 0)
		ok(c.g >= prev - 0.0001, "밝기가 거꾸로 가지 않음(%d)" % i)
		prev = c.g
	var mid := img.get_pixel(160, 0)
	ok(mid.r > mid.g and mid.g > mid.b, "가운데 밝기가 따뜻함")
	ok(img.get_pixel(0, 0).g < 0.01 and img.get_pixel(255, 0).g > 0.99, "검은 끝과 흰 끝은 그대로")
	ok(img.get_pixel(64, 0).g < 64.0 / 255.0, "어두운 쪽은 더 어둡게(대비)")
	return true


func test_번짐과_바닥_빛() -> bool:
	var w := _world("field")
	await frames(1)
	w.set_time(0.36)
	near(w.env.ambient_light_energy, float(w.keys_now["ae"]) * WorldRoot.GRADE["amb"], 0.0001, "바닥 빛을 줄여 그늘이 들뜨지 않음")
	ok(w.env.adjustment_color_correction is Texture2D, "빛깔 곡선이 들어감")
	w.apply_quality(Quality.PHONE_LOW)
	ok(not w.env.glow_enabled, "폰 낮음은 번짐 끔")
	w.apply_quality(Quality.PHONE_MID)
	ok(not w.env.glow_enabled, "폰 보통도 번짐 끔(GD-0 폰 단계 되돌리기. 걷는 화면의 낮, 저녁, 밤 모두 화소 차가 2 아래)")
	w.apply_quality(Quality.PC_MID)
	ok(w.env.glow_enabled, "PC 보통은 번짐 켬")
	var v := w.get_node_or_null("Vignette") as CanvasLayer
	ok(v != null, "가장자리 어둡게 층이 있음")
	if v != null:
		ok(v.layer < 1, "화면 틀(층 1) 아래")
		var r := v.get_child(0) as Control
		eq(r.mouse_filter, Control.MOUSE_FILTER_IGNORE, "누름을 받지 않음")
	return true
