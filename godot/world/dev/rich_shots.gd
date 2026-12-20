extends RefCounted
## 촘촘한 질감 시안(GD-0 rich, 12월 20일)의 그림 장면 차림. tools/shots/sets.json 의 rich 묶음이 "setup"으로 부름.
## 화면 틀은 zone_view.gd(G8) 그대로 차리고, 화면 글(UI)은 숨김(땅과 물건만 보려고). 진짜 이웃은 숨김.
## args: zone_view.gd 의 것 + view
##   걷는 화면(3인칭): hut(판의 농막 곁), wide(처음 자리에서 높이 본 들), sky(눈높이에서 하늘이 반),
##     ground, ground2(눈높이에서 5~15m 앞의 땅. 농막 곁과 처음 자리의 뒤쪽)
##   가까이: c_roof(농막 지붕), c_wall(농막 벽), c_stack(낟가리), c_sheaves(볏단), c_edge(눈과 흙의 경계), c_hide(탐조대)
##   가꾸는 화면: tend(처음 판, 카메라 그대로), tend_mix(칸 종류를 섞어 칠한 판)
## ui(참이면 화면 글을 남김)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const DT := 1.0 / 30.0
## 찍기 도구는 한 프로세스에서 여러 장면을 이어 찍음. 섞은 판(tend_mix)의 칠이 뒤 장면에 남지 않게 처음 판을 기억해 두고 장면마다 되돌림
static var _first_tiles: Dictionary = {}
## 칸 종류를 섞은 판(처음 판에 칠함)
const MIX := {
	"-1,2": "water", "-2,2": "water", "-1,1": "marsh", "-2,3": "marsh",
	"0,2": "reedbed", "1,1": "reedbed", "2,1": "grass", "3,-1": "grass",
	"1,-2": "greenhouse", "0,-2": "marsh", "-1,-1": "water", "3,0": "reedbed",
}


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var view := str(a.get("view", "wide"))
	var world: Node = main.get_node("World")
	var Zf: Dictionary = game.state.z.field
	if _first_tiles.is_empty():
		_first_tiles = Zf.tiles.duplicate()
	else:
		var back := PackedStringArray()
		for k in _first_tiles:
			if Zf.tiles.get(k) != _first_tiles[k]:
				Zf.tiles[k] = _first_tiles[k]
				back.append(k)
		if not back.is_empty():
			bus.land.emit("field", back, true)
			for i in 6:
				await tree.process_frame
	if view == "tend_mix":
		var Z: Dictionary = game.state.z.field
		var keys := PackedStringArray()
		for k in MIX:
			Z.tiles[k] = MIX[k]
			keys.append(k)
		bus.land.emit("field", keys, true)
		for i in 6:
			await tree.process_frame
	# 이웃 숨김(같은 그림이 나오게)
	var real: Node = main.get_node_or_null("Actors")
	if real != null:
		(real as Node3D).visible = false
		real.process_mode = Node.PROCESS_MODE_DISABLED
	if not bool(a.get("ui", false)):
		var ui: Node = main.get_node_or_null("UI")
		if ui is CanvasLayer:
			(ui as CanvasLayer).visible = false
	if scene.get("mode", "") == "tend":
		if a.has("zoom"):
			var tm: Node = main.get_node("Modes/Tend")
			tm.call("set_zoom", clampf(float(a["zoom"]), TendMode.ZOOM_MIN, TendMode.ZOOM_MAX))
		for i in 4:
			await tree.process_frame
		return
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var hut := _board_prop(world, "farm_hut")
	match view:
		"hut":
			var c := Vector2(hut.origin.x, hut.origin.z)
			var away := (Vector2(c.x, c.y) - Vector2.ZERO).normalized()
			var p := c - away.rotated(0.9) * 7.0
			_stand(w, p, c + Vector2(0, 0).lerp(-away, 0.0), "mid")
		"wide":
			w.to_spawn()
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			_stand(w, w.pos, w.pos + f * 5.0, "high")
		"sky":
			w.to_spawn()
			var f2 := Vector2(-sin(w.yaw), -cos(w.yaw))
			_stand(w, w.pos, w.pos + f2 * 5.0, "near")
			w.pitch = 0.36
		"ground":
			# 걷는 사람 눈높이에서 5~15m 앞의 땅(둘째 판)
			var c2 := Vector2(hut.origin.x, hut.origin.z)
			var away2 := c2.normalized()
			var p2 := c2 + away2.rotated(2.2) * 4.0
			_stand(w, p2, p2 + away2.rotated(2.2) * 6.0, "near")
			w.pitch = -0.22
		"ground2":
			w.to_spawn()
			var f3 := Vector2(-sin(w.yaw), -cos(w.yaw))
			_stand(w, w.pos, w.pos - f3 * 5.0, "near")
			w.pitch = -0.22
		_:
			_stand(w, Vector2(hut.origin.x, hut.origin.z) + Vector2(6, 6), Vector2(hut.origin.x, hut.origin.z), "mid")
	var was := w.is_processing()
	w.set_process(false)
	w.step(0.0)
	for i in 60:
		w.step(DT)
	w.set_process(was)
	if view.begins_with("c_"):
		var cam := Camera3D.new()
		cam.name = "RichCam"
		main.add_child(cam)
		cam.fov = 38.0
		cam.far = 400.0
		var pose := _close_pose(world, view, hut)
		cam.look_at_from_position(pose[0], pose[1])
		cam.current = true
		if w.third_rig.avatar != null:
			w.third_rig.avatar.visible = false
	for i in 4:
		await tree.process_frame


