extends RefCounted
## 걷는 화면의 시선 그림의 장면 차림(GD-46, 12월 26일). tools/shots/sets.json 의 walklook 묶음이 "setup"으로 부름.
## 화면 틀은 zone_view.gd(G8) 그대로. 대역 이웃(WalkStandIns) 하나를 사람 앞에 세우고, 손가락으로 끄는 것과 같은 길(walk.look)로 위아래를 움직임.
## args: zone_view.gd 의 것(sp 는 쓰지 않음) + at(open 트인 자리에서 이웃을 봄, trees 나무 사이, crown 앞의 나무 꼭대기, hide 탐조대 안에서 창 쪽), who(대역 이웃의 종), dist(이웃까지 m),
##       face(돌아서는 각, 도), drag(끄는 길이, 화면 높이의 배. 위가 +. 한계까지는 크게), act(binoc, cam, binoc_down), t(동작 뒤 초, 기본 1.5), walk(끈 뒤 앞으로 걷는 초),
##       tilt(든 뒤 이 각으로 바꿔 봄, 도. 각을 고를 때 견주려고), bird(나는 새의 높이 m), bird_sp(그 새의 종. 나는 동작이 든 모형으로), bird_d(나는 새까지 m), off(이웃을 화면 가운데에서 비껴 세우는 각, 도)
## 눈길의 각, 카메라 자리, 이웃이 화면 어디에 있는지를 LOOK 줄로 찍음

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
const THIRD_SHOT := "res://modes/walk/dev/third_shot.gd"
const DT := 1.0 / 30.0

var w: WalkMode


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	await (load(ZONE_VIEW) as GDScript).new().call("shot_setup", main, scene)
	var tree := main.get_tree()
	w = main.get_node("Modes/Walk")
	w.switch.finish()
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
	w.nav.build_all()
	var spot := _spot(str(a.get("at", "open")), a)
	w.stop_route()
	w.pos = spot[0]
	var d: Vector2 = (spot[1] - spot[0]).normalized()
	w.yaw = atan2(-d.x, -d.y) + deg_to_rad(float(a.get("face", 0.0)))
	w.pitch = -0.04
	w.eye_y = w.stand_y() + w.cfg.eye
	w.third_rig.reset()
	var who: Node3D = null
	var st := WalkStandIns.new()
	st.top_level = true
	w.add_child(st)
	if a.has("who"):
		var q: Vector2 = w.pos + _fwd(float(a.get("off", 0.0))) * float(a.get("dist", 6.0))
		who = st.add_one(str(a.who), q, w.body.ground(q.x, q.y), w.yaw + 1.2)
		who.set("h", _tall(who))
	if a.has("bird"):
		var bq: Vector2 = w.pos + _fwd(0.0) * float(a.get("bird_d", 14.0))
		who = st.add_one(str(a.get("bird_sp", "mallard")), bq, w.stand_y() + float(a.bird), w.yaw + 1.2)
		who.set("state", "fly")
		for ap: AnimationPlayer in who.find_children("*", "AnimationPlayer", true, false):
			if ap.has_animation("fly"):
				ap.play("fly")
	_run(1.0)
	_say(scene, "처음", who)
	var left := float(a.get("drag", 0.0))
	while absf(left) > 1e-4:
		var one := clampf(left, -0.02, 0.02)
		w.look(Vector2(0.0, -one * WalkTouch.LOOK_PER_H), true)
		w.step(DT)
		left -= one
	_run(1.0 if a.has("drag") else 0.0)
	if a.has("drag"):
		_say(scene, "끈 뒤", who)
	if a.has("walk"):
		w.touch.stick_on = true
		w.touch.stick = Vector2(0, -0.7)
		_run(float(a.walk))
		w.touch.stick_on = false
		w.touch.stick = Vector2.ZERO
		_run(DT)
		_say(scene, "걸은 뒤", who)
	var act := str(a.get("act", ""))
	if act != "":
		if act == "cam":
			w.cam_ready = true
			w.set_cam(true)
		else:
			w.set_binoc(true)
		if act == "binoc_down":
			_run(1.5)
			w.set_binoc(false)
		_run(float(a.get("t", 1.5)))
		if a.has("tilt"):
			w.pitch = deg_to_rad(float(a.tilt))
			_run(DT)
		_say(scene, act, who)
	for i in 2:
		await tree.process_frame


