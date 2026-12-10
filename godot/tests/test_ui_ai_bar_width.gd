extends TestCase
## PC AI 판단 창: 굴림 막대가 보이면 창을 막대와 사이 띄움(테마 값)만큼 넓혀 줄들의 폭을 막대가 없을 때와 같게 함(GD-15).
## PR 30으로 막대가 폭을 가지면서 글이 좁아져 한 줄이 두 줄로 꺾이고 목록 끝이 밀려 잘리던 것. 폰은 너비 그대로.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiAiPanel.test_more = {}
	UiLayout.use_override_insets = kind == UiLayout.PHONE
	UiLayout.override_insets = Rect2(162, 0, 162, 58) if kind == UiLayout.PHONE else Rect2()
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = size
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiAiPanel.test_more = {}
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	main.queue_free()
	await frames(2)


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(6)


func _paint(id: String, k: int) -> void:
	Game.state.money = 500
	var n := 0
	var keys: Array = Game.state.z.field.tiles.keys()
	keys.sort()
	for key in keys:
		if n >= k:
			break
		if Game.state.z.field.tiles[key] == "paddy":
			if Game.sim.apply("field", key, {"t": "tile", "id": id}).get("ok", false):
				n += 1


func _open(id: String) -> void:
	ui.state.sel_sp = ""
	ui.ai._pick(id)
	await _wait_busy()


## 줄이 넘치는 판: 두루미를 펼치고 계획의 답을 띄움(12월 11일부터 "자세히"는 근거 창으로 가서, 줄을 길게 하는 것은 계획의 답)
func _scene() -> void:
	Game.state.money = 60
	ui.refresh()
	await frames(2)
	await _open("crane")
	ui.ai._ask_plan("field", "crane")
	for i in 600:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	ui.refresh()
	await frames(8)
	# PC의 설계 높이는 1080이라 줄 일곱과 계획 답으로는 넘치지 않을 수 있음. 넘치는 판을 흉내 내려고 목록 끝에 빈 칸을 더함
	if not ui.is_phone():
		var pad := Control.new()
		pad.name = "TestPad"
		pad.custom_minimum_size.y = 900.0
		ui.ai.rows_box.add_child(pad)
		await frames(8)


func test_PC는_막대가_보이면_창이_넓어짐() -> bool:
	# 1920x540: 줄이 화면을 넘게 함
	await _boot(UiLayout.PC, Vector2i(1920, 540))
	await _scene()
	var bar := ui.ai.scroll.get_v_scroll_bar()
	ok(bar.visible, "줄이 넘쳐 막대가 보임")
	var extra := bar.get_combined_minimum_size().x + float(ui.ai.scroll.get_theme_constant("scrollbar_v_separation"))
	ok(extra > 0.0, "막대와 사이 띄움에 폭이 있음(PR 30 테마)")
	var aw := float(ui.ai.m.ai_w)
	eq(ui.ai.sheet.size.x, aw + extra, "창 너비는 ai_w에 막대 몫을 더함")
	# 줄들의 폭은 막대가 없을 때(굴림 칸 전체)와 같음
	eq(ui.ai.rows_box.size.x, ui.ai.scroll.size.x - extra, "줄들은 막대 왼쪽")
	ok(absf(ui.ai.rows_box.size.x - (aw - (ui.ai.sheet.size.x - ui.ai.scroll.size.x))) < 0.5, "줄들의 폭은 ai_w에서 창의 안쪽 여백만 뺀 것 " + str(ui.ai.rows_box.size.x))
	var sr := ui.ai.sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0).encloses(sr), "창이 화면 안")
	await _done()
	return true


func test_PC는_막대가_없으면_ai_w() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	ui.refresh()
	await frames(4)
	ok(not ui.ai.scroll.get_v_scroll_bar().visible, "줄이 짧으면 막대 없음")
	eq(ui.ai.sheet.size.x, float(ui.ai.m.ai_w), "창 너비는 ai_w 그대로")
	await _done()
	return true


func test_폰은_너비_그대로() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _scene()
	ok(ui.ai.scroll.get_v_scroll_bar().visible, "폰은 줄이 넘쳐 막대가 보임")
	eq(ui.ai.sheet.size.x, float(ui.ai.m.ai_w), "폰 창 너비는 ai_w 그대로")
	await _done()
	return true
