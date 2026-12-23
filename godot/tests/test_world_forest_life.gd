extends TestCase
## 여름 숲에서 이웃이 오고, 나무에 앉고, 도감에 적히는지(규칙, 땅, 이웃 세움을 이어서). 화면 없이 돎.
## 숲을 엶은 이 시험의 상태에서만 함(data/release.json 은 건드리지 않음).


func _rig() -> Dictionary:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	await frames(2)
	Game.state.z.forest.open = true
	var opened := Game.sim.set_zone("forest")
	await frames(3)
	var root: ActorsRoot = (load("res://actors/actors.tscn") as PackedScene).instantiate()
	root.anim_enabled = false
	root.throttle = false
	root.show_in_tend = true
	main.add_child(root)
	return {"main": main, "root": root, "opened": opened}


## 다른 시험에 남지 않게 규칙의 상태를 첫 판으로 되돌림(Game 은 시험 사이에서 하나를 같이 씀)
func _restore() -> void:
	Game.state.z.forest.open = false
	Game.state.zone = "field"
	Game.new_game("", "")


## 이 종이 나오는 때(첫 dayPart)로 시계를 맞추고 이웃을 다시 세움
func _show(root: ActorsRoot, sp_id: String) -> Array:
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.reset_phase()
	root.sync()
	return root.of_species(sp_id)


func test_숲에_이웃이_오고_도감에_적힘() -> bool:
	var r := await _rig()
	ok(r.opened, "숲 구역이 열림")
	var zc: Dictionary = Game.content.zone("forest")
	ok(zc.ready, "숲 규칙이 있음")
	var came: Array = Game.sim.arrive(zc, true)
	ok(came.size() >= 6, "이웃이 옴(%d종)" % came.size())
	for id in came:
		ok(Num.truthy(Game.state.met.get(id)), "%s 가 도감에 만난 것으로 적힘" % id)
		ok(Game.state.firstDay.has(id), "%s 가 처음 만난 날이 적힘" % id)
		ok(Game.state.z.forest.here.has(id), "%s 가 오늘 숲에 있음" % id)
	_restore()
	return true


func test_나무에_앉는_이웃은_숲의_나무_위에_섬() -> bool:
	var r := await _rig()
	var root: ActorsRoot = r.root
	Game.sim.arrive(Game.content.zone("forest"), true)
	var list := _show(root, "flyingsquirrel")
	eq(list.size(), 1, "하늘다람쥐가 한 마리 섬")
	var a: Actor = list[0]
	ok(a.move in ["perch", "glider"], "나무에 앉는 이웃(%s)" % a.move)
	var world: Object = root.land.world
	# 하늘다람쥐는 칸이나 이웃 칸의 줄기에 매달림: 배는 줄기에, 머리는 위로
	var spots: Array = world.scatter.clings.get(a.cell, [])
	for nk in WorldHex.neighbors(a.cell):
		spots = spots + world.scatter.clings.get(nk, [])
	ok(a.cling >= 0, "줄기에 매달림")
	var t: Transform3D = a.clings[a.cling]
	ok(spots.has(t), "매달린 자리가 숲 나무의 줄기(%d곳 가운데)" % spots.size())
	near(a.perch_y, t.origin.y, 0.01, "매달린 높이")
	ok(a.position.distance_to(t.origin) < 0.02, "줄기 겉에 붙음")
	ok(a.global_basis.z.y > 0.95, "머리가 위로")
	ok(a.global_basis.y.dot(t.basis.y) > 0.99, "등이 줄기 바깥으로")
	eq(a.mode, "cling", "줄기를 쥐는 몸짓") if a.ticks > 0 else ok(true, "아직 안 셈함")
	ok(a.perch_y > 1.0, "땅에서 뜬 높이 %.2f" % a.perch_y)
	_restore()
	return true


func test_낮에_나온_이웃은_걷는_화면이_읽음() -> bool:
	var r := await _rig()
	var root: ActorsRoot = r.root
	Game.sim.arrive(Game.content.zone("forest"), true)
	for id in ["chipmunk", "redsquirrel", "roedeer"]:
		var list := _show(root, id)
		eq(list.size(), 1, "%s 가 숲에 섬" % id)
		var a: Actor = list[0]
		ok(root.land.is_land(a.p.x, a.p.y), "%s 는 마른땅 위" % id)
		eq(WalkWatch.info(a).sp, id, "걷는 화면이 %s 를 읽음" % id)
	_restore()
	return true
