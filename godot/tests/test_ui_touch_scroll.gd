extends TestCase
## 굴림 칸 안의 손가락 밀기(GD-46, 3차 회의: 나영 "사진첩 터치/스크롤 안 됨", 준형 6번 "AI 판단 목록을 밀면 누른 것으로 쳐서 펼친 줄이 접힘",
## 민영 "우측 박스 아래로 드래그가 잘 안됨"). 한 뿌리: 굴림 칸 안의 조각(단추, 카드, 줄)이 누름을 먹어 굴림 칸이 손가락을 받지 못했고,
## AI 판단의 줄은 손가락을 대는 순간 골랐음.
## 손가락은 흉내 마우스로 냄(Input.emulate_touch_from_mouse). 고도의 굴림 칸은 이때 손가락처럼 밀림. 실제 폰의 느낌(관성, 손 떨림)은 못 봄.
## 이 판의 설정은 시험 안에서만 "모두 열림"으로 바꿈.

var main: Node
var ui: GameUi
var game: Node
var _release0: Release
var _size0: Vector2i
var _emu0 := false


func _boot() -> void:
	_size0 = tree.root.size
	_emu0 = Input.emulate_touch_from_mouse
	game = tree.root.get_node("Game")
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	UiLayout.override_kind = UiLayout.PHONE
	UiLayout.use_override_insets = true
	UiLayout.override_insets = Rect2(162, 0, 162, 58)
	GameUi.test_bars_folded = 0
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
		game.state.flags["opened_" + zid] = true
	game._set_input_kind(Game.INPUT_TOUCH)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1200, 540)
	ui.relayout()
	await frames(2)
	Input.emulate_touch_from_mouse = true


func _done() -> void:
	Input.emulate_touch_from_mouse = _emu0
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.release = _release0
	game.sim.release = _release0
	Game.sim.paused = false
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	main.queue_free()
	await frames(2)


## 조각의 한 점을 창의 좌표로
func _at(c: Control, frac: Vector2 = Vector2(0.5, 0.5)) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * frac)


