extends TestCase
## 받은 Meshy 모형을 간단한 뼈대에 묶은 여섯 종(ActorCfg.MESHY_RIG, tools/bake/meshy_in.sh).
## 파일이 아직 없어도 돌게, 다른 종의 모형을 그 자리에 있는 것처럼 불러 두고(ActorModels._cache) 봄

const NOBODY := {"on": false}
const DT := 0.1


func _root() -> ActorsRoot:
	Game.new_game("", "")
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.meshy_on = true
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	return root


func _stand(root: ActorsRoot, sp: String, kind: String) -> Actor:
	var a := root.spawn_one(sp, kind, ActorCfg.move_of(sp, kind), "0,0", 0, 2)
	a.p = Vector2(0, 20)
	a.spot = a.p
	a.home = a.p
	return a


## 파일이 있는 셈 치는 모형(간단한 모형과 다른 파일이면 됨)
func _pretend(sp: String, file: String) -> void:
	ActorModels._cache[ActorModels.path_for(sp, true)] = ActorModels.info("res://assets/animals/" + file)


func _file(a: Actor) -> String:
	return a.model.scene_file_path.get_file()


func test_파일이_없으면_간단한_모형() -> bool:
	var root := _root()
	for sp in ActorCfg.MESHY_RIG:
		ActorModels._cache[ActorModels.path_for(sp, true)] = {}
		var a := _stand(root, sp, String(Game.content.sp[sp].kind))
		eq(_file(a), sp + ".glb", sp + ": 간단한 모형")
		ok(a.rig.is_empty() and not ActorModels.has_meshy(sp), sp + ": 받은 모형 없음")
	ActorModels.clear_cache()
	return true


func test_파일이_있으면_크기는_그대로_모형만_바뀜() -> bool:
	var root := _root()
	for sp in ActorCfg.MESHY_RIG:
		var kind := String(Game.content.sp[sp].kind)
		ActorModels._cache[ActorModels.path_for(sp, true)] = {}
		var was := _stand(root, sp, kind)
		_pretend(sp, "badger.glb")
		var a := _stand(root, sp, kind)
		eq(_file(a), "badger.glb", sp + ": 받은 모형")
		near(a.model_scale, was.model_scale, 1e-9, sp + ": 배율이 같음")
		near(a.size, was.size, 1e-9, sp + ": 크기가 같음")
		ok(not a.meshy, sp + ": 자리와 움직임은 간단한 모형의 길")
		root.meshy_on = false
		eq(_file(_stand(root, sp, kind)), sp + ".glb", sp + ": 폰 낮음 단계는 간단한 모형")
		root.meshy_on = true
	ActorModels.clear_cache()
	return true


func test_도요는_날_때만_간단한_모형() -> bool:
	var root := _root()
	_pretend("spoonbillsandpiper", "badger.glb")
	var a := _stand(root, "spoonbillsandpiper", "bird")
	ok(a.flies(), "날 수 있음")
	ActorMove.start_fly(a, Vector2(1, 0))
	eq(_file(a), "spoonbillsandpiper.glb", "날아오르면 간단한 모형")
	ok(not a.swapped, "조용해지면 돌아오는 것은 그대로")
	for i in 3000:
		a.tick(DT, NOBODY)
		if a.state not in ["fly", "land"] and not a.gone:
			break
	ok(a.state not in ["fly", "land"] and not a.gone, "돌아와 내려앉음")
	eq(_file(a), "badger.glb", "내려앉으면 받은 모형")
	ActorModels.clear_cache()
	return true


func test_출처_화면에는_들어온_종만() -> bool:
	Game.new_game("", "")
	var mo := {"what": "두루미 모형", "received": ["otter", "seal"]}
	ActorModels._cache[ActorModels.path_for("seal", true)] = {}
	_pretend("otter", "badger.glb")
	eq(UiCredits.model_names(mo), "두루미, 수달 모형", "수달만 붙음")
	ActorModels.clear_cache()
	return true


func test_달랑게는_서로_겹쳐_서지_않음() -> bool:
	var root := _root()
	var w: Object = root.land.world
	if w.get("zone") == null:
		w = CrabWorld.new()
		root.land = ActorLand.new(w)
	for n in [1, 2, 6]:
		w.zone = {"crab_holes": {"0,0": range(n).map(func(k: int) -> Vector2: return Vector2(k * 0.8, 0.0))}}
		root.list.clear()
		var crabs: Array = []
		for i in 3:
			crabs.append(root.spawn_one("ghostcrab", "crab", "burrower", "0,0", i, 2))
		for i in 3:
			for j in i:
				ok(crabs[i].p.distance_to(crabs[j].p) > 0.28, "구멍 %d개: %d 와 %d 사이 %.2fm" % [n, i, j, crabs[i].p.distance_to(crabs[j].p)])
	return true


