extends TestCase
## 바닷가 땅 위의 이웃(바닷가 세션): 진짜 바닷가 땅에 게, 물범, 갯벌 새가 서고 걸을 수 있는 곳에 놓이는가, 물때를 따르는가.
## 이웃 움직임은 G6의 것. 여기서는 땅이 이웃에게 맞는지만 봄. 화면 없이.

const U := Terrain.U
const SPECIES := [["fiddler", "crab"], ["ghostcrab", "crab"], ["seal", "mammal"], ["spoonbill", "bird"], ["heron", "bird"]]


func _rig() -> Dictionary:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	await frames(2)
	Game.state.zone = "coast"
	var w: Node = main.get_node("World")
	w.follow_clock = false
	w.build("coast")
	w.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0)  # 썰물로 붙박음(밀물에는 게가 구멍에 숨고 물범이 물로 들어감)
	var root: ActorsRoot = (load("res://actors/actors.tscn") as PackedScene).instantiate()
	root.anim_enabled = false
	root.throttle = false
	main.add_child(root)
	root.bind(w)
	return {"w": w, "root": root}


func test_이웃이_바닷가_땅_위에_섬() -> bool:
	var r := await _rig()
	var w: Node = r["w"]
	var root: ActorsRoot = r["root"]
	ok(w.zone is CoastZone, "바닷가 구역")
	var cells: Array = []
	for k in w.zone.crab_holes:
		if not (w.zone.crab_holes[k] as Array).is_empty() and ["mud", "mixed", "sand"].has(String(Game.state.z.coast.tiles.get(k, ""))):
			cells.append(k)
	ok(cells.size() > 0, "게 구멍이 있는 펄이나 모래 칸이 있음")
	var bad := 0
	var total := 0
	for e in SPECIES:
		var a := root.spawn_one(e[0], e[1], ActorCfg.move_of(e[0], e[1]), String(cells[0]), 0, 3)
		total += 1
		ok(is_finite(a.p.x) and is_finite(a.p.y), "%s 자리가 셈 가능" % e[0])
		if e[0] == "seal":
			# 물범은 둘레의 갯벌 바위(판 밖)에 눕고, 썰물에는 바위가 드러나 있어야 함
			ok(w.zone.seal_spots.any(func(rk: Vector3) -> bool: return Vector2(rk.x, rk.y).distance_to(a.p) < 0.5), "물범이 바위 자리에 섬")
			ok(not root.land.covered(a.p, 0.05), "썰물에 바위가 드러나 있음")
		else:
			ok(w.in_zone(a.p.x, a.p.y), "%s 가 판 안에 섬" % e[0])
		if not root.land.is_land(a.p.x, a.p.y):
			bad += 1
	ok(bad <= 1, "마른땅이 아닌 곳에 선 이웃 %d / %d" % [bad, total])
	Game.new_game("", "")  # 구역을 들녘으로 되돌려 뒤 시험에 새지 않게
	return true


## 누울 바위와 바다가 판 밖이라 고개만 들고 자리를 못 떴음(밤 점검). 두 바위 모두에서 물까지 가서 사라지고 되돌아와야 함
func test_물범이_진짜_바위에서_물로_떠났다가_돌아옴() -> bool:
	var r := await _rig()
	var w: Node = r["w"]
	var root: ActorsRoot = r["root"]
	var dt := 0.1
	for i in 2:
		root.spawn_one("seal", "mammal", "lounger", "0,0", i, 3)
	var seals := root.of_species("seal")
	ok(seals[0].spot.distance_to(seals[1].spot) > 5.0, "두 마리가 다른 바위에 누움")
	for a in seals:
		var rock := a.p
		var P := {"on": true, "x": rock.x + 1.5, "z": rock.y, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
		var t := 0.0
		var jump := 0.0
		while not a.gone and t < 20.0:
			var was := a.p
			a.tick(dt, P)
			jump = maxf(jump, a.p.distance_to(was))
			t += dt
		ok(a.gone and t < 12.0, "사람이 1.5m 에 오면 물로 들어가 떠남 (%.1f초)" % t)
		ok(root.land.depth(a.p.x, a.p.y) >= GaitLounger.DEEP - 0.1, "몸이 잠기는 깊이에서 사라짐 (%.2fm)" % root.land.depth(a.p.x, a.p.y))
		ok(jump < 0.2, "건너뛰지 않고 기어감")
		t = 0.0
		while (a.gone or a.p.distance_to(rock) > 0.25) and t < 80.0:
			a.tick(dt, {"on": false})
			t += dt
		ok(not a.gone and a.visible and a.p.distance_to(rock) < 0.25, "뒤에 그 바위로 돌아옴 (%.0f초)" % t)
	# 밀물: 놀람 없이 떠나 있다가 물이 빠지면 돌아옴
	Game.state.today.spooked.erase("seal")
	w.zone.fixed_level = Tide.level(1, 0.7 * 420.0, 420.0)
	for i in 600:
		root.update(dt, {"on": false})
	ok(seals.all(func(a: Actor) -> bool: return a.gone), "밀물에는 물로 떠나 있음")
	ok(not Num.truthy(Game.state.today.spooked.get("seal")), "밀물에 떠난 것은 놀람이 아님")
	w.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0)
	for i in 600:
		root.update(dt, {"on": false})
	ok(seals.all(func(a: Actor) -> bool: return not a.gone and a.p.distance_to(a.hole) < 0.25), "썰물에는 바위로 돌아와 누움")
	Game.new_game("", "")
	return true