func _stand(w: WalkMode, p: Vector2, at: Vector2, third: String) -> void:
	w.stop_route()
	w.pos = p
	var d := (at - p).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.05
	w.eye_y = w.stand_y() + w.cfg.eye
	w.set_third(third)


## 판에 놓인 물건(첫째)의 자리와 방향(미터)
func _board_prop(world: Node, nm: String) -> Transform3D:
	var sc: Variant = world.get("scatter")
	var keys: Array = sc.cell_items.keys()
	keys.sort()
	for k in keys:
		for it in sc.cell_items[k]:
			if str(it[0]) == nm:
				return it[1]
	return Transform3D.IDENTITY


## 둘레에 흩뿌린 물건 가운데 p 에 가장 가까운 것
func _ring_prop(world: Node, nm: String, p: Vector3) -> Transform3D:
	var sc: Variant = world.get("scatter")
	var best := Transform3D.IDENTITY
	var bd := INF
	for root: Node in [sc.ring_root, sc.board_root]:
		if root == null:
			continue
		for c in root.get_children():
			if not c is MultiMeshInstance3D:
				continue
			var mmi := c as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh != sc.meshes.get(nm):
				continue
			for i in mmi.multimesh.instance_count:
				var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				var d := t.origin.distance_to(p)
				if d < bd:
					bd = d
					best = t
	return best


