extends TestCase
## 땅의 잔결과 눈 가장자리(12월 7일 그래픽 올리기 8). 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/8_땅결


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func test_잔결은_폰_낮음에서_끔() -> bool:
	var w := _world("field")
	await frames(1)
	w.apply_quality(Quality.PC_MID)
	eq(float(w.terrain.material.get_shader_parameter("grain")), 1.0, "PC 보통: 잔결")
	w.apply_quality(Quality.PHONE_LOW)
	eq(float(w.terrain.material.get_shader_parameter("grain")), 0.0, "폰 낮음: 잔결 끔")
	w.apply_quality(Quality.PC_MID)
	w.build("forest")
	ok(float(w.terrain.material.get_shader_parameter("detail")) > 1.0, "숲은 얼룩을 조금 더")
	w.build("coast")
	eq(float(w.terrain.material.get_shader_parameter("grain")), 1.0, "바닷가 땅 셰이더도 같은 값")
	return true


## 눈 잡음은 셰이더가 화소마다 셈. 꼭짓점에는 칸의 치우침만, 눈 없는 곳은 SNOW_NONE. 묻기(snow_at)는 예전 셈 그대로
func test_눈_값() -> bool:
	var w := _world("field")
	await frames(1)
	var t := w.terrain
	var none := 0
	var biased := 0
	var bad := 0
	for i in t.n:
		var v := t.vsn[i]
		if v == Terrain.SNOW_NONE:
			none += 1
		elif v > -1.5 and v < 1.0:
			biased += 1
		else:
			bad += 1
	ok(none > 0 and biased > 0, "눈 없는 곳과 눈 치우침이 둘 다 있음 (%d, %d)" % [none, biased])
	eq(bad, 0, "벗어난 값 없음")
	# 묻기: 눈 쌓인 곳이 있고 0~1
	var any := false
	for x in range(-12, 13, 2):
		for z in range(-12, 13, 2):
			var s := w.snow_at(x, z)
			ok(s >= 0.0 and s <= 1.0, "눈 0~1")
			any = any or s > 0.5
	ok(any, "판에 눈 쌓인 곳이 있음")
	return true


## 셰이더가 읽는 해시 표가 CPU 의 해시(WorldNoise._hash)와 같음. 같아야 셰이더의 눈 얼룩이 snow_at 과 같은 자리에 생김
func test_해시_표() -> bool:
	var img := WorldNoise.hash_lut().get_image()
	eq(img.get_width(), WorldNoise.HASH_LUT_N, "표의 크기")
	var worst := 0.0
	for p in [Vector2i(0, 0), Vector2i(-37, 12), Vector2i(120, -200), Vector2i(-256, 255), Vector2i(7, 3)]:
		var v := img.get_pixel(p.x + WorldNoise.HASH_LUT_O, p.y + WorldNoise.HASH_LUT_O).r
		worst = maxf(worst, absf(v - WorldNoise._hash(p.x, p.y)))
	ok(worst < 1e-6, "CPU 해시와 같음 (가장 큰 차이 %.8f)" % worst)
	return true