func test_달랑게는_돌아다니다_겹치지_않고_숨어도_다시_나옴() -> bool:
	var root := _root()
	var w := CrabWorld.new()
	w.zone = {"crab_holes": {"0,0": [Vector2.ZERO, Vector2(0.8, 0.0)]}}
	root.land = ActorLand.new(w)
	var crabs: Array = []
	for i in 5:
		crabs.append(root.spawn_one("ghostcrab", "crab", "burrower", "0,0", i, 3))
	var near := INF
	var walked := 0
	for f in 6000:
		var scare := f >= 3000 and f < 3100
		root.update(1.0 / 30.0, {"on": true, "x": 0.0, "z": 0.0, "still": 0.0} if scare else NOBODY)
		if f == 3099:
			ok(crabs.any(func(a: Actor) -> bool: return a.gone), "사람이 오면 숨음")
		for i in 5:
			walked += int(crabs[i].mode == "move")
			for j in i:
				if not crabs[i].gone and not crabs[j].gone and crabs[i].state != "hide" and crabs[j].state != "hide":
					near = minf(near, crabs[i].p.distance_to(crabs[j].p))
	ok(near > 0.25, "가장 가까울 때 %.2fm" % near)
	ok(walked > 1000, "여전히 돌아다님 %d" % walked)
	ok(not crabs.any(func(a: Actor) -> bool: return a.gone), "모두 다시 나옴")
	return true


func test_얼굴_그림에_몸이_잘리지_않음() -> bool:
	for sp in ActorCfg.MESHY_RIG:
		if not ActorModels.has_rig(sp):
			continue
		var p := UiPortrait.make(sp, 120.0)
		add_node(p)
		var inst := p.find_child("Model", true, false) as Node3D
		var pts := PackedVector3Array()
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			for k in m.mesh.get_surface_count():
				pts.append_array(m.global_transform * (m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var cam := p.find_children("*", "Camera3D", true, false)[0] as Camera3D
		var b := UiPortrait.frame_box(cam, pts)
		ok(Rect2(-1, -1, 2, 2).encloses(b), "%s 그림 안 자리 %s" % [sp, b])
	return true


## 받은 하늘다람쥐에는 날개막이 없어 코드로 붙임(ActorWings). 활공하는 동안만 보이고, 매달리면 없어야 함
func test_받은_하늘다람쥐는_활공할_때만_날개막을_폄() -> bool:
	var root := _root()
	root.anim_enabled = true
	root.visible = true
	var w := root.land.world as ActorsFakeWorld
	var up := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	w.scatter.clings = {"0,0": [Transform3D(up, Vector3(0, 1, 0)), Transform3D(up, Vector3(4, 0.8, 0))]}
	var a := root.spawn_one("flyingsquirrel", "mammal", "glider", "0,0", 0, 2)
	ok(a.wings != null and a.cling >= 0, "받은 모형에 막이 붙음")
	a.state = "rest"
	a.t = 99.0
	a.tick(DT, NOBODY)
	ok(not a.wings.part.is_visible_in_tree(), "매달려 쉴 때는 안 보임")
	var still := PhotoJudge.body_aabb(a).size
	GaitPerch._start_hop(a, a.perches[1 - a.cling])
	var seen := 0
	var wide := 0.0
	var frames_n := 0
	while not a.hop.is_empty() and frames_n < 100:
		a.tick(1.0 / 30.0, NOBODY)
		frames_n += 1
		if a.wings.part.is_visible_in_tree():
			seen += 1
			wide = maxf(wide, (a.wings.part.global_transform * a.wings.part.get_aabb()).size.length())
	ok(seen > frames_n * 0.6, "활공하는 동안 보임 (%d / %d)" % [seen, frames_n])
	ok(wide > 0.25 and wide < 0.7, "막의 크기가 몸에 맞음 (%.2fm)" % wide)
	for i in 10:
		a.tick(1.0 / 30.0, NOBODY)
	ok(not a.wings.part.is_visible_in_tree(), "다시 매달리면 접힘")
	near(PhotoJudge.body_aabb(a).size.length(), still.length(), 0.15, "사진이 재는 몸 크기에 막이 안 섞임")
	root.meshy_on = false
	ok(root.spawn_one("flyingsquirrel", "mammal", "glider", "0,0", 1, 2).wings == null, "폰 낮음의 모형에는 안 붙음")
	return true


## 받은 도요에 간단한 모형의 날개를 붙여, 날아오르고 내려앉을 때 모형이 바뀌지 않음
func test_받은_도요는_그_모습_그대로_날개를_펴고_날음() -> bool:
	var root := _root()
	root.anim_enabled = true
	root.visible = true
	var a := _stand(root, "spoonbillsandpiper", "bird")
	ok(a.wings != null, "날개가 붙음")
	var model := a.model
	var body := model.get_node("model/Skeleton3D/body") as MeshInstance3D
	var skin := body.skin
	a.tick(DT, NOBODY)
	ok(not a.wings.part.is_visible_in_tree(), "서 있을 때는 안 보임")
	ActorMove.start_fly(a, Vector2(1, 0))
	a.tick(DT, NOBODY)
	ok(a.model == model and a.anim.clip == "fly", "날아올라도 같은 모형, 몸짓은 fly")
	ok(a.wings.part.is_visible_in_tree(), "날 때 날개가 보임")
	ok(body.skin != skin, "접은 날개의 살은 몸통에 매여 날갯짓에 안 끌림")
	var landed := false
	for i in 3000:
		a.tick(DT, NOBODY)
		landed = landed or a.state == "land"
		if landed and a.state != "land":
			break
	ok(landed and not a.gone and a.model == model, "돌아와 내려앉아도 같은 모형")
	for i in 5:
		a.tick(DT, NOBODY)
	ok(not a.wings.part.is_visible_in_tree() and body.skin == skin, "내려앉으면 날개를 접음")
	return true


class CrabWorld:
	extends ActorsFakeWorld
	var zone: Variant = null