func test_이웃의_물때_어림이_물때와_같음() -> bool:
	# 이웃(ActorLand.tide_level)의 어림과 바닷가의 Tide.fraction 이 하루 사이 어느 때나 같아야 함(둘 다 dayLen 420 가정)
	Game.new_game("", "")
	var land := ActorLand.new(null)
	for day in [1, 2, 3]:
		for clock in [0.0, 70.0, 168.0, 250.0, 330.0, 419.0]:
			Game.state.day = day
			Game.state.clock = clock
			var want := Tide.fraction(Tide.level(day, clock, 420.0))
			near(land.tide_level(), want, 1e-5, "날 %d 때 %.0f" % [day, clock])
	return true


# ---------------------------------------------------------------- 걸어서 만나고 도감에 적힘

const DT := 1.0 / 30.0


func _walk_rig() -> Dictionary:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	Game.state.zone = "coast"
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	var world: Node = main.get_node("World")
	world.follow_clock = false
	world.build("coast")
	world.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0)  # 썰물로 붙박음(밀물에는 게가 구멍에 숨고 물범이 물로 들어감)
	var root: ActorsRoot = main.get_tree().get_first_node_in_group("actors_root")
	return {"w": w, "world": world, "root": root}


func _come(sp_id: String, cell: String) -> void:
	Game.state.z.coast.here = {sp_id: {"cell": cell}}  # 한 번에 한 종만(가장 가까운 이웃이 바라보기의 대상이라)
	Game.state.met[sp_id] = true
	Game.state.comfort[sp_id] = float(Game.cfg.comfort.stay)
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.reset_phase()


## 이웃 a 가까이 서고 그쪽을 바라보게 함. 마른땅에서 선 자리를 찾지 못하면 거짓
func _face(w: WalkMode, a: Actor, dist: float) -> bool:
	for i in 24:
		var d := Vector2.from_angle(TAU * i / 24.0)
		var p := a.p + d * dist
		if w.body.ok_spot(p.x, p.y):
			w.pos = p
			var f := (a.p - p).normalized()
			w.yaw = atan2(-f.x, -f.y)
			w.pitch = -0.05
			return true
	return false


func test_걸어서_만나면_도감에_적힘() -> bool:
	var r := await _walk_rig()
	var w: WalkMode = r["w"]
	var world: Node = r["world"]
	var root: ActorsRoot = r["root"]
	ok(world.zone is CoastZone, "바닷가 땅")
	var cell := ""
	for k in world.zone.crab_holes:
		if not (world.zone.crab_holes[k] as Array).is_empty() and ["mud", "mixed", "sand"].has(String(Game.state.z.coast.tiles.get(k, ""))):
			cell = String(k)
			break
	ok(cell != "", "게 칸이 있음")
	var got := {}
	for sp in ["fiddler", "mudcrab", "seal", "spoonbill"]:
		_come(sp, cell)
		root.sync()
		await frames(2)  # 앞 종의 이웃이 지워지길 기다림(지우기는 한 장면 뒤)
		var list := root.of_species(sp)
		ok(list.size() > 0, "%s 가 와서 섬" % sp)
		if list.is_empty():
			continue
		var a: Actor = list[0]
		ok(Game.sim.can_record("coast", sp), "%s 를 적을 수 있음" % sp)
		ok(_face(w, a, 4.0), "%s 에게 4m 앞에 설 마른땅이 있음" % sp)
		var rec0 := float(Game.state.rec[sp])
		for i in int(15.0 / DT):  # 쉬는 동안은 안 보이는 게도 있어 넉넉히
			root.update(DT, {"on": true, "x": w.pos.x, "z": w.pos.y, "still": 5.0, "fast": false, "hide": false, "k": 1.0})
			var f := (a.p - w.pos).normalized()  # 걸으며 움직이는 이웃을 눈으로 따라감
			w.yaw = atan2(-f.x, -f.y)
			w.step(DT)
			if float(Game.state.rec[sp]) > rec0:
				break
		got[sp] = float(Game.state.rec[sp]) - rec0
		eq(got[sp], 1.0, "%s 가 바라보면 도감에 적힘" % sp)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")  # 구역을 들녘으로 되돌려 뒤 시험에 새지 않게
	return true


