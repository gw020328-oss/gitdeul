extends TestCase
## 계획 세우기의 설명(3차 회의 민영: "누르면 뭐가 되는지, 어디서 확인하는지 모르겠다").
## 답을 받기 전에는 단추 아래에 세 줄(무엇을 해 주는지, 누르면 땅과 돈은 그대로, 칠할 때 돈이 들고 방금 칠한 것은 되돌림).
## 답이 오면 답이 대신 말하고 설명은 사라짐. 귀띔 자리의 글은 설명과 같은 말을 되풀이하지 않음.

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


func test_계획_세우기의_설명() -> bool:
	await _boot()
	Game.state.money = 40
	ui.state.sel_sp = ""
	ui.ai._pick("crane")
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(4)
	var note: Control = ui.ai.find_child("PlanNote", true, false)
	ok(note != null and note.is_visible_in_tree(), "답 전에는 설명이 보임")
	eq(Array(_texts(note)), UiAiPanel.plan_note_lines(), "설명 세 줄")
	# 폰 상자에서 굴리지 않고 설명이 다 보임(12월 11일: 셋째 줄 "되돌릴 수 있어요"가 상자 아래로 잘렸음)
	if note != null:
		var sr: Rect2 = ui.ai.scroll.get_global_rect().grow(1.0)
		ok(sr.encloses(note.get_global_rect()), "설명이 굴림 없이 다 보임 " + str(note.get_global_rect()) + " / " + str(sr))
		for l in note.get_children():
			eq((l as Label).get_line_count(), 1, "설명 한 줄은 한 줄에: " + UiKit.plain((l as Label).text))
	var money0: float = Game.state.money
	var tiles0: Dictionary = Game.state.z.field.tiles.duplicate()
	ui.ai._ask_plan("field", "crane")
	for i in 600:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	ui.refresh()
	await frames(4)
	eq(Game.state.money, money0, "계획을 세워도 돈은 그대로")
	eq(Game.state.z.field.tiles, tiles0, "계획을 세워도 판은 그대로")
	ok(ui.ai.find_child("PlanNote", true, false) == null, "답이 오면 설명은 사라짐")
	ok(ui.ai.find_child("PlanAnswer", true, false) != null, "답이 보임")
	# 귀띔 자리의 글이 설명과 같은 말을 하지 않음
	var row: Control = ui.ai.find_child("Row_crane", true, false)
	var all := "\n".join(_texts(row))
	ok(not all.contains("여러 칸을 함께 바꾸는 길을 찾아봐요"), "귀띔 자리에 계획 설명을 되풀이하지 않음")
	await _done()
	return true
