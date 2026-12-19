extends TestCase
## 품질 단계마다 땅이 그리는 값(world/world_tier.gd. GD-0 폰 단계 되돌리기). 화면 없이 지은 것만 봄


func _world(zid: String, tier: String) -> WorldRoot:
	var w = (load("res://world/world.tscn") as PackedScene).instantiate()
	w.follow_clock = false
	add_node(w)
	w.zone_id = zid
	w.apply_quality(tier)
	return w


func _shadow_casters(root: Node) -> Array:
	var out := []
	for c in root.get_children():
		if c is GeometryInstance3D and (c as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			out.append(c)
	return out


func test_단계마다_값이_다_있음() -> bool:
	for t in [Quality.PHONE_LOW, Quality.PHONE_MID, Quality.PC_LOW, Quality.PC_MID, Quality.PC_HIGH]:
		var v := WorldTier.values(t)
		for k in ["sub", "ground", "glow", "ring_sectors", "ring_split", "merge_static", "shadow_merge", "lod_px", "tend_lite"]:
			ok(v.has(k), "%s 에 %s" % [t, k])
	eq(WorldTier.values("pc"), WorldTier.values(Quality.PC_MID), "옛 이름도 읽음")
	return true


func test_폰_보통의_숲() -> bool:
	var w := _world("forest", Quality.PHONE_MID)
	await frames(1)
	ok(w.terrain.material.shader == WorldRoot.TERRAIN_PHONE_SHADER, "폰 땅 셰이더")
	ok(not w.env.glow_enabled, "번짐 끔")
	eq(w.terrain.ring_chunks.size(), 6, "둘레의 땅은 여섯 조각")
	ok(w.far.get_node_or_null("Ridges") != null and w.far.get_node_or_null("Ridge1") == null, "먼 산줄기는 그물 하나")
	near(w.get_viewport().mesh_lod_threshold, 2.0, 0.001, "LOD 문턱 2화소")
	var sh: Node3D = w.scatter.ring_shadow_root
	ok(sh != null and sh.get_child_count() > 0, "둘레 큰 것의 그림자 덩이가 있음")
	if sh != null:
		for c in sh.get_children():
			eq((c as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "그림자만 " + str(c.name))
		# 덩이의 물건 수는 둘레 조각에서 그림자를 끈 큰 것의 수와 같음
		var in_proxy := {}
		for c in sh.get_children():
			var nm: String = String(c.name).rsplit("_", true, 1)[0]
			in_proxy[nm] = int(in_proxy.get(nm, 0)) + (c as MultiMeshInstance3D).multimesh.instance_count
		var in_ring := {}
		for c in w.scatter.ring_root.get_children():
			var nm: String = String(c.name).rsplit("_", true, 2)[0]
			if in_proxy.has(nm):
				ok((c as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "조각은 그림자를 덩이에 맡김 " + str(c.name))
				in_ring[nm] = int(in_ring.get(nm, 0)) + (c as MultiMeshInstance3D).multimesh.instance_count
		eq(in_proxy, in_ring, "덩이와 조각의 물건 수가 같음")
	w.set_mode("tend")
	ok(not sh.visible, "가꾸는 화면은 둘레 큰 것과 함께 그림자 덩이도 숨김")
	w.set_mode("walk")
	ok(sh.visible, "걷는 화면은 그림자 덩이가 돌아옴")
	# 중간 것(덤불)은 끄는 거리가 그림자 거리보다 짧아 조각이 그대로 드리움
	var mid := 0
	for c in _shadow_casters(w.scatter.ring_root):
		mid += 1 if str(c.get_meta("vis", "")) == "mid" else 0
	ok(mid > 0, "걷는 화면: 중간 것은 조각이 그림자를 드리움 (%d)" % mid)
	return true


func test_PC_보통은_그대로() -> bool:
	var w := _world("forest", Quality.PC_MID)
	await frames(1)
	ok(w.terrain.material.shader == WorldRoot.TERRAIN_SHADER, "판과 같은 땅 셰이더")
	ok(w.env.glow_enabled, "번짐 켬")
	ok(w.terrain.ring_chunks.size() > 8, "둘레의 땅은 방향 여덟에 가까움과 멂 (%d)" % w.terrain.ring_chunks.size())
	ok(w.far.get_node_or_null("Ridges") == null, "먼 산줄기는 따로따로")
	near(w.get_viewport().mesh_lod_threshold, 1.0, 0.001, "LOD 문턱은 고도의 기본")
	ok(w.scatter.ring_shadow_root == null, "그림자 덩이 없음")
	ok(_shadow_casters(w.scatter.ring_root).size() > 0, "둘레 조각이 그림자를 드리움")
	return true


func test_시내의_수중_카메라() -> bool:
	for t in [Quality.PHONE_MID, Quality.PC_MID]:
		var w := _world("stream", t)
		await frames(1)
		var cam: Node = w.find_child("StreamCam", true, false)
		ok(cam != null, "수중 카메라 " + t)
		if cam == null:
			continue
		var parts: Array = cam.find_children("*", "MeshInstance3D", true, false)
		if t == Quality.PHONE_MID:
			eq(parts.size(), 4, "폰은 재질이 같은 것끼리 넷으로")
			var lens := 0
			for p in parts:
				lens += 1 if (p as MeshInstance3D).layers == StreamCam.LENS_LAYER else 0
			eq(lens, 1, "렌즈 덩이는 물속 창에 비치지 않는 층")
		else:
			eq(parts.size(), 16, "PC 는 조각마다 (카메라 둘 x 여덟)")
		w.queue_free()
		await frames(1)
	return true