# ---------------------------------------------------------------- 물범은 바위 윗면에 누움

## 뼈 자세까지 셈한 모형의 꼭짓점(세계 자리)
func _verts(n: Node, out: PackedVector3Array) -> void:
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		var mats: Array[Transform3D] = []
		if sk != null:
			for b in mi.skin.get_bind_count():
				var bi := mi.skin.get_bind_bone(b)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(b))
				mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(b))
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null:
				for q in v:
					out.append(mi.global_transform * q)
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			for i in v.size():
				var q := Vector3.ZERO
				for j in per:
					if w[i * per + j] > 0.0:
						q += (mats[bones[i * per + j]] * v[i]) * w[i * per + j]
				out.append(q)
	for c in n.get_children():
		_verts(c, out)


## {"under": 바위 겉보다 1cm 넘게 아래인 꼭짓점의 비율, "gap": 바위와 배 사이의 가장 좁은 틈(m), "high": 가장 높은 곳, "n": 꼭짓점 수}
func _on_rock(a: Actor) -> Dictionary:
	var pts := PackedVector3Array()
	_verts(a.model, pts)
	var under := 0
	var gap := INF
	var high := -INF
	for q in pts:
		high = maxf(high, q.y)
		var top := a.land.rock_top(q.x, q.z)
		if is_nan(top):
			continue
		gap = minf(gap, q.y - top)
		if q.y < top - 0.01:
			under += 1
	return {"under": float(under) / maxi(1, pts.size()), "gap": gap, "high": high, "n": pts.size()}


func test_물범이_바위에_묻히지도_뜨지도_않음() -> bool:
	# 1.1.0 점검에서 꼭짓점의 92%가 바위 속이었음(땅 높이에 놓았고 바위의 짧은 쪽을 가로질러 누움)
	var r := await _rig()
	var w: Node = r["w"]
	var root: ActorsRoot = r["root"]
	root.anim_enabled = true
	root.set_process(false)  # 재는 동안 스스로 자세를 바꾸지 않게
	for i in 2:
		var a := root.spawn_one("seal", "mammal", "lounger", "0,0", i, 2)
		eq(not a.rig.is_empty(), root.meshy_on and ActorModels.has_rig("seal"), "받은 모형이 있으면 그것으로 잼")
		for low: bool in [true, false]:
			w.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0) if low else Tide.level(2, 0.4 * 420.0, 420.0)
			var tops := {}
			for mode: String in ["rest", "idle", "alert", "move"]:
				a.place()
				a.anim.playback.start(mode)  # 앞 자세와 섞이지 않게 바로 그 자세에서 시작
				var m := {}
				for step in 4:  # 화면 없이는 시간이 거의 안 흘러 몸짓을 직접 0.5초씩 돌리며 가장 나쁜 값을 봄
					for k in 10:
						a.anim.tree.advance(0.05)
					await frames(1)
					var one := _on_rock(a)
					if m.is_empty():
						m = one
					m.under = maxf(m.under, one.under)
					m.gap = maxf(m.gap, one.gap)
					m.high = maxf(m.high, one.high)
				eq(a.anim.node_now(), mode, "자세가 바뀜")
				tops[mode] = m.high
				var tag := "바위 %d %s %s: 묻힘 %.1f%%, 틈 %.3f m" % [i, "썰물" if low else "밀물", mode, float(m.under) * 100.0, m.gap]
				ok(int(m.n) > 500 and float(m.under) < 0.1, tag)
				ok(float(m.gap) < 0.03, "배가 뜨지 않음. " + tag)
			ok(float(tops["alert"]) > float(tops["rest"]) + 0.02, "고개 든 자세가 누운 자세보다 높음(자세가 정말 바뀜) %s" % [tops])
		# 사람을 바라보느라 몸을 돌려도 묻히지 않음
		a.anim.playback.start("alert")
		for k in 10:
			a.anim.tree.advance(0.05)
		await frames(1)
		var yaw0 := a.yaw
		for k in 8:
			a.yaw = yaw0 + TAU * k / 8.0
			a.place()
			var m := _on_rock(a)
			var tag := "바위 %d 몸 %d도: 묻힘 %.1f%%, 틈 %.3f m" % [i, k * 45, float(m.under) * 100.0, m.gap]
			ok(float(m.under) < 0.15 and float(m.gap) < 0.03, tag)
		a.yaw = yaw0
	Game.new_game("", "")
	return true
