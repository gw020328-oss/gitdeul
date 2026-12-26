extends TestCase
## 부르는 길 찾기를 누르기 전과 누른 뒤(3차 회의 민영: "누르면 뭐가 되는지 모르겠다", 12월 26일 규원: "왜 있는지 잘 모르겠네").
## 누르기 전에는 까닭 한 줄과 단추 하나뿐. 답은 폰 상자에서 굴리지 않고 다 보이고, 돈과 땅은 그대로임.

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot() -> void:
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
	ui.refresh()
	await frames(4)
	eq(Game.state.money, money0, "길을 찾아도 돈은 그대로")
	eq(Game.state.z.field.tiles, tiles0, "길을 찾아도 판은 그대로")
	var ans: Control = ui.ai.find_child("PlanAnswer", true, false)
	ok(ans != null, "답이 보임")
	if ans != null:
		var sr: Rect2 = ui.ai.scroll.get_global_rect().grow(1.0)
		ok(sr.encloses(ans.get_global_rect()), "답이 굴림 없이 다 보임 " + str(ans.get_global_rect()) + " / " + str(sr))
	await _done()
	return true
