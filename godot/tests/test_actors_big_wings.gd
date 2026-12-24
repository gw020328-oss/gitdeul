extends TestCase
## 두루미, 황새, 큰고니가 받은 몸 그대로 나는지(actors/actor_big_wings.gd)

const NOBODY := {"on": false}
const DT := 1.0 / 30.0
const BIG := ["crane", "stork", "swan"]
const POND := Vector2(-20, 0)


func _root(anim: bool = true) -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = anim
	root.throttle = false
	root.meshy_on = true
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _stand(root: ActorsRoot, sp: String, i: int = 0) -> Actor:
	var a := root.spawn_one(sp, "bird", ActorCfg.move_of(sp, "bird"), "0,0", i, 2)
	a.build_model(true)
	a.p = POND if sp == "swan" else Vector2(0, 20 + i)
	a.spot = a.p
	a.home = a.p
	a.place()
	return a


func _body(a: Actor) -> MeshInstance3D:
	return a.model.get_node("model/body")


## 몸짓까지 돌림
func _run(a: Actor, frames: int) -> void:
	for f in frames:
		a.tick(DT, NOBODY)
		a.anim.tree.advance(DT)


## 뼈대로 옮겨진 꼭짓점(모형 안). 화면 없는 시험이라 손으로 셈함
func _posed(a: Actor, mi: MeshInstance3D, step: int = 1) -> PackedVector3Array:
	var sk := a.model.get_node("model/Flight") as Skeleton3D
	var pose: Array[Transform3D] = []
	for k in mi.skin.get_bind_count():
		pose.append(sk.get_bone_global_pose(mi.skin.get_bind_bone(k)) * mi.skin.get_bind_pose(k))
	var out := PackedVector3Array()
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var js: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in range(0, vs.size(), step):
			var v := Vector3.ZERO
			for q in 4:
				v += pose[js[i * 4 + q]] * vs[i] * ws[i * 4 + q]
			out.append(v)
	return out


func _box(vs: PackedVector3Array) -> AABB:
	var b := AABB(vs[0], Vector3.ZERO)
	for v in vs:
		b = b.expand(v)
	return b


func test_서_있을_때는_파일의_그물_그대로() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		var file := (ActorModels.info(ActorModels.path_for(sp, true)).scene as PackedScene).instantiate()
		var plain: Mesh = (file.get_node("model/body") as MeshInstance3D).mesh
		file.free()
		ok(a.wings != null and not a.wings.on and not a.wings.part.visible, sp + ": 날개는 안 보임")
		_run(a, 30)
		ok(_body(a).mesh == plain and _body(a).skin == null, sp + ": 그물은 파일의 것, 뼈대에 안 매임")
		eq(_body(a).get_blend_shape_count(), plain.get_blend_shape_count(), sp + ": 모양 키 그대로")
	return true


func test_날아오르면_받은_몸_그대로_날갯짓() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		_run(a, 10)
		var old := a.model
		var file := a.model.scene_file_path
		var was := a.global_position
		var sc := a.model_scale
		ActorMove.start_fly(a, Vector2(1, 0))
		_run(a, 1)
		ok(a.meshy and not a.swapped and a.model == old and a.model.scene_file_path == file, sp + ": 모형이 안 바뀜")
		ok(a.global_position.distance_to(was) < 0.06, sp + ": 자리가 튀지 않음 %.3f" % a.global_position.distance_to(was))
		near(a.model_scale, sc, 1e-9, sp + ": 크기 그대로")
		ok(a.wings.on and a.wings.part.visible, sp + ": 날개가 나옴")
		_run(a, 25)
		eq(a.anim.node_now(), "fly", sp + ": 날갯짓")
		ok(a.alt > 0.1, sp + ": 떠오름")
		var b := _box(_posed(a, _body(a), 3))
		var w := _box(_posed(a, a.wings.part))
		ok(b.size.z > b.size.y * 1.6, "%s: 목을 뻗고 다리를 뒤로 모아 길게 누움 %s" % [sp, b.size])
		ok(w.size.x > 1.4 and w.size.x < 2.7, "%s: 날개를 편 너비 %.2f" % [sp, w.size.x])
		ok(b.grow(0.05).intersects(w), sp + ": 날개가 몸에 붙음")
	return true


