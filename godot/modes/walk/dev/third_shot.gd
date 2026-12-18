extends RefCounted
## 3인칭 시점 시험 그림의 장면 차림(GD-0 view-3rd, 12월 18일). tools/shots/sets.json 의 view3rd 묶음이 "setup"으로 부름.
## 화면 틀은 zone_view.gd(G8) 그대로. 들녘에 못(물 칸 넷)을 칠하고, 대역 이웃(WalkStandIns)으로 두루미와 큰고니를 세우고,
## 진짜 이웃(Actors)은 숨김. 사람을 정한 자리에 세운 뒤 시점(view)을 고름.
## args: zone_view.gd 의 것 + view("" 1인칭, near, mid, high), at(spawn 처음 자리, crane 두루미 앞, water 물가, trees 나무 사이, paddy 탁 트인 논, edge 둘레 끝에서 바깥),
##       dist(crane 에서 두루미까지 m, 기본 6), binoc(쌍안경)
## 두루미가 화면 높이의 몇 퍼센트인지 재서, 찍기 명령의 --out 폴더에 view3rd_measure.tsv 로 한 줄씩 더함(두루미 모형의 꼭짓점을 화면에 비춘 높이)

const ZONE_VIEW := "res://tools/shots/zone_view.gd"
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
	# 못
	var Z: Dictionary = game.state.z.field
	for k in POND:
		Z.tiles[k] = "water"
	bus.land.emit("field", PackedStringArray(POND), true)
	for i in 4:
		await tree.process_frame
	# 대역 이웃: 두루미와 큰고니만. 진짜 이웃은 숨기고 바라보기에서도 뺌
	Z.here.clear()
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
	# 사람의 자리
	var at := str(a.get("at", "spawn"))
	var spot: Array = _spot(w, at, a)
	if spot.is_empty():
		push_warning("view3rd: 설 자리를 못 찾음 " + at)
		w.to_spawn()
	else:
		w.stop_route()
		w.pos = spot[0]
		var d: Vector2 = (spot[1] - spot[0]).normalized()
		w.yaw = atan2(-d.x, -d.y)
	w.pitch = -0.05
	w.eye_y = w.stand_y() + w.cfg.eye
	w.set_third(str(a.get("view", "")))
	var was := w.is_processing()
	w.set_process(false)
	w.step(0.0)
	if bool(a.get("binoc", false)):
		w.set_binoc(true)
	for i in 60:
		w.step(DT)
	w.set_process(was)
	_measure(w, scene)
	for i in 2:
		await tree.process_frame


## [서는 자리, 바라볼 자리]
func _spot(w: WalkMode, at: String, a: Dictionary) -> Array:
	match at:
		"spawn":
			w.to_spawn()
			var f := Vector2(-sin(w.yaw), -cos(w.yaw))
			return [w.pos, w.pos + f * 5.0]
		"crane":
			var c := _crane(w)
			if c == null:
				return []
			var cp := Vector2(c.global_position.x, c.global_position.z)
			return _around(w, cp, float(a.get("dist", 6.0)), float(a.get("ang", 135.0)), 1.8)
		"water":
			var pc := Vector2.ZERO
			for k in POND:
				pc += WorldHex.center_k(k) * Terrain.U
			pc /= POND.size()
			return _around(w, pc, 8.0, float(a.get("ang", 90.0)), 1.2)
		"trees":
			return _among_trees(w)
		"paddy":
			return _paddy(w)
		"edge":
			return _edge(w, float(a.get("ang", 200.0)))
	return []


## 걸을 수 있는 둘레의 끝 가까이(끝에서 2.5m 안쪽)에서 바깥을 봄. ang 쪽에서 시작해 설 자리를 찾음
func _edge(w: WalkMode, ang0: float) -> Array:
	var fr: float = w.world.field_radius()
	for i in 72:
		var ang := deg_to_rad(ang0) + TAU * i / 72.0
		var d := Vector2(cos(ang), sin(ang))
		var p := d * (fr - 2.5)
		if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "" and _clear(w, p, 1.2) and _behind_clear(w, p, p + d):
			return [p, p + d * 5.0]
	return []


## c 둘레 r 떨어진, 막힌 것에서 gap 넘게 떨어진 설 자리에서 c 를 바라봄.
## 1인칭과 세 후보를 같은 자리에서 견주려고, 세 후보 모두 카메라가 가림으로 당겨지지 않는 자리를 먼저 찾음(없으면 가림은 봐 줌)
func _around(w: WalkMode, c: Vector2, r: float, ang0: float, gap: float) -> Array:
	for strict in [true, false]:
		for i in 48:
			var ang := deg_to_rad(ang0) + TAU * i / 48.0
			var p := c + Vector2(cos(ang), sin(ang)) * r
			if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "" and _clear(w, p, gap) and (not strict or _behind_clear(w, p, c)):
				return [p, c]
	return []