## 모형의 키(m)
func _tall(n: Node3D) -> float:
	var top := 0.0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (m.global_transform * m.get_aabb()).end.y - n.global_position.y)
	return top


func _fwd(off: float) -> Vector2:
	var y := w.yaw + deg_to_rad(off)
	return Vector2(-sin(y), -cos(y))


func _run(sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


## [서는 자리, 바라볼 자리]
func _spot(at: String, a: Dictionary) -> Array:
	var third: RefCounted = (load(THIRD_SHOT) as GDScript).new()
	match at:
		"trees":
			var s: Array = third.call("_among_trees", w)
			if not s.is_empty():
				return s
		"hide":
			var h: Vector2 = w.world.hide_spots()[0]
			return [h, Vector2.ZERO]
		"crown":
			var c := _crown()
			if not c.is_empty():
				return c
		"open":
			for ring in range(0, 24):
				for i in maxi(1, ring * 6):
					var p := Vector2.from_angle(TAU * i / maxf(1.0, ring * 6.0)) * ring
					var q := p + Vector2(0.0, -float(a.get("dist", 6.0)))
					if w.body.ok_spot(p.x, p.y) and w.body.ok_spot(q.x, q.y) and w.world.hide_at(p.x, p.y) == "" and w.nav.line_open(p, q) and third.call("_behind_clear", w, p, q):
						return [p, q]
	push_warning("walklook: 설 자리를 못 찾음 " + at)
	w.to_spawn()
	return [w.pos, w.pos + _fwd(0.0) * 5.0]


## 키 큰 나무의 꼭대기가 9~13m 앞에 보이고 뒤가 트인 자리
func _crown() -> Array:
	var third: RefCounted = (load(THIRD_SHOT) as GDScript).new()
	var best := []
	var top := 0.0
	var fr: float = w.world.field_radius() - 3.0
	for k in w.body.leaves.crown_shapes:
		for t: Dictionary in w.body.leaves.crown_shapes[k]:
			for i in 12:
				var c: Vector2 = t.c
				var p := c + Vector2.from_angle(TAU * i / 12.0) * 11.0
				if p.length() > fr or not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "":
					continue
				var h := float(t.top) - w.body.ground(p.x, p.y)
				if h > top + 0.1 and third.call("_behind_clear", w, p, c):
					top = h
					best = [p, c]
	print("LOOK 나무 꼭대기 %.1fm" % top)
	return best


func _say(scene: Dictionary, when: String, who: Node3D) -> void:
	var f := -w.cam.global_transform.basis.z
	var c := w.cam.global_position
	var sz := w.get_viewport().get_visible_rect().size
	var at := "-"
	if who != null:
		var b := who.global_position + Vector3(0.0, 0.5, 0.0)
		at = "뒤" if w.cam.is_position_behind(b) else "%.2f, %.2f" % [w.cam.unproject_position(b).x / sz.x, w.cam.unproject_position(b).y / sz.y]
	var line := ("%s [%s] 올려다보는 각 %.1f도, 시야 %.0f, 카메라 땅 위 %.2fm, 사람에서 %.1fm, 이웃 화면 자리 %s, pitch %.2f, 당김 %s, 모형 %s" % [str(scene.get("args", {})), when, rad_to_deg(asin(clampf(f.y, -1, 1))), w.cam.fov,
		c.y - w.body.ground(c.x, c.z), Vector2(c.x, c.z).distance_to(w.pos), at, w.pitch, w.third_rig.pulled, w.third_rig.avatar.visible])
	print("LOOK " + line)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			var path := arg.trim_prefix("--out=").path_join("look.txt")
			var out := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
			if out != null:
				out.seek_end()
				out.store_line(line)
