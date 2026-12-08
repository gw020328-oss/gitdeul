extends TestCase
## 물(12월 7일 그래픽 올리기): 네 구역의 물이 같은 길로 물결 무늬, 깊이, 하늘빛과 해를 받는지. 화면 없이 값만 봄.
## 그림은 tools/shots 의 gfx 묶음으로 찍어 눈으로 봄(배포_대기/GD46_고도_화면/그래픽_올리기/1_물).

const U := 2.7


func test_물결_무늬() -> bool:
	var tex := WaterTex.normal_map()
	eq(tex.get_width(), WaterTex.SIZE, "물결 무늬 크기")
	var img := tex.get_image()
	ok(img.has_mipmaps(), "멀리서 지글거리지 않게 밉맵이 있음")
	# 노멀맵: 평평한 곳은 (0.5, 0.5, 1) 둘레. 기울기가 고루 있음
	var lo := 1.0
	var hi := 0.0
	for i in 64:
		var c := img.get_pixel((i * 37) % WaterTex.SIZE, (i * 53) % WaterTex.SIZE)
		lo = minf(lo, c.r)
		hi = maxf(hi, c.r)
		ok(c.b > 0.5, "노멀이 위를 봄")
	ok(hi - lo > 0.1, "물결이 있음(기울기 폭 %.2f)" % (hi - lo))
	# 같은 씨라 늘 같은 그림(찍은 그림이 바이트까지 같게)
	eq(WaterTex.normal_map().get_image().get_data(), img.get_data(), "같은 무늬")
	return true


func _world(zid: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.build(zid)
	return w


func _water_mats(w: WorldRoot) -> Array:
	var out := []
	for n in w.get_tree().get_nodes_in_group(Terrain.WATER_GROUP):
		if w.is_ancestor_of(n):
			out.append((n as GeometryInstance3D).material_override)
	return out


func test_네_구역의_물이_하늘과_해를_받음() -> bool:
	for zid in ["field", "stream", "forest", "coast"]:
		var w := _world(zid)
		await frames(1)
		var mats := _water_mats(w)
		ok(not mats.is_empty(), "%s: 물이 물 무리에 듦" % zid)
		w.set_time(0.36)
		var day_dir: Vector3 = (w.keys_now["sun_dir"] as Vector3)
		for m: ShaderMaterial in mats:
			ok(m.get_shader_parameter("wave_nm") is Texture2D, "%s: 물결 무늬가 들어감" % zid)
			ok((m.get_shader_parameter("sun_dir") as Vector3).is_equal_approx(day_dir), "%s: 해의 쪽을 받음" % zid)
			eq(m.get_shader_parameter("sky_top"), w.keys_now["top"], "%s: 하늘 꼭대기 빛" % zid)
		var day_amt: float = mats[0].get_shader_parameter("sun_amt")
		w.set_time(0.9)
		var night_amt: float = mats[0].get_shader_parameter("sun_amt")
		ok(night_amt < day_amt * 0.5, "%s: 밤의 반짝임(달)은 낮보다 옅음" % zid)
		w.free()
	return true


func test_판의_물에_깊이가_구워짐() -> bool:
	var w := _world("forest")
	await frames(1)
	var t: Terrain = w.terrain
	ok(t.board_water != null, "숲 판에 물이 있음(계곡)")
	var arr: Array = (t.board_water.mesh as ArrayMesh).surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	eq(uv.size(), pos.size(), "꼭짓점마다 깊이")
	var deepest := -1.0
	var shore := 0
	for i in pos.size():
		var d := uv[i].x
		deepest = maxf(deepest, d)
		if d <= 0.0:
			shore += 1
		# 깊이 = 물 높이 - 그 자리 땅 높이(미터). 꼭짓점이 땅 그물의 꼭짓점이라 땅 높이와 맞음
		near(d, pos[i].y - w.height_at(pos[i].x, pos[i].z), 0.02, "깊이가 땅 높이와 맞음")
	ok(deepest > 0.2, "깊은 곳이 있음(%.2fm)" % deepest)
	ok(shore > 0, "물가(깊이 0 이하)가 있어 가장자리가 부드럽게 옅어짐")
	return true


func test_폰_낮음은_가벼운_물() -> bool:
	var w := _world("coast")
	await frames(1)
	w.tier = Quality.PHONE_LOW
	w.set_time(0.36)
	for m: ShaderMaterial in _water_mats(w):
		eq(m.get_shader_parameter("water_detail"), 0.0, "폰 낮음: 물결 한 겹, 물결선 없음")
	w.tier = Quality.PC_MID
	w.set_time(0.36)
	for m: ShaderMaterial in _water_mats(w):
		eq(m.get_shader_parameter("water_detail"), 1.0, "그 밖의 단계: 다 그림")
	return true
