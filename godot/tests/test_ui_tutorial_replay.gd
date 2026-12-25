extends TestCase
## 첫 아침 다시 보기의 흠 둘(GD-46 튜토리얼 넓히기): 다른 구역에서 눌러도 들녘에서 시작하고,
## 쇠기러기가 깃들고 편안함이 가득한 판에서도 이웃 만나기 장이 넘어감. 집 안에서 눌러도 밖에서 시작함.

const DT := 1.0 / 30.0

var main: Node
var ui: GameUi


func _boot() -> void:
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	ui = main.get_node("UI")
	ui.intro.start_new("", "")
	ui.tutorial.finish(false)
	await frames(2)


func _end() -> void:
	UiLayout.override_kind = ""
	Game.sim.clock_max = -1.0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


func _until(f: Callable, sec: float) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await frames(1)
	return f.call()


func test_다른_구역에서_다시_보면_들녘으로() -> bool:
	await _boot()
	Game.state.z["coast"].open = true
	await ui.go_zone("coast")
	eq(ui.zone_id(), "coast", "바닷가에 있음")
	ui.settings.open()
	await frames(1)
	(ui.settings.find_child("Tutorial", true, false) as Button).pressed.emit()
	ok(await _until(func(): return ui.zone_id() == "field" and ui.tutorial.active() and not ui.going(), 20.0), "들녘으로 옮겨 첫 아침이 시작됨(지금 %s)" % ui.zone_id())
	eq(int(Game.state.tut.step), 1, "첫 차례부터")
	eq(Game.mode, Game.MODE_WALK, "걷는 화면")
	eq(str(main.get_node("World").zone_id), "field", "땅도 들녘")
	ok(Game.state.z.field.here.has(UiTutorial.SP), "쇠기러기가 와 있음")
	await _end()
	return true


func test_편안함이_가득해도_이웃_만나기가_넘어감() -> bool:
	await _boot()
	Game.state.rec[UiTutorial.SP] = 3
	Game.state.comfort[UiTutorial.SP] = 100.0
	ui.tutorial.start(true)
	await frames(2)
	for g in UiTutorialWords.GLYPHS:
		Game.state.tut.g[str(g.key)] = 1
	ui.tutorial._set_step(2)
	ui.tutorial._set_step(4)
	await frames(2)
	var w: WalkMode = main.get_node("Modes/Walk")
	w.switch.finish()
	var goose: Node3D = null
	var actors: Node = main.get_node("Actors")
	for a in tree.get_nodes_in_group("actors"):
		if str(a.get("sp")) == UiTutorial.SP and not bool(a.get("gone")):
			goose = a
			break
	ok(goose != null, "쇠기러기가 있음")
	if goose == null:
		await _end()
		return true
	for n: Node in [w, actors, ui.tutorial]:
		n.set_process(false)
	goose.state = "idle"
	var g := Vector2(goose.global_position.x, goose.global_position.z)
	w.pos = g + (w.pos - g).normalized() * 5.0
	var v := g - w.pos
	w.yaw = atan2(-v.x, -v.y)
	for i in 30 * 8:
		w.step(DT)
		ui.tutorial.frame(DT)
		if int(Game.state.tut.step) != 4:
			break
	eq(w.look_sp, UiTutorial.SP, "쇠기러기를 바라봄")
	eq(int(Game.state.tut.step), 5, "바라보면 다음 차례로(바라보기 꼴 %s)" % w.look_mode)
	await _end()
	return true


func test_집_안에서_다시_보면_밖에서_시작() -> bool:
	await _boot()
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	var room: RoomRoot = main.get_node("Room")
	room.enter_now()
	ok(ui.in_room(), "집 안")
	ui.tutorial.start(true)
	await frames(2)
	ok(not ui.in_room(), "집에서 나옴")
	ok(ui.tutorial.active(), "첫 아침이 시작됨")
	await _end()
	return true
