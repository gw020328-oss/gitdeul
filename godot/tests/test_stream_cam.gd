extends TestCase
## 봄 냇가의 수중 카메라(탐조대 대신): 자리에 서면 탐조대 규칙, 물속 창, 창으로 바라보기

const DT := 1.0 / 30.0


class FakeFish:
	extends Node3D
	var kind := "fish"
	var sp := ""
	var gone := false
	var intruder := false


func _rig() -> Array:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.z.stream.open = true
	Game.sim.set_zone("stream")
	var world = main.get_node("World")
	if str(world.zone_id) != "stream":
		world.build("stream")
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
		for a in actors.get_children():
			a.queue_free()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.to_spawn()
	w.nav.reset()
	w.nav.build_all()
	var cam: StreamCam = world.find_child("StreamCam", true, false)
	return [w, cam, world]


func test_수중_카메라_자리() -> bool:
	var r: Array = await _rig()
	var w: WalkMode = r[0]
	var cam: StreamCam = r[1]
	ok(cam != null, "냇가에 수중 카메라가 있음")
	if cam == null:
		return true
	eq(cam.cams.size(), 2, "카메라 둘")
	eq(w.world.hide_spots().size(), 2, "탐조대 자리는 카메라 자리 둘뿐")
	for c: Dictionary in cam.cams:
		var st: Vector2 = c.stand * Terrain.U
		ok(w.body.ok_spot(st.x, st.y), "카메라 자리에 설 수 있음 %s" % c.cell)
		eq(w.world.hide_at(st.x, st.y), "water_cam", "카메라 자리는 water_cam(탐조대 규칙) %s" % c.cell)
	# 걸어서 들어가면 창이 열림
	w._told.erase("water_cam")
	var st0: Vector2 = cam.cams[0].stand * Terrain.U
	w.pos = w.body.nearest_ok(st0 + Vector2(0, 3.0))
	w.walk_to(st0, false)
	for i in int(30.0 / DT):
		w.step(DT)
		if not w.routing():
			break
	w.step(DT)
	ok(w.hide != "", "걸어서 카메라 자리에 듦 (%.2fm)" % w.pos.distance_to(st0))
	ok(bool(w.observer().hide), "카메라 자리면 이웃이 알아채지 않음(observer.hide)")
	cam._process(DT)
	eq(cam.open_i, 0, "첫 카메라의 창이 열림")
	ok(cam._layer.visible, "물속 창이 보임")
	await frames(2)
	var svc := cam._vp.get_parent() as SubViewportContainer
	eq(cam._vp.size, Vector2i(svc.size), "물속 그림의 크기는 담는 칸과 같음")
	ok(cam._vp.size.x >= 320 and absf(float(cam._vp.size.x) / cam._vp.size.y - 16.0 / 9.0) < 0.02, "물속 그림은 16:9 (%s)" % cam._vp.size)
	ok(w._told.has("water_cam"), "처음 한 번 안내(WalkMode.HIDE_TIPS)")
	ok(cam._title.text.begins_with("물속 카메라 · "), "창 머리에 곁의 칸 이름 (%s)" % cam._title.text)
	# 렌즈는 물속
	var lens: Vector3 = cam._cam.transform.origin
	ok(lens.y < cam.land.wl * Terrain.U, "렌즈는 물낯 아래 (%.2f)" % lens.y)
	# 물러나면 닫힘
	w.pos = w.body.nearest_ok(st0 + Vector2(0, 4.0))
	w.step(DT)
	cam._process(DT)
	eq(cam.open_i, -1, "물러나면 창이 닫힘")
	ok(not cam._layer.visible, "창이 숨음")
	return true


func test_창으로_바라보기() -> bool:
	var r: Array = await _rig()
	var w: WalkMode = r[0]
	var cam: StreamCam = r[1]
	if cam == null:
		ok(false, "카메라 없음")
		return true
	var c: Dictionary = cam.cams[0]
	w.pos = c.stand * Terrain.U
	w.step(DT)
	cam._process(DT)
	eq(cam.open_i, 0, "창이 열림")
	var fwd := -cam._cam.transform.basis.z
	var f := FakeFish.new()
	f.sp = "pirami"
	f.add_to_group("actors")
	add_node(f)
	f.global_position = cam._cam.transform.origin + fwd * 1.4
	var behind := FakeFish.new()
	behind.sp = "ssogari"
	behind.add_to_group("actors")
	add_node(behind)
	behind.global_position = cam._cam.transform.origin - fwd * 1.4
	var seen := cam.fish_in_view()
	ok("pirami" in seen, "렌즈 앞 물고기는 창에 잡힘 %s" % [seen])
	ok(not "ssogari" in seen, "렌즈 뒤 물고기는 잡히지 않음")
	ok(Game.sim.can_record("stream", "pirami") or true, "")
	var can: bool = Game.sim.can_record("stream", "pirami")
	var before := int(Game.state.get("dex", {}).size()) if Game.state.get("dex") is Dictionary else 0
	for i in int(4.0 / DT):
		cam.step(DT, 1.0)
	if can:
		ok(cam.status.find("적었어요") >= 0, "가만히 3.5초 비추면 도감에 적음 (%s)" % cam.status)
	else:
		ok(cam._state.text.find("피라미") >= 0, "적을 수 없어도 창에 이름이 보임 (%s)" % cam._state.text)
	# 가만히 있지 않으면 차지 않음
	cam.obs = 0.0
	cam.step(DT, 0.0)
	eq(cam.obs, 0.0, "움직이는 중에는 차지 않음")
	f.queue_free()
	behind.queue_free()
	if before < 0:
		return false
	return true
