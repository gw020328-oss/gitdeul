extends TestCase
## 3인칭 카메라의 가림(GD-0 walk-ctl, walk_third.gd). 탐조대(들녘, 숲, 바닷가)와 정자 안, 나무 사이(들녘 눈 소나무, 숲)에서
## 여덟 쪽을 돌아보며: 카메라가 벽과 지붕 속에 들지 않고, 카메라에서 사람의 가슴과 머리까지 벽이나 잎에 가리지 않음.
## 탐조대에서 창을 보면 트인 뒤로 물러나 사람과 창 밖이 함께 보임. 화면 없이 돎.

const DT := 1.0 / 30.0


func _rig(zid: String) -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.z[zid].open = true
	Game.sim.set_zone(zid)
	var world = main.get_node("World")
	if str(world.zone_id) != zid:
		world.build(zid)
	if zid == "coast":
		var dl := Cfg.num("dayLen")
		world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w._nav_dirty()
	w.to_spawn()
	w.body.walls.rebuild()
	w.body.leaves.rebuild()
	return w


func _done(w: WalkMode, zid: String) -> void:
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	if zid != "field":
		Game.state.z[zid].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


func _stand(w: WalkMode, p: Vector2, yaw: float) -> void:
	w.stop_route()
	w.pos = p
	w.yaw = yaw
	w.pitch = -0.04
	w.third_rig.reset()
	w.hide_view.reset()  # 막 온 것으로 침. 숨는 자리에서 0.7초 서 있으면 눈높이로 옮겨 감(test_walk_hide_view.gd 가 봄)
	w.still_t = 0.0
	for i in 20:
		w.step(DT)


## 카메라가 상자(벽, 지붕, 기둥) 속에 있지 않고, 카메라에서 사람의 가슴과 머리까지 넓은 상자와 나무(높이마다 둘레의 0.8배)에 가리지 않음. 가린 것의 이름, 없으면 ""
func _blocked(w: WalkMode) -> String:
	var cam := w.cam.global_position
	var walls: WalkWalls = w.body.walls
	var boxes := walls.cam_boxes_near(w.pos.x, w.pos.y, 20.0)
	for b: Dictionary in boxes:
		if WalkWalls.in_box(b, cam, 0.1):
			return "카메라가 벽 속"
	var trees: Array = w.body.leaves.crown_shapes_near(w.pos.x, w.pos.y, 20.0)
	var y := w.stand_y()
	for h in [0.9, 1.3]:
		var to := Vector3(w.pos.x, y + h, w.pos.y)
		var n := ceili(cam.distance_to(to) / 0.05)
		for i in range(0, n - 2):
			var q := cam.lerp(to, float(i) / n)
			for b: Dictionary in boxes:
				var sz: Vector3 = (b.box as AABB).size * float(b.k)
				if sz.x > WalkThird.THIN or sz.z > WalkThird.THIN:  # 정자 기둥처럼 가는 것은 사람을 조금만 가려 치지 않음
					if WalkWalls.in_box(b, q, 0.0):
						return "벽이 가림(%.1fm 높이)" % h
			for t: Dictionary in trees:
				if Vector2(q.x, q.z).distance_to(t.c) < WalkLeaves.crown_r_at(t, q.y) * 0.8:
					return "잎이 가림(%.1fm 높이)" % h
	return ""


func _cover_hides(zid: String) -> bool:
	var w: WalkMode = await _rig(zid)
	var hides: Array = w.world.hide_spots()
	ok(hides.size() >= 1, "%s: 탐조대가 있음" % zid)
	ok(w.body.walls.cam_boxes.size() >= 5 * hides.size(), "%s: 탐조대의 벽과 지붕 상자" % zid)
	for h: Vector2 in hides:
		var fwd := (-h).normalized()
		var win := atan2(-fwd.x, -fwd.y)
		for i in 8:
			var yaw := win + TAU * i / 8.0
			_stand(w, h, yaw)
			eq(w.hide, "hide", "%s: 탐조대 안" % zid)
			eq(_blocked(w), "", "%s: %d도 쪽을 봐도 카메라가 벽을 뚫지 않고 사람이 가리지 않음" % [zid, i * 45])
		# 창 쪽: 트인 뒤로 물러나 사람이 보임
		_stand(w, h, win)
		var d := w.cam.global_position.distance_to(Vector3(h.x, w.stand_y() + 0.9, h.y))
		ok(d > 3.0, "%s: 창을 보면 카메라가 뒤로 물러남 (%.1fm)" % [zid, d])
		ok(w.third_rig.avatar.visible, "%s: 창을 볼 때 사람이 보임" % zid)
	_done(w, zid)
	return true


