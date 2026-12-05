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
		ok(w.in_zone(a.p.x, a.p.y), "%s 가 판 안에 섬" % e[0])
		if not root.land.is_land(a.p.x, a.p.y):
			bad += 1
	ok(bad <= 1, "마른땅이 아닌 곳에 선 이웃 %d / %d" % [bad, total])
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
