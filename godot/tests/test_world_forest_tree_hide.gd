extends TestCase
## 숲의 나무 위 관찰대: 처음부터 있는 자리, world.hide_at 의 "tree_hide", 올라서면 눈이 마루만큼 오름, 이웃이 알아채지 않고 멀리까지 바라봄.

const DT := 1.0 / 30.0


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	await frames(2)
	Game.state.z["forest"].open = true
	Game.sim.set_zone("forest")
	var world = main.get_node("World")
	if str(world.zone_id) != "forest":
		world.build("forest")
	var actors := main.get_node_or_null("Actors")
	if actors != null:
		actors.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	w.set_process(false)
	w.to_spawn()
	return w


func _done(w: WalkMode) -> void:
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.state.z["forest"].open = false
	Game.state.zone = "field"
	Game.new_game("", "")


func test_관찰대_자리와_판정() -> bool:
	var w: WalkMode = await _rig()
	var world = w.world
	ok(world.zone is ForestZone, "숲 구역")
	var s: Vector2 = world.zone.tree_hide_m()
	eq(world.hide_at(s.x, s.y), "tree_hide", "관찰대 자리는 tree_hide (%.1f, %.1f)" % [s.x, s.y])
	eq(world.hide_at(s.x + 2.0, s.y), "", "2m 옆은 아님")
	ok(not world.in_zone(s.x, s.y), "판 칸 밖(칠하기와 겹치지 않음)")
	ok(not world.on_path(s.x, s.y), "길을 막지 않음")
	for hd in world.terrain.hides:
		ok((hd * Terrain.U).distance_to(s) > 6.0, "탐조대와 떨어짐")
	# 물건이 놓이고, 둘레에 다른 나무 줄기가 마루를 뚫지 않음
	var found := 0
	for n in world.scatter.ring_root.find_children("tree_hide_*", "MultiMeshInstance3D", true, false):
		found += (n as MultiMeshInstance3D).multimesh.instance_count
	eq(found, 1, "관찰대 물건 하나")
	for sd: Vector3 in world.scatter.ring_solids:
		ok(Vector2(sd.x, sd.y).distance_to(s) > 1.6, "관찰대 1.6m 안에 줄기 없음")
	_done(w)
	return true


func test_올라서면_눈이_오르고_이웃이_알아채지_않음() -> bool:
	var w: WalkMode = await _rig()
	var world = w.world
	var s: Vector2 = world.zone.tree_hide_m()
	var g: float = w.body.ground(s.x, s.y)
	w.pos = s
	w.step(DT)
	eq(w.hide, "tree_hide", "걷는 화면도 tree_hide 로 앎")
	ok(bool(w.observer().hide), "이웃이 알아채지 않음")
	ok(w.stand_y() > g + 1.6, "마루 위에 섬(땅 %.2f, 선 높이 %.2f)" % [g, w.stand_y()])
	for i in 40:
		w.step(DT)
	ok(w.eye_y > g + 1.6 + w.cfg.eye * 0.8, "눈이 마루만큼 오름 %.2f" % w.eye_y)
	ok(WalkMode.HIDE_TIPS.has("tree_hide"), "들어올 때의 안내")
	ok(UiWalkBar.HIDE_STATUS.has("tree_hide"), "상태 한 줄")
	# 내려오면 풀림
	w.pos = s + s.normalized() * -3.0
	w.step(DT)
	eq(w.hide, "", "내려오면 관찰대가 아님")
	_done(w)
	return true
