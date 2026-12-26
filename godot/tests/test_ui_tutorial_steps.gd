extends TestCase
## 첫 아침의 줄 앞에 첫 화면의 세 걸음(땅을 가꾸면, 이웃이 찾아와, 깃들어요)이 지금 차례에 맞게 보이는지(GD-46)


func test_세_걸음_표시() -> bool:
	UiLayout.override_kind = UiLayout.PHONE
	var main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	var ui: GameUi = tree.get_first_node_in_group("game_ui")
	ui.intro.start_new("지킴이", "깃들 보호구역")
	await frames(2)
	var tut: UiTutorial = ui.tutorial
	tut.frame(0.1)
	await frames(1)
	eq(tut.step_word(), "이웃이 찾아와", "첫 차례는 이웃이 찾아오는 걸음")
	ok(tut.steps_box.get_node_or_null("Step1_now") != null, "지금 걸음 표시")
	tut._set_step(6)
	tut.frame(0.1)
	await frames(1)
	eq(tut.step_word(), "땅을 가꾸면", "땅 가꾸기 차례")
	ok(tut.steps_box.get_node_or_null("Step1_done") != null, "이웃이 찾아온 걸음은 한 것으로")
	tut._set_step(7)
	tut.frame(0.1)
	await frames(1)
	eq(tut.step_word(), "깃들어요", "하루를 마치는 차례")
	# 이미 바라봐 적었으면 다가가기 차례가 바로 넘어감
	tut._set_step(3)
	tut.watched = true
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 5, "이미 본 이웃은 다가가기와 바라보기를 다시 말하지 않음")
	tut.finish(true)
	tut.frame(0.1)
	await frames(1)
	ok(not tut.steps_box.visible, "첫 아침이 끝나면 걸음 표시도 없음")
	UiLayout.override_kind = ""
	Game.sim.paused = false
	main.queue_free()
	await frames(2)
	return true
