extends TestCase
## 일지의 "쓰기"를 폰 배치에서 손가락으로 실제로 누름(GD-46, 규원 "쓰기 누르면 뭐 아무것도 안되는데").
## 손가락은 InputEventScreenTouch 를 입력의 맨 앞(Input.parse_input_event)에 넣음: 흉내 마우스, 입력 갈래 바뀜, 배치 다시 짓기까지 폰과 같은 길을 지남.

const VIEW := Vector2(2400, 1080)

var main: Node
var room: RoomRoot
var ui: GameUi
var _size0: Vector2i


func _boot(ph: String = "day", kind: String = Game.INPUT_TOUCH) -> void:
	_size0 = tree.root.size
	tree.root.size = Vector2i(1200, 540)
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(kind)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	room = main.get_node("Room")
	ui = main.get_node("UI")
	room.fade_sec = 0.0
	(main.get_node("Modes/Walk") as WalkMode).switch.finish()
	Game.state.clock = Game.sim.phase_start(ph) + 1.0
	Game.sim.reset_phase()
	room.enter_now()
	await frames(3)


func _end() -> void:
	room.exit_now(false)
	UiSheet.test_keyboard_h = -1.0
	UiLayout.override_kind = ""
	Game._set_input_kind(Game.INPUT_PC)
	Game.sim.paused = false
	Game.sim.speed = 1.0
	main.queue_free()
	await frames(2)
	tree.root.size = _size0


