extends TestCase
## 이웃을 세우는 것(G6): 규칙(Game.sim, Game.state)이 정한 이웃이 진짜 땅(World) 위에 서고, 걷는 화면(G4)이 읽는 꼴로 답함.
## 아침과 때가 바뀔 때 오고 떠남, 단계에 따른 수, 위에서 볼 때 숨김. 화면 없이 돎.

const DT := 1.0 / 30.0
const SEVEN := ["crane", "stork", "swan", "kestrel", "beangoose", "wfgoose", "mallard"]


func _rig() -> ActorsRoot:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	await frames(2)
	var root: ActorsRoot = (load("res://actors/actors.tscn") as PackedScene).instantiate()
	root.anim_enabled = false
	root.throttle = false
	main.add_child(root)
	_pond()
	return root


## 칸을 물로 바꿔 못 하나를 둠(시작 땅에는 물이 없음). 큰고니와 청둥오리가 앉을 자리
func _pond() -> void:
	var keys := PackedStringArray(["-2,2", "-1,2", "-1,1", "-2,3"])
	for k in keys:
		Game.state.z.field.tiles[k] = "water"
	Bus.land.emit("field", keys, true)


## 이 종이 오늘 와 있게 함(오는 판단은 규칙의 일이라 여기서는 자리만 정함)
func _arrive(sp_id: String, stage: int = 2) -> void:
	var cell := "-2,2" if ActorCfg.move_of(sp_id, "bird") == "floater" else "0,0"
	Game.state.z.field.here[sp_id] = {"cell": cell}
	_set_stage(sp_id, stage)


## 이 종이 나오는 때(첫 dayPart)로 시계를 맞춤
func _daytime(sp_id: String) -> void:
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.reset_phase()


func _set_stage(sp_id: String, stage: int) -> void:
	Game.state.met[sp_id] = true
	Game.state.comfort[sp_id] = [0, 0, float(Game.cfg.comfort.stay), float(Game.cfg.comfort.settle)][stage]


func test_일곱_종이_진짜_땅_위에_섬() -> bool:
	var root := await _rig()
	ok(root.land != null, "World 를 찾아 땅을 물음")
	for id in SEVEN:
		_arrive(id)
	_daytime("swan")  # 큰고니는 낮에만 나옴. 낮이면 일곱 종 모두 나옴
	root.sync()
	for id in SEVEN:
		ok(Game.sim.visible("field", id), id + " 가 지금 보임")
		var list := root.of_species(id)
		eq(list.size(), ActorCfg.count_of(id, "bird", 2), id + " 의 머묾 수")
		for a in list:
			ok(a.is_in_group("actors"), id + ": 그룹 actors")
			eq(a.sp, id, "sp")
			eq(a.move, ActorCfg.move_of(id, "bird"), id + ": move")
			ok(a.state in ["idle", "feed", "alert", "look", "scan", "stroll", "float", "dip", "rest", "land", "fly"], id + ": 상태 " + a.state)
			ok(not a.gone and not a.intruder and not a.guest, id + ": 흔한 이웃")
			if a.move == "floater":
				ok(root.land.is_water(a.p.x, a.p.y), "%s_%d 는 물 위" % [id, a.i])
			elif a.move in ["walker", "ground"]:
				ok(root.land.is_land(a.p.x, a.p.y), "%s_%d 는 마른땅 위" % [id, a.i])
			near(a.global_position.x, a.p.x, 1e-4, "노드 자리 x")
			near(a.global_position.z, a.p.y, 1e-4, "노드 자리 z")
	var info := WalkWatch.info(root.of_species("crane")[0])
	eq(info.sp, "crane", "걷는 화면의 WalkWatch.info 가 읽음")
	eq(info.move, "walker", "move")
	ok(not info.gone and not info.intruder and not info.guest, "gone, intruder, guest")
	return true


func test_단계에_따라_마릿수가_늘고_모형이_정해짐() -> bool:
	var root := await _rig()
	_daytime("crane")
	_arrive("crane")
	var want := {1: 2, 2: 3, 3: 3}
	for st in [1, 2, 3]:
		_set_stage("crane", st)
		root.sync()
		eq(root.of_species("crane").size(), want[st], "두루미 단계 %d 의 수" % st)
		near(root.of_species("crane")[0].wary, float(Game.cfg.wary[st]), 1e-9, "단계 %d 의 배율" % st)
	for a in root.of_species("crane"):
		ok(a.meshy, "두루미는 그림에서 만든 모형")
		near(a.h, [0.56, 0.54, 0.5][a.i] * 2.7, 1e-6, "마리마다 웹 판의 키(%d)" % a.i)
		var box := _height(a.model)
		near(box, a.h, 0.08, "모형을 키운 뒤의 키가 맞음 (%.2f 대 %.2f)" % [box, a.h])
	# 폰 낮음 단계에서는 간단한 모형만
	root.meshy_on = false
	root.sync()
	for a in root.of_species("crane"):
		ok(not a.meshy, "meshy_on 이 꺼지면 간단한 모형")
	return true


## 모형 아래의 메시 가운데 가장 높은 곳(미터, 장면 안의 크기 기준)
func _height(model: Node3D) -> float:
	var top := 0.0
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var aabb := mi.get_aabb()
		top = maxf(top, (mi.global_transform * aabb).end.y - model.get_parent().global_position.y)
	return top