func test_들녘_탐조대() -> bool:
	return await _cover_hides("field")


func test_숲_탐조대() -> bool:
	return await _cover_hides("forest")


func test_바닷가_탐조대() -> bool:
	return await _cover_hides("coast")


func test_정자() -> bool:
	var w: WalkMode = await _rig("field")
	var Z: Dictionary = Game.state.z.field
	var key := ""
	for k in Z.tiles:
		var c := WorldHex.center_k(String(k)) * Terrain.U
		if String(k) != "0,0" and w.body.ok_spot(c.x, c.y) and w.body.depth(c.x, c.y) < -0.05 and c.length() > 4.0:
			key = String(k)
			break
	Z.tiles[key] = "pavilion"
	Bus.land.emit("field", PackedStringArray([key]), true)
	await frames(2)
	w.body.walls.rebuild()
	var c := WorldHex.center_k(key) * Terrain.U
	var seen := 0
	for i in 8:
		_stand(w, c, TAU * i / 8.0)
		eq(w.hide, "pavilion", "정자 안")
		eq(_blocked(w), "", "정자에서 %d도 쪽: 지붕과 기둥을 뚫지 않고 사람이 보임" % (i * 45))
		if w.third_rig.avatar.visible:
			seen += 1
	ok(seen >= 6, "여덟 쪽 가운데 여섯 쪽 넘게 사람 모형이 보임 (%d)" % seen)
	_done(w, "field")
	return true


## 키 큰 나무가 둘레 7m 안에 가장 많은 설 자리들(가지 끝에서 떨어진 자리)
func _tree_spots(w: WalkMode, n: int) -> Array:
	var trees: Array = []
	for k in w.body.leaves.crown_shapes:
		trees.append_array(w.body.leaves.crown_shapes[k])
	var fr: float = w.world.field_radius() - 3.0
	var cands := []
	for ix in range(-int(fr), int(fr) + 1, 2):
		for iz in range(-int(fr), int(fr) + 1, 2):
			var p := Vector2(ix, iz)
			if p.length() > fr or not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "":
				continue
			var m := 0
			for t: Dictionary in trees:
				if (t.c as Vector2).distance_to(p) < 7.0:
					m += 1
			cands.append([m, p])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for c in cands:
		if out.size() >= n:
			break
		out.append(c[1])
	return out


func _cover_trees(zid: String) -> bool:
	var w: WalkMode = await _rig(zid)
	var spots := _tree_spots(w, 3)
	ok(spots.size() == 3, "%s: 나무 사이 자리" % zid)
	var seen := 0
	var all := 0
	var pulled := 0
	for p: Vector2 in spots:
		for i in 8:
			_stand(w, p, TAU * i / 8.0)
			all += 1
			var why := _blocked(w)
			eq(why, "", "%s (%.0f, %.0f) %d도: 사람이 잎에 가리지 않음" % [zid, p.x, p.y, i * 45])
			if w.third_rig.avatar.visible:
				seen += 1
			if w.third_rig.pulled:
				pulled += 1
	ok(seen == all, "%s: 모든 쪽에서 사람 모형이 보임 (%d/%d)" % [zid, seen, all])
	print("  %s 나무 사이: 당긴 쪽 %d/%d" % [zid, pulled, all])
	_done(w, zid)
	return true


func test_들녘_나무_사이() -> bool:
	return await _cover_trees("field")


func test_숲_나무_사이() -> bool:
	return await _cover_trees("forest")
