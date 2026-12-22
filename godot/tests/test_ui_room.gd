extends TestCase
## 집 안(G13)과 화면 틀(G7). 방 안에서는 걷는 아래 줄(글쇠 안내, 손가락 단추)과 안내 한 줄을 감추고 소식 서랍을 접어 둠.
## 나오면 되돌림. 방 안에서 잠들면 Room.sleep_scene(잠드는 장면)을 먼저 보인 뒤 아침으로.

var main: Node
var room: RoomRoot
var ui: GameUi


func _boot(kind: String) -> void:
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	room = main.get_node("Room") as RoomRoot
	ui = tree.get_first_node_in_group("game_ui") as GameUi
	room.fade_sec = 0.0
	(main.get_node("Modes/Walk") as WalkMode).switch.finish()
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	Game.sim.paused = false


func test_방_안에서는_걷는_줄과_안내를_감춤() -> bool:
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		await _boot(kind)
		# 첫 아침 안내가 한 줄을 말하는 중(밖)
		ui.tutorial.start(false)
		ui.state.news_open = true
		ui.state.news_pc_open = true
		ui.state.news_pc_c_open = true  # 글 줄인 화면(GD-67 기본)의 PC 소식 펼침
		ui.refresh()
		await frames(3)
		ok(ui.walkbar.visible, kind + ": 밖에서는 걷는 아래 줄이 보임")
		ok(ui.tutorial.visible, kind + ": 밖에서는 안내 한 줄이 보임")
		room.enter_now()
		await frames(3)
		ok(ui.in_room(), kind + ": 방 안")
		ok(not ui.walkbar.visible, kind + ": 방 안에서는 걷는 아래 줄을 감춤")
		ok(not ui.tutorial.visible, kind + ": 방 안에서는 안내 한 줄을 감춤")
		ok(not ui.news._open(), kind + ": 방 안에서는 소식 서랍을 접어 둠")
		ok(ui.top.visible, kind + ": 위 띠는 그대로")
		ok(not ui.news.visible, kind + ": 첫 아침 동안은 방 안에서도 소식을 숨김(GD-46)")
		ok(room.hud.leave_btn.visible, kind + ": 방의 나가기 단추")
		room.exit_now()
		await frames(3)
		ok(not ui.in_room(), kind + ": 나옴")
		ok(ui.walkbar.visible, kind + ": 나오면 걷는 아래 줄이 돌아옴")
		ok(ui.tutorial.visible, kind + ": 나오면 안내 한 줄이 돌아옴")
		ok(ui.news._open(), kind + ": 나오면 밖에서 펼쳐 둔 소식 그대로")
		# 첫 아침을 마친 뒤: 방 안에서도 소식 머리가 보이고 누르면 펼침
		ui.tutorial.finish(true)
		room.enter_now()
		await frames(3)
		ok(ui.top.visible and ui.news.visible, kind + ": 위 띠와 소식 머리는 그대로")
		ui.news._toggle()
		await frames(1)
		ok(ui.news._open(), kind + ": 방 안에서 누르면 소식을 펼침")
		room.exit_now()
		await frames(3)
		_done()
		main.queue_free()
		await frames(2)
	return true


func test_방_안에서_잠들면_잠드는_장면을_먼저() -> bool:
	await _boot(UiLayout.PHONE)
	Game.state.tut = {"done": true, "step": 0}
	room.enter_now()
	await frames(2)
	var day0 := int(Game.state.day)
	ui.sleep_to_morning()
	await frames(2)
	eq(room.view, "bed", "잠드는 장면: 침대 쪽을 봄")
	ok(room.wake_in, "잠드는 장면이 돎")
	eq(int(Game.state.day), day0, "장면이 끝나기 전에는 아침이 오지 않음")
	var waited := 0.0
	while int(Game.state.day) == day0 and waited < 8.0:
		await frames(1)
		waited += tree.root.get_process_delta_time()
	eq(int(Game.state.day), day0 + 1, "장면 뒤에 아침")
	ok(waited >= RoomRules.sleep_scene_sec() - 0.2, "장면 길이만큼 기다림 " + str(waited))
	ok(room.on, "집 안에서 깸")
	_done()
	return true


func test_방_밖에서_잠들면_지금_그대로() -> bool:
	await _boot(UiLayout.PHONE)
	Game.state.tut = {"done": true, "step": 0}
	var day0 := int(Game.state.day)
	ui.sleep_to_morning()
	var waited := 0.0
	while int(Game.state.day) == day0 and waited < 3.0:
		await frames(1)
		waited += tree.root.get_process_delta_time()
	eq(int(Game.state.day), day0 + 1, "바로 아침")
	ok(waited < RoomRules.sleep_scene_sec(), "잠드는 장면 없이 " + str(waited))
	ok(not room.on, "방은 꺼진 채")
	_done()
	return true
