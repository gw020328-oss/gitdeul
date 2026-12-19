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
	near(w.env.ambient_light_energy, float(w.keys_now["ae"]) * WorldRoot.GRADE["amb"], 0.0001, "바닥 빛의 한 빛깔 몫의 세기")
	# 부드러운 빛(GD-0 look-soft): 한낮에는 바닥 빛의 반을 한 빛깔로 받고 해를 줄임. 밤에는 예전 그대로(하늘에서만, 해 그대로)
	var zs := float(w.zone.env_values().get("soft", 1.0))
	ok(zs > 0.0 and zs < 0.5, "들녘은 부드러운 빛을 조금만 검(맑은 겨울의 또렷함) %.2f" % zs)
	near(w.env.ambient_light_sky_contribution, lerpf(1.0, WorldRoot.GRADE["amb_sky"], zs), 0.0001, "한낮은 하늘 몫을 줄임")
	near(w.sun.light_energy, float(w.keys_now["sun_energy"]) * lerpf(1.0, WorldRoot.GRADE["sun"], zs), 0.0001, "한낮은 해를 조금 줄임")
	ok(w.env.ambient_light_sky_contribution < 0.99, "한 빛깔 몫이 실제로 들어감(1 이면 고도가 ambient_light_energy 를 쓰지 않음)")
	w.set_time(0.9)
	near(w.env.ambient_light_sky_contribution, 1.0, 0.0001, "밤은 하늘에서만")
	near(w.sun.light_energy, float(w.keys_now["sun_energy"]), 0.0001, "밤은 달빛 그대로")
	var dusk := WorldRoot.soft_weight(LightKeys.at(0.74))
	ok(dusk > 0.2 and dusk < 0.7, "해 질 녘은 덜 부드럽게(긴 그림자와 금빛을 남김) %.2f" % dusk)
	w.set_time(0.36)
	ok(w.env.adjustment_color_correction is Texture2D, "빛깔 곡선이 들어감")
	# 들녘은 빛깔 곡선의 S를 따로 줌(env_values 의 curve). 어두운 쪽이 공통 곡선보다 더 어두움
	var cv := float(w.zone.env_values().get("curve", WorldRoot.GRADE["curve"]))
	ok(cv > WorldRoot.GRADE["curve"], "들녘의 빛깔 곡선이 공통보다 가파름 %.2f" % cv)
	var lut := (w.env.adjustment_color_correction as Texture2D).get_image()
	ok(lut.get_pixel(64, 0).g < WorldRoot.grade_lut().get_image().get_pixel(64, 0).g - 0.003, "들녘의 곡선이 화면에 걸림")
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
