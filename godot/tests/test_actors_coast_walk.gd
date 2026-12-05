extends TestCase
## 진짜 바닷가 땅 위에서 이웃이 서고, 걸어서 만나고, 도감에 적히는 데까지(G6, 12월 6일). 걷는 화면(WalkMode)이 내놓은 길만 씀.
## 썰물에 물범이 바위에 눕고, 게가 구멍에서 나오고, 저어새와 왜가리가 갯벌에 섬.

const DT := 1.0 / 30.0


func _rig() -> Array:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	Game.state.z.coast.open = true
	Game.sim.set_zone("coast")
	var world = main.get_node("World")
	world.zone_id = "coast"
	world.build("coast")
	world.zone.fixed_level = Tide.level(1, 0.4 * 420.0, 420.0)  # 첫날 한낮, 썰물
	await frames(2)
	var root: ActorsRoot = main.get_node("Actors")
	root.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	return [main, root, w, world]


func _arrive(sp_id: String) -> void:
	var parts: Array = Game.content.sp[sp_id].dayPart
	Game.state.clock = Game.sim.phase_start(String(parts[0])) + 5.0
	Game.sim.reset_phase()
	Game.sim.ensure_here("coast", sp_id)
	Game.state.met[sp_id] = true
	Game.state.comfort[sp_id] = float(Game.cfg.comfort.stay)


func _stand_before(w: WalkMode, target: Vector2, dist: float) -> bool:
	for i in 48:
		var p := target + Vector2.from_angle(TAU * i / 48.0) * dist
		if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "":
			w.pos = p
			var d := (target - p).normalized()
			w.yaw = atan2(-d.x, -d.y)
			w.pitch = -0.05
			w.step(0.0)
			return true
	return false


func _watch(sp_id: String, dist: float) -> bool:
	var r := await _rig()
	var root: ActorsRoot = r[1]
	var w: WalkMode = r[2]
	_arrive(sp_id)
	root.sync()
	var list := root.of_species(sp_id)
	ok(not list.is_empty(), "%s 가 바닷가에 섬" % sp_id)
	if list.is_empty():
		return false
	var a: Actor = list[0]
	# 땅 위에 서 있는가(물 위가 아니고, 밀물 때 아닌 썰물)
	if a.move in ["burrower", "lounger", "shore"]:
		ok(not root.land.is_water(a.p.x, a.p.y, 0.05), "%s 가 마른 자리에 섬" % sp_id)
	for i in 60:  # 이웃이 자리를 잡게 2초
		root.update(DT, {"on": false})
	if not _stand_before(w, a.p, dist):
		ok(false, "%s 를 바라볼 자리를 못 찾음" % sp_id)
		return false
	var before := float(Game.state.rec.get(sp_id, 0))
	for i in int(6.0 / DT):  # 6초 가만히 바라봄
		root.update(DT, w.observer())
		w.step(DT)
	Game.set_mode(Game.MODE_TEND)  # 다른 시험이 가꾸는 화면에서 시작한다고 보고 되돌림
	return float(Game.state.rec.get(sp_id, 0)) > before


func test_물범을_걸어서_만나_도감에_적음() -> bool:
	ok(await _watch("seal", 5.0), "물범을 바라보면 도감에 적힘")
	return true


func test_저어새를_걸어서_만나_도감에_적음() -> bool:
	ok(await _watch("spoonbill", 6.0), "저어새를 바라보면 도감에 적힘")
	return true


func test_게가_구멍에서_나오고_가까이_가면_숨음() -> bool:
	var r := await _rig()
	var root: ActorsRoot = r[1]
	var w: WalkMode = r[2]
	_arrive("mudcrab")
	root.sync()
	var crabs := root.of_species("mudcrab")
	ok(not crabs.is_empty(), "칠게가 섬")
	if crabs.is_empty():
		return true
	for i in 90:
		root.update(DT, {"on": false})
	var c: Actor = crabs[0]
	ok(not c.gone, "썰물에는 구멍에서 나와 있음")
	ok(c.p.distance_to(c.spot) < 1.5, "구멍 가까이")
	var holes: Array = root.land.crab_holes(c.cell)
	if not holes.is_empty():
		var hit := false
		for h: Vector3 in holes:
			hit = hit or Vector2(h.x, h.z).distance_to(c.spot) < 1e-4
		ok(hit, "땅이 준 구멍 자리를 씀")
	# 사람이 바로 곁(1m)에 서면 숨음
	w.pos = c.p + Vector2(1.0, 0.0)
	w.step(0.0)
	for i in 60:
		root.update(DT, w.observer())
	ok(c.gone or c.state == "hide", "가까이 가면 구멍으로 숨음")
	Game.set_mode(Game.MODE_TEND)
	return true
