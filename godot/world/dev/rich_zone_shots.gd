extends RefCounted
## 촘촘한 질감을 다른 구역으로 넓힐 때(GD-46 세 구역, 12월 20일)의 그림 장면 차림. tools/shots/sets.json 의 rich_stream 따위 묶음이 "setup"으로 부름.
## 화면 틀은 zone_view.gd 그대로 차리고, 화면 글(UI)과 진짜 이웃은 숨김(땅과 물건만 보려고). 구역은 장면의 zone 과 args.here.
## args: zone_view.gd 의 것 + view
##   걷는 화면: wide(처음 자리에서 높이 본 모습), near(처음 자리에서 눈높이로 앞의 땅), sky(눈높이에서 하늘이 반)
##   가까이: prop(물건 이름 prop 가운데 판 가운데에서 pick 째로 가까운 것을 dist m 떨어져, 볼 곳(물건 밑동 위 look m)보다 h m 높이에서 봄. ang 은 방위(라디안))
##   가꾸는 화면: 처음 판, 카메라 그대로(zoom 을 주면 그 배율)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const DT := 1.0 / 30.0


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var view := str(a.get("view", "wide"))
	var world: Node = main.get_node("World")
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
	w.to_spawn()
	var f := Vector2(-sin(w.yaw), -cos(w.yaw))
	match view:
		"wide":
			_stand(w, w.pos, w.pos + f * 5.0, "high")
		"near":
			_stand(w, w.pos, w.pos + f * 5.0, "near")
			w.pitch = -0.22
		"sky":
			_stand(w, w.pos, w.pos + f * 5.0, "near")
			w.pitch = 0.36
		_:
			_stand(w, w.pos, w.pos + f * 5.0, "mid")
	var was := w.is_processing()
	w.set_process(false)
	w.step(0.0)
	for i in 60:
		w.step(DT)
	w.set_process(was)
	if view == "prop":
		var t := _nth_prop(world, str(a.get("prop", "")), int(a.get("pick", 0)), Vector3(float(a.get("cx", 0.0)), 0.0, float(a.get("cz", 0.0))))
		var cam := Camera3D.new()
		cam.name = "RichCam"
		main.add_child(cam)
		cam.fov = float(a.get("fov", 40.0))
		cam.far = 400.0
		var ang := float(a.get("ang", 0.6))
		# toward: 판 가운데(빈터) 쪽에서 물건을 봄(빽빽한 숲에서 카메라가 다른 나무의 갓 안에 들지 않게). ang 은 거기에 더하는 각
		if bool(a.get("toward", false)):
			ang += atan2(-t.origin.z, -t.origin.x)
		var dist := float(a.get("dist", 3.0))
		var at := t.origin + Vector3(0, float(a.get("look", 0.5)), 0)
		var from := at + Vector3(cos(ang) * dist, float(a.get("h", 1.2)), sin(ang) * dist)
		cam.look_at_from_position(from, at)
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


## 흩뿌린 물건 nm(여러 꼴 포함) 가운데 c 에서 n 째로 가까운 것
func _nth_prop(world: Node, nm: String, n: int, c: Vector3) -> Transform3D:
	var sc: Variant = world.get("scatter")
	var found: Array = []
	for root: Node in [sc.ring_root, sc.board_root]:
		if root == null:
			continue
		for ch in root.get_children():
			if not ch is MultiMeshInstance3D:
				continue
			var mmi := ch as MultiMeshInstance3D
			if mmi.multimesh == null:
				continue
			var hit := false
			for k in sc.meshes:
				if (str(k) == nm or str(k).begins_with(nm + "_")) and mmi.multimesh.mesh == sc.meshes[k]:
					hit = true
			if not hit:
				continue
			for i in mmi.multimesh.instance_count:
				var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				found.append([t.origin.distance_to(c), t])
	if found.is_empty():
		return Transform3D.IDENTITY
	found.sort_custom(func(x, y): return x[0] < y[0])
	return found[clampi(n, 0, found.size() - 1)][1]
