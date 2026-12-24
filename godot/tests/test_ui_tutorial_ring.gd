extends TestCase
## 첫 안내의 고리(쇠기러기 논 앞): 고리의 한가운데와 가장자리 넷을 화면에서 눌러 걸어가도 쇠기러기가 놀라지 않고,
## 멈춘 자리에서 바라보기 차례로 넘어감(마지막 점검). 놀라는 거리는 규칙이라 그대로이고 고리의 자리만 봄

const DT := 1.0 / 30.0
const SPOTS := {"한가운데": Vector2.ZERO, "가까운 쪽": Vector2(0, -1), "먼 쪽": Vector2(0, 1), "왼쪽": Vector2(-1, 0), "오른쪽": Vector2(1, 0)}


func test_고리를_눌러도_놀라지_않음() -> bool:
	UiLayout.override_kind = UiLayout.PHONE
	var size0 := tree.root.size
	tree.root.size = Vector2i(1200, 540)
	for nm: String in SPOTS:
		await _one(nm, SPOTS[nm])
	UiLayout.override_kind = ""
	tree.root.size = size0
	return true


func _one(nm: String, off: Vector2) -> void:
	var main := add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	var ui: GameUi = main.get_node("UI")
	Game._set_input_kind(Game.INPUT_TOUCH)
	ui.intro.start_new("", "")
	await frames(2)
	var tut := ui.tutorial
	var w: WalkMode = main.get_node("Modes/Walk")
	var actors: Node = main.get_node("Actors")
	w.switch.finish()
	for g in UiTutorialWords.GLYPHS:
		Game.state.tut.g[str(g.key)] = 1
	tut._set_step(2)
	await frames(2)
	for n: Node in [w, actors, tut]:
		n.set_process(false)
	tut.frame(DT)
	var c := tut._mark.global_position
	var v := Vector2(c.x, c.z) - w.pos
	w.yaw = atan2(-v.x, -v.y)
	for i in 10:
		w.step(DT)
	var f := v.normalized() * (UiTutorial.MARK_R - 0.15)
	var q := c + Vector3(f.x, 0, f.y) * off.y + Vector3(-f.y, 0, f.x) * off.x
	var spooked := []
	var on := func(sp: String) -> void: spooked.append(sp)
	Bus.spooked.connect(on)
	ok(not w.cam.is_position_behind(q), nm + ": 고리가 앞에 보임")
	w.tap_at(w.cam.unproject_position(q), false)
	ok(w.routing(), nm + ": 걸어감")
	for i in 14 * 30:
		w.step(DT)
		actors._process(DT)
		tut.frame(DT)
		if i % 60 == 0:
			await frames(1)
	ok(spooked.is_empty(), nm + ": 놀라지 않음 " + str(spooked))
	ok(int(Game.state.tut.step) >= 4, nm + ": 바라보기 차례로 넘어감(지금 %d)" % int(Game.state.tut.step))
	Bus.spooked.disconnect(on)
	main.queue_free()
	Game.sim.clock_max = -1.0
	await frames(2)