## 가까이 찍는 카메라 [자리, 볼 곳]
func _close_pose(world: Node, view: String, hut: Transform3D) -> Array:
	var o := hut.origin
	var fwd := -hut.basis.z.normalized()
	var side := hut.basis.x.normalized()
	match view:
		"c_roof":
			return [o + fwd * 3.2 + side * 2.0 + Vector3(0, 4.2, 0), o + Vector3(0, 2.2, 0)]
		"c_wall":
			return [o + fwd * 3.4 + side * 1.4 + Vector3(0, 1.4, 0), o + Vector3(0, 1.2, 0)]
		"c_stack":
			var t := _ring_prop(world, "straw_stack", o)
			return [t.origin + Vector3(2.6, 1.6, 2.2), t.origin + Vector3(0, 1.0, 0)]
		"c_sheaves":
			var t2 := _ring_prop(world, "straw_sheaves", o)
			return [t2.origin + Vector3(1.6, 1.1, 1.3), t2.origin + Vector3(0, 0.4, 0)]
		"c_edge":
			var e := _snow_edge(world, o)
			return [e + Vector3(0.6, 1.3, 1.9), e]
		"c_hide":
			var hs: Array = world.call("hide_spots")
			var hp: Vector2 = hs[0] if not hs.is_empty() else Vector2.ZERO
			var ht := _ring_prop(world, "bird_hide", Vector3(hp.x, 0, hp.y))
			var hf := -ht.basis.z.normalized()
			return [ht.origin + hf * 4.2 + ht.basis.x.normalized() * 2.2 + Vector3(0, 1.8, 0), ht.origin + Vector3(0, 1.1, 0)]
		"c_stone":
			# 돌(둘째 판의 사진 재질 견줌): 들녘에는 큰 돌이 드물어 판에서 가장 큰 잔돌(물가에 반쯤 묻힌 돌)을 곁 위에서
			var st := _biggest(world, "stone_small", o, 40.0)
			var sz := st.basis.get_scale().x
			return [st.origin + Vector3(0.7, 0.75, 0.6) * maxf(sz, 0.4) * 1.6, st.origin + Vector3(0, 0.05, 0)]
		"c_sotdae", "c_fence", "c_sign":
			# 작은 물건(둘째 판): 솟대(들머리 길가), 울타리, 팻말. 집에서 가장 가까운 것을 비스듬히 앞에서
			var nm: String = {"c_sotdae": "sotdae", "c_fence": "fence", "c_sign": "sign_post"}[view]
			var pt := _ring_prop(world, nm, o)
			if view == "c_sotdae":
				# 솟대는 이름으로 잡히지 않아(모형 갈래) 푯말 둘레 6m 안의 가늘고 높은 것
				pt = _tall_near(world, _ring_prop(world, "sign_post", o).origin)
			var f := -pt.basis.z.normalized()
			var sd := pt.basis.x.normalized()
			var dist: float = {"c_sotdae": 6.5, "c_fence": 3.4, "c_sign": 2.8}[view]
			var up: float = {"c_sotdae": 2.2, "c_fence": 1.3, "c_sign": 1.4}[view]
			var at: float = {"c_sotdae": 2.4, "c_fence": 0.5, "c_sign": 0.9}[view]
			return [pt.origin + f * dist + sd * dist * 0.55 + Vector3(0, up, 0), pt.origin + Vector3(0, at, 0)]
	return [o + Vector3(4, 3, 4), o]


## p 에서 r 안에 놓인 nm 가운데 가장 큰 것
func _biggest(world: Node, nm: String, p: Vector3, r: float) -> Transform3D:
	var sc: Variant = world.get("scatter")
	var best := Transform3D(Basis.IDENTITY, p)
	var bs := 0.0
	for root: Node in [sc.ring_root, sc.board_root]:
		if root == null:
			continue
		for c in root.get_children():
			if not c is MultiMeshInstance3D:
				continue
			var mmi := c as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh != sc.meshes.get(nm):
				continue
			for i in mmi.multimesh.instance_count:
				var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				var s2 := t.basis.get_scale().x
				if s2 > bs and t.origin.distance_to(p) < r and s2 < 1.5:
					bs = s2
					best = t
	return best


## p 둘레 6m 안에서 가늘고 높은(2m 넘는) 물건 하나
func _tall_near(world: Node, p: Vector3) -> Transform3D:
	var sc: Variant = world.get("scatter")
	for root: Node in [sc.ring_root, sc.board_root]:
		if root == null:
			continue
		for c in root.get_children():
			if not c is MultiMeshInstance3D:
				continue
			var mmi := c as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			var bb := mmi.multimesh.mesh.get_aabb()
			if bb.size.y < 2.0 or maxf(bb.size.x, bb.size.z) > 1.2:
				continue
			for i in mmi.multimesh.instance_count:
				var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				if Vector2(t.origin.x - p.x, t.origin.z - p.z).length() < 6.0:
					return t
	return Transform3D(Basis.IDENTITY, p)


## o 둘레에서 눈이 반쯤 덮인 자리(눈과 흙의 경계). 판 가운데 쪽부터 찾음
func _snow_edge(world: Node, o: Vector3) -> Vector3:
	var best := o
	var bd := INF
	for ix in range(-24, 25):
		for iz in range(-24, 25):
			var x := o.x + ix * 0.5
			var z := o.z + iz * 0.5
			var s: float = world.call("snow_at", x, z)
			var s2: float = world.call("snow_at", x, z - 1.2)
			# 앞(카메라 쪽)은 눈, 뒤는 흙
			var d := absf(s - 0.5) + absf(s2 - 0.05) * 0.5 + Vector2(ix, iz).length() * 0.004
			if d < bd and world.call("tile_at", x, z) != "":
				bd = d
				best = Vector3(x, world.call("height_at", x, z), z)
	return best
