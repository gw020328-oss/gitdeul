extends TestCase
## 바닷가 게의 흔적과 단계별 몸짓: 들름은 구멍 한두 개, 머묾은 게마다 구멍(엽낭게는 모래 경단), 깃듦은 구멍 무리.
## 들름의 게는 구멍 곁에 머물고, 깃듦의 게는 더 멀리 퍼져 다님.


func _rig() -> Node:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.z["coast"].open = true
	Game.sim.set_zone("coast")
	var world = main.get_node("World")
	if str(world.zone_id) != "coast":
		world.build("coast")
	var dl := Cfg.num("dayLen")
	world.zone.fixed_level = Tide.level(1, 0.4 * dl, dl)
	Game.state.clock = Game.sim.phase_start("day") + 1
	return main


func _put(stage: int) -> void:
	var Z: Dictionary = Game.state.z["coast"]
	Z.here.clear()
	for sp in ["sandbubbler", "fiddler"]:
		Z.here[sp] = {"cell": {"sandbubbler": "0,-3", "fiddler": "-1,-1"}[sp]}
		Game.state.met[sp] = true
		Game.state.comfort[sp] = [0.0, 0.0, float(Game.cfg.comfort.stay), float(Game.cfg.comfort.settle)][stage]
	Bus.actors.emit()


func _reach(main: Node, sp: String, n: int) -> float:
	var root: ActorsRoot = main.get_node("Actors")
	root.set_process(false)
	var P: Dictionary = root._observer()
	var far := 0.0
	for i in n:  # 0.1초씩 n 번(헤드리스 장면 시간은 짧아 걸음을 직접 돌림)
		for a: Actor in root.of_species(sp):
			if not a.gone:
				a.tick(0.1, P)
				far = maxf(far, a.p.distance_to(a.spot))
	root.set_process(true)
	return far


func test_단계마다_흔적() -> bool:
	var main := await _rig()
	var tr: CrabTraces = main.get_node("World").find_child("CrabTraces", true, false)
	ok(tr != null, "흔적 노드가 있음")
	_put(1)
	await frames(6)
	var m1: Dictionary = tr.marks.duplicate(true)
	ok(m1.has("sandbubbler") and m1.sandbubbler.holes >= 1 and m1.sandbubbler.holes <= 2, "들름: 구멍 한두 개 %s" % [m1.get("sandbubbler")])
	eq(int(m1.sandbubbler.pellets), 0, "들름: 모래 경단 없음")
	var near1 := await _reach(main, "sandbubbler", 600)
	_put(2)
	await frames(6)
	var m2: Dictionary = tr.marks.duplicate(true)
	ok(m2.sandbubbler.pellets > 0, "머묾: 엽낭게 모래 경단 %d" % m2.sandbubbler.pellets)
	eq(int(m2.fiddler.pellets), 0, "농게는 모래 경단 없음(근거 없음)")
	_put(3)
	await frames(6)
	var m3: Dictionary = tr.marks.duplicate(true)
	ok(m3.sandbubbler.holes >= m2.sandbubbler.holes + 5, "깃듦: 구멍 무리 %d" % m3.sandbubbler.holes)
	ok(m3.fiddler.holes >= m2.fiddler.holes + 5, "깃듦: 농게도 구멍 무리 %d" % m3.fiddler.holes)
	ok(m3.sandbubbler.pellets > m2.sandbubbler.pellets, "깃듦: 모래 경단이 더 퍼짐")
	var near3 := await _reach(main, "sandbubbler", 600)
	ok(near1 < 0.08 * ActorCfg.U + 0.05, "들름의 게는 구멍 곁 %.2fm" % near1)
	ok(near3 > near1, "깃듦의 게가 더 멀리 감 %.2fm > %.2fm" % [near3, near1])
	Game.state.z["coast"].here.clear()
	Game.state.z["coast"].open = false
	Game.state.zone = "field"
	Game.new_game("", "")
	return true