func _touch(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = tree.root.get_final_transform() * p
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(1)
	await frames(2)


func _press(c: Control) -> void:
	ok(c != null and c.is_visible_in_tree(), "누를 것이 보임")
	if c != null:
		await _touch(c.get_global_transform_with_canvas() * (c.size * 0.5))


func _part(id: String) -> Control:
	return room.journal_sheet.find_child(id, true, false) as Control


func _open() -> void:
	await _press(room.hud.tags.rest)
	await frames(3)
	ok(room.journal_sheet != null and room.journal_sheet.visible, "꼬리표를 누르면 일지 창")


func test_쓰면_적히고_쉬기는_눌러야() -> bool:
	await _boot()
	Game.state.today.watched = {"crane": 1, "kestrel": 1}
	Game.state.today.recs = [{"sp": "crane", "k": 1}]
	await _open()
	var sh := room.journal_sheet
	var m0 := float(Game.state.money)
	await _press(_part("Write"))
	eq(Journal.pages(Game.state).size(), 1, "써짐")
	ok(sh.visible and Game.sim.paused, "창은 그대로")
	ok(sh.writing, "적히는 중")
	var first: Label = _part("Lines").get_child(0)
	ok(first.visible_characters >= 0 and first.visible_characters < first.text.length(), "첫 줄이 다 보이지 않음")
	eq(_part("Pay").modulate.a, 0.0, "돈은 아직")
	# 그냥 두면 1.5초 안에 끝남
	var t0 := Time.get_ticks_msec()
	while sh.writing and Time.get_ticks_msec() - t0 < 4000:
		await frames(1)
	ok(Time.get_ticks_msec() - t0 < 1700, "1.5초쯤에 끝남")
	eq(first.visible_characters, -1, "다 보임")
	eq(UiKit.plain(first.text), "겨울 들녘에서 두루미와 황조롱이를 만났어요.", "그날의 글")
	eq(_part("Lines").get_child_count(), 2, "처음 본 이웃까지 두 줄")
	eq(_part("Pay").modulate.a, 1.0, "받은 돈")
	eq(_part("Stamp").modulate.a, 1.0, "도장")
	eq(float(Game.state.money), m0 + 3.0, "돈의 규칙은 그대로")
	eq(room.resting, "", "아직 쉬지 않음")
	ok(_part("RestWhy") != null, "쉬기가 무엇을 하는지")
	await _press(_part("Rest"))
	ok(not sh.visible and room.resting == "dusk", "쉬기를 누르면 닫고 쉼")
	eq(Game.sim.speed, 12.0, "열두 배")
	ok(not Game.sim.paused, "시간이 흐름")
	await _end()
	return true


func test_한_번_더_누르면_바로_끝() -> bool:
	await _boot()
	await _open()
	var sh := room.journal_sheet
	var w := _part("Write")
	var at := w.get_global_transform_with_canvas() * (w.size * 0.5)
	await _touch(at)
	ok(sh.writing, "적히는 중")
	await _touch(at)
	ok(sh.visible and not sh.writing, "같은 자리를 한 번 더 누르면 바로 끝나고, 그 자리의 단추는 눌리지 않음")
	eq(room.resting, "", "쉬지 않음")
	eq(UiKit.plain(_part("Lines").get_child(0).text), "겨울 들녘에서 조용한 하루를 보냈어요. 만난 이웃은 없어요.", "만난 이웃이 없는 날의 한 줄")
	ok(_part("Pay") == null and _part("NoPay") != null, "+0 대신 언제 받는지")
	await _press(_part("Done"))
	ok(not sh.visible and room.resting == "" and not Game.sim.paused, "닫기는 닫기만")
	eq(Game.sim.speed, 1.0, "보통 빠르기")
	await _end()
	return true


func test_밤에는_닫기만() -> bool:
	await _boot("night")
	await _open()
	await _press(_part("Write"))
	await _touch(VIEW * 0.5)
	ok(_part("Rest") == null and _part("RestWhy") == null, "쉬기가 없음")
	await _press(_part("Done"))
	ok(not room.journal_sheet.visible and not Game.sim.paused, "닫힘")
	await _end()
	return true


## 바꾸기 전: 창을 연 뒤 처음으로 손가락이 닿으면 배치가 다시 지어져 창이 사라지고, 쪽은 안 써지고, 시간은 멈춘 채 남았음
func test_열린_채_다시_지어져도_남음() -> bool:
	await _boot("day", Game.INPUT_PC)
	room.open_journal()
	await frames(4)
	var sh := room.journal_sheet
	await _press(_part("Write"))
	eq(Game.input_kind, Game.INPUT_TOUCH, "입력의 갈래가 바뀌어 다시 지어졌음")
	ok(room.journal_sheet == sh and sh.is_inside_tree() and sh.visible, "창이 남음")
	eq(Journal.pages(Game.state).size(), 1, "그 첫 누름으로 써짐")
	# 적히는 중에 배치의 값이 바뀌면 다 적힌 모습으로 다시 지음
	UiLayout.override_kind = UiLayout.PC
	ui.relayout()
	await frames(3)
	ok(sh.visible and not sh.writing, "PC 배치로 바뀌어도 남음")
	eq(sh.m.kind, UiLayout.PC, "새 배치의 값")
	ok(sh.get_index() > ui.cover.get_index(), "다시 지은 조각들보다 위에 있음(%d, %d)" % [sh.get_index(), ui.cover.get_index()])
	UiLayout.override_kind = UiLayout.PHONE
	ui.relayout()
	await frames(3)
	await _press(_part("Done"))
	ok(not sh.visible and not Game.sim.paused, "닫으면 시간이 흐름")
	# 사진 벽 창도 같은 길
	room.open_wall()
	await frames(3)
	ui.relayout()
	await frames(2)
	ok(room.wall_sheet.is_inside_tree() and room.wall_sheet.visible, "사진 벽 창도 남음")
	# 집을 나오면 창도 닫히고 시간이 흐름
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	ok(not room.wall_sheet.visible and not Game.sim.paused, "나오면 닫힘")
	await _end()
	return true


func test_직접_남기는_한_줄() -> bool:
	await _boot()
	Game.state.day = 1
	Journal.write(Game.state)
	Game.state.day = 2
	await _open()
	var sh := room.journal_sheet
	await _press(_part("MemoEdit"))
	var e := _part("MemoEdit") as LineEdit
	ok(e.has_focus(), "칸을 누르면 글을 씀")
	# 폰 자판이 화면 아래를 덮어도 칸이 보임
	UiSheet.test_keyboard_h = 600.0
	await frames(3)
	ok(e.get_global_rect().end.y <= VIEW.y - 600.0, "자판이 칸을 가리지 않음")
	for c in "눈이 왔다":
		var k := InputEventKey.new()
		k.unicode = c.unicode_at(0)
		k.pressed = true
		Input.parse_input_event(k)
	Input.flush_buffered_events()
	await frames(2)
	eq(e.text, "눈이 왔다", "써짐")
	UiSheet.test_keyboard_h = 0.0
	await frames(3)
	await _press(_part("Prev"))
	eq(sh.at, 0, "지난 쪽")
	ok(_part("MemoEdit") == null and _part("Memo") == null, "옛 쪽(한 줄이 없는)도 그대로 열림")
	await _press(_part("Next"))
	eq((_part("MemoEdit") as LineEdit).text, "눈이 왔다", "쪽을 넘겨도 쓰던 글이 남음")
	await _press(_part("Write"))
	await _touch(VIEW * 0.5)
	eq(UiKit.plain((_part("Memo") as Label).text), "눈이 왔다", "쪽에 보임")
	eq(Journal.pages(Game.state)[1].memo, "눈이 왔다", "저장됨")
	await _press(_part("Done"))
	Game.state.day = 3
	await _open()
	eq((_part("MemoEdit") as LineEdit).text, "", "다음 날은 빈 칸")
	await _press(_part("Prev"))
	ok(_part("Memo") != null, "지난 쪽을 넘길 때도 보임")
	await _end()
	return true
