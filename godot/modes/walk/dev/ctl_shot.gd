extends RefCounted
## 3인칭 걷기 그림의 장면 차림(GD-0 walk-ctl, 12월 19일). tools/shots/sets.json 의 walkctl 묶음이 "setup"으로 부름.
## 화면 틀은 zone_view.gd(G8) 그대로. 들녘이면 못과 대역 이웃(두루미, 큰고니)을 세움(third_shot.gd 와 같음). 진짜 이웃은 숨김.
## 사람을 정한 자리에 세운 뒤 동작을 t 초 돌리고 멈춘 채로 찍음(걷는 화면의 장면 돌림을 끔).
## args: zone_view.gd 의 것 + view(기본 mid, "" 1인칭), at(spawn, crane, water, trees, paddy, edge 는 third_shot.gd 와 같음, hide 탐조대 안에서 창 쪽),
##       face(at 의 보는 쪽에 더할 도. 사람도 그쪽을 봄), orbit(사람은 두고 카메라만 돌릴 도),
##       act(side 오른쪽 옆걸음, walk 앞으로, run 뛰기, binoc 쌍안경 들기, binoc_down 든 쌍안경 내리기, sit 앉기), t(동작 초),
##       look({"hat": "#RRGGBB", ...} 꾸민 빛깔. 빠진 열쇠는 첫 값)
## 찍기 명령의 --out 폴더에 walkctl_measure.tsv 로 한 줄씩 더함(사람 모형이 화면 높이의 몇 %, 카메라 거리, 내려다보는 각)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const THIRD_SHOT := "res://modes/walk/dev/third_shot.gd"
const POND := ["-2,2", "-1,2", "-1,1", "-2,3"]
const DT := 1.0 / 30.0


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	var bus: Node = tree.root.get_node("Bus")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var zid := str(scene.get("zone", "field"))
	var Z: Dictionary = game.state.z[zid]
	if zid == "field":
		for k in POND:
			Z.tiles[k] = "water"
		bus.land.emit("field", PackedStringArray(POND), true)
		for i in 4:
			await tree.process_frame
	Z.here.clear()
	if zid == "field":
		WalkStandIns.summon(w, ["crane", "swan"])
	for i in 4:
		await tree.process_frame
	var real: Node = main.get_node_or_null("Actors")
	if real != null:
		(real as Node3D).visible = false
		real.process_mode = Node.PROCESS_MODE_DISABLED
		for n in tree.get_nodes_in_group(WalkWatch.ACTOR_GROUP):
			if real.is_ancestor_of(n):
				n.remove_from_group(WalkWatch.ACTOR_GROUP)
	w.body.leaves.rebuild()
	w.body.walls.rebuild()
	w.set_process(false)
	w.set_third(str(a.get("view", "mid")))
	if a.get("look") is Dictionary:
		w.set_look(a["look"])
	else:
		w.reset_look()  # 모아 찍으면 앞 장면의 판이 이어지므로 첫 값으로
	# 자리
	var at := str(a.get("at", "spawn"))
	var p := Vector2.ZERO
	var yaw := 0.0
	if at == "hide":
		var h: Vector2 = w.world.hide_spots()[0]
		var fwd := (-h).normalized()
		p = h
		yaw = atan2(-fwd.x, -fwd.y)
	else:
		var spot: Array = (load(THIRD_SHOT) as GDScript).new().call("_spot", w, at, a)
		if spot.is_empty():
			push_warning("walkctl: 설 자리를 못 찾음 " + at)
			w.to_spawn()
			p = w.pos
			yaw = w.yaw
		else:
			p = spot[0]
			var d: Vector2 = (spot[1] - spot[0]).normalized()
			yaw = atan2(-d.x, -d.y)
	w.stop_route()
	w.pos = p
	w.yaw = yaw + deg_to_rad(float(a.get("face", 0.0)))
	w.pitch = -0.05
	w.eye_y = w.stand_y() + w.cfg.eye
	w.third_rig.reset()
	w.step(0.0)
	_run(w, 1.5)
	if a.has("orbit"):
		w.yaw += deg_to_rad(float(a.orbit))  # 끌어 돌린 것과 같음(사람은 그대로)
		w._look_t = 0.0
		_run(w, 1.0)
	# 동작
	var t := float(a.get("t", 0.0))
	match str(a.get("act", "")):
		"side":
			_stick(w, Vector2(1, 0), false)
			_run(w, t)
		"walk":
			_stick(w, Vector2(0, -0.7), false)
			_run(w, t)
		"run":
			_stick(w, Vector2(0, -1), true)
			_run(w, t)
		"binoc":
			w.set_binoc(true)
			_run(w, t)
		"binoc_down":
			w.set_binoc(true)
			_run(w, 1.0)
			w.set_binoc(false)
			_run(w, t)
		"sit":
			w.set_sit(true)
			_run(w, maxf(t, 1.5))
	_stick(w, Vector2.ZERO, false)
	_measure(w, scene)
	for i in 2:
		await tree.process_frame


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


func _stick(w: WalkMode, v: Vector2, run: bool) -> void:
	w.touch.stick_on = v != Vector2.ZERO
	w.touch.stick = v
	w.touch.stick_run = run


## 사람 모형의 화면 높이 %, 카메라 거리, 내려다보는 각, 모형이 보이는가
func _measure(w: WalkMode, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var cam := w.cam
	var vh := float(w.get_viewport().get_visible_rect().size.y)
	var me := -1.0
	var av := w.third_rig.avatar
	if av != null and av.visible:
		me = _screen_h(cam, av) / vh * 100.0
	var f := -cam.global_transform.basis.z
	var line := "%s\t%s\t%s\tt %.2f\t사람 %.1f%%\t거리 %.2f\t각 %.0f\t당김 %s\t모습 %s\t1인칭 %.2f" % [str(scene.get("zone", "field")), str(a.get("at", "spawn")),
		str(a.get("act", "-")), float(a.get("t", 0.0)), me, cam.global_position.distance_to(Vector3(w.pos.x, w.stand_y() + 0.9, w.pos.y)),
		rad_to_deg(-asin(clampf(f.y, -1.0, 1.0))), "예" if w.third_rig.pulled else "-", av.pose if av != null else "-", w.third_rig.fp_k()]
	print("WALKCTL " + line)
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out != "":
		var path := out.path_join("walkctl_measure.tsv")
		var fa := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		if fa != null:
			fa.seek_end()
			fa.store_line(line)


func _screen_h(cam: Camera3D, node: Node) -> float:
	var lo := INF
	var hi := -INF
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for vi in range(0, vs.size(), maxi(1, vs.size() / 500)):
				var p := m.global_transform * vs[vi]
				if cam.is_position_behind(p):
					return -1.0
				var sp := cam.unproject_position(p)
				lo = minf(lo, sp.y)
				hi = maxf(hi, sp.y)
	return hi - lo if hi >= lo else -1.0