func test_바꾸는_순간의_모습이_같음() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		var plain: PackedVector3Array = _body(a).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_body(a).set_blend_shape_value(0, 0.7)
		a.wings.update(true, DT)
		near(_body(a).get_blend_shape_value(0), 0.7, 1e-6, sp + ": 고개 숙인 정도를 옮김")
		(a.model.get_node("model/Flight") as Skeleton3D).reset_bone_poses()
		var now := _posed(a, _body(a))
		var worst := 0.0
		for i in plain.size():
			worst = maxf(worst, plain[i].distance_to(now[i]))
		ok(plain.size() == now.size() and worst < 1e-4, "%s: 쉬는 자세의 뼈대는 선 모습과 같음 (%.6f)" % [sp, worst])
	return true


## 목, 부리, 다리, 배가 엉뚱한 뼈에 붙어 길게 늘어난 데가 없는지. 줄여 넣는 접은 날개(뼈 fold)의 둘레는 새 날개 밑이라 뺌
func test_날_때_몸이_찢어지지_않음() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		var plain: PackedVector3Array = _body(a).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var fold := (a.model.get_node("model/Flight") as Skeleton3D).find_bone("fold")
		var ix: PackedInt32Array = _body(a).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		ActorMove.start_fly(a, Vector2(1, 0))
		_run(a, 30)
		var now := _posed(a, _body(a))
		var js: PackedInt32Array = _body(a).mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
		var worst := 0.0
		for k in range(0, ix.size(), 3):
			for e in 3:
				var i := ix[k + e]
				var j := ix[k + (e + 1) % 3]
				if fold < 0 or js[i * 4 + 1] != fold and js[j * 4 + 1] != fold:
					worst = maxf(worst, now[i].distance_to(now[j]) - plain[i].distance_to(plain[j]))
		ok(worst < 0.09, "%s: 가장 많이 늘어난 모서리 %.3f m" % [sp, worst])
	return true


func test_날아간_뒤_다음_아침까지_안_돌아오는_것은_그대로() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		ActorMove.start_fly(a, Vector2(1, 0))
		for i in 900:
			a.tick(DT, NOBODY)
		ok(a.gone and not a.returns, sp + ": 사라지고 안 돌아옴")
	return true


func test_내려앉으면_선_모습으로_돌아옴() -> bool:
	var root := _root()
	for sp: String in BIG:
		var a := _stand(root, sp)
		var plain := _body(a).mesh
		var stood := a.global_position
		ActorMove.start_land(a)
		a.land_info.t = 0.0
		var jump := 0.0
		var last := Vector3.INF
		var n := 0
		while a.state == "land" and n < 200:
			_run(a, 1)
			if last != Vector3.INF:
				jump = maxf(jump, a.global_position.distance_to(last))
			last = a.global_position
			n += 1
		_run(a, 1)
		jump = maxf(jump, a.global_position.distance_to(last)) if a.state != "land" else INF
		ok(jump < 0.3, "%s: 한 장면에 가장 크게 옮긴 거리 %.3f" % [sp, jump])
		ok(absf(a.global_position.y - stood.y) < 0.05, sp + ": 선 높이")
		_run(a, 15)
		ok(not a.wings.on and _body(a).mesh == plain, sp + ": 파일의 그물로 돌아옴")
	return true


func test_가장_낮은_단계는_예전_그대로() -> bool:
	var root := _root()
	root.meshy_on = false
	for sp: String in BIG:
		var a := _stand(root, sp)
		ok(not a.meshy and a.wings == null and a.model.scene_file_path.get_file() == sp + ".glb", sp + ": 간단한 모형")
	return true
