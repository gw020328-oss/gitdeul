extends RefCounted
## 오프닝(ui/opening/opening.gd)을 정한 때에 세워 찍는 차림. tools/shots/sets.json 의 opening 묶음이 "setup"으로 부름.
## args: at(초), layout(pc, phone), input(pc, touch), notch(폰의 안전 영역 흉내), save(참이면 하던 판이 있는 사람: 이웃이 서 있던 판에서 틂)
## live(초)를 주면 그 때까지만 감고, 거기서 at 까지는 사람이 볼 때처럼 장면마다 흘려보낸 뒤 이웃까지 세움. 나는 몸짓은 이렇게 찍어야 보임
## (seek 는 화면 밖 이웃을 멈췄다 켜는 일을 건너뛰고, 찍기 전에 기다리는 장면 동안 이웃만 더 움직임)
## clips 가 거짓이면 넷째 컷의 영상을 못 읽은 것으로 쳐 그림으로 돌아간 모습을 찍음
## 시간은 UiOpening.test_hold 로 멈추고 seek 로 그 때까지 감(일은 차례대로 일어나고 이웃은 그만큼 움직임). 사람의 설정 파일은 건드리지 않음

const PHONE_INSETS := Rect2(162, 0, 162, 58)


func shot_setup(main: Node, scene: Dictionary) -> void:
	var a: Dictionary = scene.get("args", {})
	var tree := main.get_tree()
	var game: Node = tree.root.get_node("Game")
	UiLayout.override_kind = str(a.get("layout", "pc"))
	game.launch_layout = ""
	UiLayout.use_override_insets = bool(a.get("notch", false))
	UiLayout.override_insets = PHONE_INSETS if UiLayout.use_override_insets else Rect2()
	game._set_input_kind(str(a.get("input", "pc")))
	if bool(a.get("save", false)) and not Num.truthy(game.state.get("started")):
		game.new_game("지킴이", "보호구역")
		game.sim.ensure_here("field", "wfgoose")
		game.state.tut.done = true
		tree.root.get_node("Bus").actors.emit()
	var ui: GameUi = main.get_node("UI")
	ui.relayout()
	await tree.process_frame
	UiOpening.test_hold = true
	var clips := UiOpening.clip_path
	if not bool(a.get("clips", true)):
		UiOpening.clip_path = "res://ui/opening/clips/no_such_%s.ogv"
	ui.play_opening(false)
	UiOpening.clip_path = clips
	await tree.process_frame
	var at := float(a.get("at", 0.0))
	if not a.has("live"):
		ui.opening.seek(at)
		return
	ui.opening.seek(float(a.live))
	UiOpening.test_hold = false
	while ui.opening.playing and ui.opening.t < at - 0.001:
		await tree.process_frame
	UiOpening.test_hold = true
	ui.opening.actors.process_mode = Node.PROCESS_MODE_DISABLED
