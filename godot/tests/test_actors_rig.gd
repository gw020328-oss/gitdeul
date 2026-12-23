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


class CrabWorld:
	extends ActorsFakeWorld
	var zone: Variant = null
