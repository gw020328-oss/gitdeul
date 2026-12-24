extends TestCase
## 첫 아침 안내의 말이 걷는 방식(설정 controls/walk_mode)에 맞음(12월 8일 폰 시험).
## 막대로 걷는데 "논을 눌러 걸어가요", "두 번 누르지 말고"라고 했음. 막대면 막대의 말, 누른 곳으로 걷기면 그대로.

var main: Node
var ui: GameUi
var _mode0: String
var _kind0: String


func _boot(mode: String) -> void:
	_mode0 = Game.settings.walk_mode()
	_kind0 = Game.input_kind
	# 앞의 그림 찍기 시험(ui_shots.gd)이 남긴 값을 지움
	UiTutorial.test_walk_mode = ""
	GameUi.test_bars_folded = -1
	Game.settings.set_value("controls/walk_mode", mode)
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game._set_input_kind(Game.INPUT_TOUCH)
	ui.relayout()
	await frames(2)
	ui.tutorial.start(false)
	# 기호 카드는 test_ui_first_path 와 test_ui_tutorial_steps 가 봄. 여기서는 걷는 말만
	for g in UiTutorialWords.GLYPHS:
		Game.state.tut.g[str(g.key)] = 1
	(main.get_node("Modes/Walk") as WalkMode).switch.finish()
	await frames(2)


func _done() -> void:
	Game.settings.set_value("controls/walk_mode", _mode0)
	Game._set_input_kind(_kind0)
	UiLayout.override_kind = ""
	Game.state.tut = {"done": true, "step": 0}
	Game.sim.clock_max = -1.0
	Game.sim.paused = false
	main.queue_free()
	await frames(2)


## 그 차례로 가서 t초 뒤의 말
func _line(step: int, t: float) -> String:
	if int(Game.state.tut.step) != step:
		ui.tutorial._set_step(step)
	if step == 2:
		# 논 쪽을 보게 함(옆이면 처음부터 방향을 말함)
		var w = ui.walk_node()
		var v: Vector2 = ui.tutorial._mark_spot() - w.pos
		w.yaw = atan2(-v.x, -v.y)
	ui.tutorial.t = t
	ui.tutorial.frame(0.0)
	return UiKit.plain(ui.tutorial.said()).replace(UiKit.WJ, "")


func test_막대로_걸으면_막대의_말() -> bool:
	await _boot(Settings.WALK_STICKS)
	var all := ""
	for st in [[1, 1.0], [1, 20.0], [2, 1.0], [2, 20.0], [3, 25.0]]:
		var l := _line(int(st[0]), float(st[1]))
		all += l + "\n"
		ok(not l.contains("눌러 걸어가요") and not l.contains("땅을 눌러요") and not l.contains("두 번 누르지"), "막대에 맞지 않는 말 없음: " + l)
	ok(all.contains("왼쪽 막대로 볏짚 놓인 논까지 걸어가요."), "둘째 차례: 왼쪽 막대로\n" + all)
	ok(all.contains("오른쪽 반을 끌어"), "첫째 차례: 오른쪽 반을 끌어\n" + all)
	await _done()
	return true


func test_누른_곳으로_걸으면_그대로() -> bool:
	await _boot(Settings.WALK_TAP)
	var l1 := _line(2, 1.0)
	eq(l1, "볏짚 놓인 논을 눌러 걸어가요.", "누른 곳으로 걷기의 둘째 차례")
	var l2 := _line(1, 1.0)
	eq(l2, "화면을 끌어 들녘을 둘러보세요.", "첫째 차례")
	ok(not l1.contains("막대"), "막대 말이 섞이지 않음")
	await _done()
	return true