func test_보이지_않는_때의_이웃은_세우지_않음() -> bool:
	var root := await _rig()
	_daytime("swan")
	_arrive("swan")
	root.sync()
	eq(root.of_species("swan").size(), 2, "낮에는 큰고니가 있음")
	Game.state.clock = Game.sim.phase_start("night") + 5.0
	root.sync()
	eq(root.of_species("swan").size(), 0, "밤에는 큰고니가 나오지 않음(dayPart 는 낮뿐)")
	return true


func test_때가_바뀌면_새로_온_새는_내려앉고_나올_때가_지난_새는_날아서_떠남() -> bool:
	var root := await _rig()
	Game.state.clock = Game.sim.phase_start("dawn") + 5.0
	Game.sim.reset_phase()
	for id in ["crane", "wfgoose", "mallard"]:
		_arrive(id)
	root.sync()
	# 아침(dawn): 쇠기러기는 낮에만 나오므로 없음, 두루미와 청둥오리가 있음
	eq(root.of_species("wfgoose").size(), 0, "새벽에는 쇠기러기가 없음")
	ok(root.of_species("crane").size() > 0 and root.of_species("mallard").size() > 0, "두루미와 청둥오리가 있음")
	# 낮이 됨: 쇠기러기가 새로 와서 날아와 내려앉음
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	root.sync("arrive")
	var geese := root.of_species("wfgoose")
	ok(geese.size() > 0, "낮에는 쇠기러기가 옴")
	for g in geese:
		eq(g.state, "land", "새로 온 기러기는 날아와 내려앉음")
		ok(g.mode == "fly", "내려앉는 동안 날갯짓")
	var ducks := root.of_species("mallard")
	ok(ducks.size() > 0 and ducks[0].state != "land", "앞 때에도 있던 오리는 새로 온 것이 아니라 내려앉지 않고 제자리")
	return true


func test_나올_때가_지난_새는_날아서_떠남() -> bool:
	var root := await _rig()
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	Game.sim.reset_phase()
	for id in ["wfgoose", "swan"]:
		_arrive(id)
	root.sync()
	var geese := root.of_species("wfgoose")
	ok(geese.size() > 0 and root.of_species("swan").size() > 0, "낮에는 기러기와 큰고니가 있음")
	var swan_before := root.of_species("swan")[0]
	Game.state.clock = Game.sim.phase_start("dusk") + 5.0
	root.sync("arrive")
	for g: Actor in geese:
		ok(is_instance_valid(g) and g.state == "fly" and g.leaving, "해 질 녘에 나올 때가 지난 기러기는 날아서 떠남")
	ok(is_instance_valid(swan_before) and swan_before.state == "fly", "큰고니(그림에서 만든 모형)도 날아서 떠남")
	ok(swan_before.meshy and not swan_before.swapped, "떠날 때도 받은 몸 그대로")
	for i in 300:
		root.update(DT * 3.0, {"on": false})
	ok(swan_before.gone and not swan_before.returns, "날아가 사라지고 돌아오지 않음")
	return true


func test_구경꾼과_불청객() -> bool:
	var root := await _rig()
	Game.state.z.field.guest = {"state": "waiting"}
	root.sync()
	var vs := root.of_species("visitors")
	eq(vs.size(), 2, "구경꾼 둘")
	for v in vs:
		ok(v.guest and v.kind == "person" and v.move == "stand", "구경꾼의 꼴")
		eq(WalkWatch.info(v).guest, true, "걷는 화면이 구경꾼으로 읽음")
	for i in 600:
		root.update(0.1, {"on": false})
	var modes := {}
	for i in 600:
		root.update(0.1, {"on": false})
		modes[vs[0].mode] = true
	ok(modes.has("idle") and modes.has("alert"), "서 있다가 가끔 고개를 듦")
	Game.state.z.field.guest = {"state": "sent"}
	root.sync()
	eq(root.of_species("visitors").size(), 0, "돌려보내면 없어짐")
	return true


func test_위에서_볼_때는_숨고_걸을_때는_보임() -> bool:
	var root := await _rig()
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	await get_tree_frames(100)
	ok(not root.visible, "가꾸는 화면에서는 걷는 화면이 있는 구역의 이웃을 보이지 않음")
	Game.set_mode(Game.MODE_WALK)
	await frames(1)
	ok(root.visible, "걷는 화면에서는 보임")
	Game.set_mode(Game.MODE_TEND)
	return true


func get_tree_frames(n: int) -> void:
	await frames(n)


func test_걷는_화면의_사람을_알아챔() -> bool:
	var root := await _rig()
	_daytime("crane")
	_arrive("crane")
	root.sync()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = root.get_parent().get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	root.set_process(false)
	var a := root.of_species("crane")[0]
	a.state = "feed"
	a.t = 100.0
	# 두루미에서 3m 떨어진 땅에 사람을 세움. 걷는 화면이 알려 주는 observer() 를 그대로 먹임
	var dir := Vector2(1, 0)
	var spot := a.p + dir * 3.0
	while not (w.body.ok_spot(spot.x, spot.y) and not w.on_path and root.land.is_land(spot.x, spot.y)):
		dir = dir.rotated(0.5)
		spot = a.p + dir * 3.0
	w.pos = spot
	w.step(DT)
	var P := w.observer()
	ok(P.on, "걷는 화면이 켜져 있음")
	near(float(P.x), spot.x, 0.01, "observer 의 x")
	a.tick(DT, P)
	eq(a.state, "alert", "걷는 화면의 사람이 3m 까지 다가가면 경계")
	var P2 := P.duplicate()
	P2.hide = true
	a.state = "feed"
	a.calm = 0.0
	a.tick(DT, P2)
	eq(a.state, "feed", "탐조대 안(hide)이면 알아채지 않음")
	Game.set_mode(Game.MODE_TEND)
	return true