func _button(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	tree.root.push_input(e, true)


func _move(p: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = rel
	e.screen_relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(e, true)


## 손가락을 대고 위로 dy만큼 밀고 뗌
func _drag(from: Vector2, dy: float) -> void:
	_button(from, true)
	await frames(1)
	var steps := 12
	for i in range(1, steps + 1):
		_move(from + Vector2(0, -dy * float(i) / float(steps)), Vector2(0, -dy / float(steps)))
		await frames(1)
	_button(from + Vector2(0, -dy), false)
	await frames(3)


func _tap(p: Vector2) -> void:
	_button(p, true)
	await frames(1)
	_button(p, false)
	await frames(3)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(6)


func test_AI_판단_목록은_밀면_굴리고_떼면_고름() -> bool:
	await _boot()
	ui.state.ai_open = true
	ui.state.sel_sp = ""
	ui.ai._pick("beangoose")
	await _wait_busy()
	# 목록이 넘치게 계획의 답을 띄움(12월 11일부터 "자세히"는 근거 창으로 감)
	Game.state.money = 60
	ui.ai._ask_plan("field", "beangoose")
	for i in 600:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	ui.refresh()
	await frames(6)
	var sc: ScrollContainer = ui.ai.scroll
	ok(sc.get_v_scroll_bar().max_value > sc.size.y + 20.0, "목록이 넘쳐 굴릴 수 있음")
	sc.scroll_vertical = 0
	await frames(2)
	var row: Control = ui.ai.find_child("Row_crane", true, false)
	ok(row != null, "두루미 줄(접힌 줄)")
	if row == null:
		await _done()
		return true
	await _drag(_at(row), 150.0)
	# 옛 짜임은 대는 순간 골라 창을 다시 지었음(굴림 칸이 새로 생김)
	sc = ui.ai.scroll
	ok(sc.scroll_vertical > 40, "접힌 줄 위에 손가락을 대고 밀면 굴림 칸이 밀림 " + str(sc.scroll_vertical))
	eq(ui.state.sel_sp, "beangoose", "민 것은 고른 것이 아님(펼친 큰기러기가 그대로)")
	# 펼친 줄 위에서 밀어도 접히지 않음
	sc.scroll_vertical = 0
	await frames(2)
	if ui.state.sel_sp != "beangoose":
		ui.ai._pick("beangoose")
		await _wait_busy()
		sc = ui.ai.scroll
	var open_row: Control = ui.ai.find_child("Row_beangoose", true, false)
	# 펼친 줄의 머리가 굴림 칸 위에 오게 둔 뒤 그 줄 위에서 밂(줄이 목록 아래쪽이라 그대로는 화면 밖일 수 있음)
	sc.scroll_vertical = int(maxf(0.0, open_row.position.y - 40.0))
	await frames(3)
	var y0 := sc.scroll_vertical
	await _drag(_at(open_row, Vector2(0.5, 0.2)), 120.0)
	sc = ui.ai.scroll
	eq(ui.state.sel_sp, "beangoose", "펼친 줄 위에서 밀어도 접히지 않음")
	ok(sc.scroll_vertical > y0 + 30 or (y0 > 0 and sc.scroll_vertical >= int(sc.get_v_scroll_bar().max_value - sc.size.y) - 2), "펼친 줄 위에서도 굴림 칸이 밀림 " + str(y0) + " 에서 " + str(sc.scroll_vertical))
	# 짧게 누르면 고름(뗄 때)
	sc.scroll_vertical = 0
	await frames(2)
	row = ui.ai.find_child("Row_crane", true, false)
	await _tap(_at(row))
	await _wait_busy()
	eq(ui.state.sel_sp, "crane", "짧게 누르면 그 줄을 고름")
	# 펼친 줄 안의 단추를 누르면 줄이 접히지 않음
	var more: Button = ui.ai.find_child("Row_crane", true, false).find_child("PlanGo", true, false)
	if more != null:
		await _tap(_at(more))
		eq(ui.state.sel_sp, "crane", "줄 안의 계획 세우기를 눌러도 줄은 그대로")
	await _done()
	return true


func test_사진첩은_칸_위에서_밀어도_굴림() -> bool:
	await _boot()
	ui.state.ai_open = false
	ui.relayout()
	await frames(2)
	ui.open_album()
	await frames(4)
	var sc: ScrollContainer = ui.album.scroll
	ok(sc.get_v_scroll_bar().max_value > sc.size.y + 20.0, "사진첩이 넘쳐 굴릴 수 있음")
	var slot: Control = null
	for c in ui.album.find_children("Slot_*", "Button", true, false):
		if (c as Control).get_global_rect().intersects(sc.get_global_rect()):
			slot = c
			break
	ok(slot != null, "보이는 사진 칸")
	if slot != null:
		await _drag(_at(slot), 150.0)
		ok(sc.scroll_vertical > 40, "사진 칸 위에 손가락을 대고 밀면 굴림 칸이 밀림 " + str(sc.scroll_vertical))
		ok(ui.album.big.is_empty(), "민 것은 사진을 연 것이 아님")
	# 이웃 이름(도감으로 가는 단추)
	sc.scroll_vertical = 0
	await frames(2)
	var nm: Control = ui.album.find_child("Card_crane", true, false)
	nm = nm.find_child("Name", true, false) if nm != null else null
	if nm != null:
		await _drag(_at(nm), 120.0)
		ok(sc.scroll_vertical > 30, "이름 위에서도 밀림")
		ok(ui.album.visible, "민 것은 도감으로 간 것이 아님")
		sc.scroll_vertical = 0
		await frames(2)
		await _tap(_at(ui.album.find_child("Card_crane", true, false).find_child("Name", true, false)))
		ok(ui.dex.visible, "이름을 짧게 누르면 도감으로 감")
		ui.dex.close()
	await _done()
	return true


func test_도감_목록은_칸_위에서_밀어도_굴림() -> bool:
	await _boot()
	ui.state.ai_open = false
	ui.relayout()
	await frames(2)
	while float(game.state.rec.get("spoonbillsandpiper", 0)) < 2:
		game.sim.record("spoonbillsandpiper")
	ui.dex.open_dex("spoonbillsandpiper")
	await frames(4)
	var sc: ScrollContainer = ui.dex.scroll
	ok(sc.get_v_scroll_bar().max_value > sc.size.y + 20.0, "도감이 넘쳐 굴릴 수 있음")
	var row: Control = ui.dex.find_child("Sp_seal", true, false)
	await _drag(_at(row), 150.0)
	ok(sc.scroll_vertical > 40, "목록 칸 위에 손가락을 대고 밀면 굴림 칸이 밀림 " + str(sc.scroll_vertical))
	eq(ui.dex.sel, "spoonbillsandpiper", "민 것은 다른 이웃을 고른 것이 아님")
	await _done()
	return true
