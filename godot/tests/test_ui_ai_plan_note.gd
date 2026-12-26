extends TestCase
## 길잡이를 누르기 전과 누른 뒤(3차 회의 민영: "누르면 뭐가 되는지 모르겠다", 12월 26일 규원: "왜 있는지 잘 모르겠네").
## 누르기 전에는 까닭 한 줄과 단추 하나뿐. 누르면 예보 창이 접히고 할 일 카드 하나만 뜸. 돈과 땅은 그대로임.

var main: Node
var ui: GameUi
var _size0: Vector2i
## 이 시험은 1.0의 글 꼴을 봄(GD-66: 글 줄인 꼴에서는 이 글이 한 겹 뒤로 감. 그쪽은 test_ui_settle_need.gd)
var _compact0 := true


func _boot() -> void:
	_compact0 = UiToolBar.compact
	UiToolBar.compact = false
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PHONE
	GameUi.test_bars_folded = 0
	UiLayout.use_override_insets = true
	UiLayout.override_insets = Rect2(162, 0, 162, 58)
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game._set_input_kind(Game.INPUT_TOUCH)
	Game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1200, 540)
	ui.state.ai_open = true
	ui.relayout()
	await frames(3)


func _done() -> void:
	UiToolBar.compact = _compact0
	GameUi.test_bars_folded = -1
	UiLayout.use_override_insets = false
	UiLayout.override_insets = Rect2()
	UiLayout.override_kind = ""
	tree.root.size = _size0
	Game.sim.paused = false
	ui.ai._plan = {"key": "", "busy": false, "res": null}
	main.queue_free()
	await frames(2)


func _texts(c: Control) -> PackedStringArray:
	var out := PackedStringArray()
	if c == null:
		return out
	for l in c.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append(UiKit.plain((l as Label).text).replace(UiKit.WJ, ""))
	return out


func test_누르기_전과_뒤() -> bool:
	await _boot()
	Game.state.money = 40
	ui.state.sel_sp = ""
	ui.ai._pick("crane")
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(4)
	var row0: Control = ui.ai.find_child("Row_crane", true, false)
	ok(ui.ai.find_child("PlanGo", true, false) != null, "단추")
	eq(ui.ai.find_child("Plan", true, false).get_child_count(), 1, "단추 말고 다른 것이 없음")
	ok(_texts(row0).size() <= 3, "누르기 전의 글은 이름과 까닭뿐 " + str(_texts(row0)))
	var money0: float = Game.state.money
	var tiles0: Dictionary = Game.state.z.field.tiles.duplicate()
	ui.ai._ask_plan("field", "crane")
	for i in 600:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	await frames(4)
	eq(Game.state.money, money0, "길잡이를 시작해도 돈은 그대로")
	eq(Game.state.z.field.tiles, tiles0, "길잡이를 시작해도 판은 그대로")
	ok(not ui.ai.sheet.visible, "예보 창이 접힘")
	ok(ui.guide.visible, "할 일 카드가 뜸")
	ok(_texts(ui.guide).size() <= 5, "카드의 글은 할 일과 셈과 돈뿐 " + str(_texts(ui.guide)))
	await _done()
	return true