func _behind_clear(w: WalkMode, p: Vector2, c: Vector2) -> bool:
	var d := (c - p).normalized()
	var yaw := atan2(-d.x, -d.y)
	var y := w.body.ground(p.x, p.y)
	for id in WalkThird.VIEWS:
		var v: Dictionary = WalkThird.VIEWS[id]
		var aim := WalkThird.aim_point(v, p, y, yaw)
		var tp := WalkThird.view_xform(v, p, y, yaw, -0.05)
		if w.third_rig.clear_dist(w, aim, (tp.origin - aim).normalized(), float(v.dist)) < float(v.dist):
			return false
	return true


func _clear(w: WalkMode, p: Vector2, gap: float) -> bool:
	for s: Vector3 in w.world.solids_near(p.x, p.y):
		if Vector2(s.x, s.y).distance_to(p) < s.z + gap:
			return false
	return true


## 키 큰 나무가 둘레 7m 안에 가장 많은 설 자리. 가장 가까운 나무 무리 쪽을 봄
func _among_trees(w: WalkMode) -> Array:
	var trees: Array[Vector2] = []
	for k in w.body.leaves.grid:
		for s: Vector3 in w.body.leaves.grid[k]:
			trees.append(Vector2(s.x, s.y))
	var fr: float = w.world.field_radius() - 3.0
	var best := []
	var most := 0
	for ix in range(-int(fr), int(fr) + 1, 1):
		for iz in range(-int(fr), int(fr) + 1, 1):
			var p := Vector2(ix, iz)
			if p.length() > fr or not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "" or not _clear(w, p, 1.0):
				continue
			var n := 0
			var sum := Vector2.ZERO
			for t in trees:
				if t.distance_to(p) < 7.0:
					n += 1
					sum += t
			if n > most:
				most = n
				best = [p, sum / n]
	return best


## 논 칸 가운데 둘레 칸이 모두 논인 칸. 판 가운데에서 가장 먼 쪽을 고르고 판 가운데를 봄
func _paddy(w: WalkMode) -> Array:
	var tiles: Dictionary = Game.state.z.field.tiles
	var best := []
	var far := -1.0
	var keys: Array = tiles.keys()
	keys.sort()
	for k in keys:
		if str(tiles[k]) != "paddy":
			continue
		var all := true
		for nb in WorldHex.neighbors(str(k)):
			if str(tiles.get(nb, "")) != "paddy":
				all = false
				break
		if not all:
			continue
		var p: Vector2 = WorldHex.center_k(str(k)) * Terrain.U
		if not w.body.ok_spot(p.x, p.y) or not _clear(w, p, 1.5):
			continue
		if p.length() > far:
			far = p.length()
			best = [p, Vector2.ZERO]
	return best


func _crane(w: WalkMode) -> Node3D:
	for n in w.get_tree().get_nodes_in_group("walk_stand_ins"):
		for c in n.get_children():
			if c is Node3D and str(c.get("sp")) == "crane":
				return c
	return null


## 두루미(화면에 가장 크게 보이는 한 마리)와 사람 모형이 화면 높이의 몇 %인지 재서 한 줄을 남김.
## 칸: 시점, 자리, 쌍안경, 창 크기, 두루미 %, 카메라에서 두루미까지 m, 가림으로 당겼는가, 사람 %, 사람 자리, 카메라 자리, 카메라 거리
func _measure(w: WalkMode, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var cam := w.cam
	var vh := float(w.get_viewport().get_visible_rect().size.y)
	var best := -1.0
	var dist := 0.0
	for n in w.get_tree().get_nodes_in_group("walk_stand_ins"):
		for c in n.get_children():
			if not (c is Node3D and str(c.get("sp")) == "crane"):
				continue
			var pct := _screen_h(cam, c) / vh * 100.0
			if pct > best:
				best = pct
				dist = cam.global_position.distance_to((c as Node3D).global_position)
	var me := -1.0
	if w.third_rig.avatar != null and w.third_rig.avatar.visible:
		me = _screen_h(cam, w.third_rig.avatar) / vh * 100.0
	var cp := cam.global_position
	var view := str(a.get("view", ""))
	var line := "%s\t%s\t%s\t%s\t%.1f\t%.1f\t%s\t%.1f\tpos %.1f,%.1f cam %.1f,%.1f,%.1f d %.1f" % [view if view != "" else "1st",
		str(a.get("at", "spawn")), "binoc" if bool(a.get("binoc", false)) else "-", str(scene.get("size", "")),
		best, dist, "pulled" if w.third_rig.pulled else "-", me, w.pos.x, w.pos.y, cp.x, cp.y, cp.z, w.third_rig.dist]
	print("VIEW3RD " + line)
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out != "":
		var path := out.path_join("view3rd_measure.tsv")
		var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)


## 노드 아래 모형들의 꼭짓점을 화면에 비춘 위아래 높이(화소). 카메라 뒤로 가는 것이 있으면 -1
func _screen_h(cam: Camera3D, node: Node) -> float:
	var lo := INF
	var hi := -INF
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var stride := maxi(1, vs.size() / 3000)
			for vi in range(0, vs.size(), stride):
				var p := m.global_transform * vs[vi]
				if cam.is_position_behind(p):
					return -1.0
				var sp := cam.unproject_position(p)
				lo = minf(lo, sp.y)
				hi = maxf(hi, sp.y)
	return hi - lo if hi >= lo else -1.0
