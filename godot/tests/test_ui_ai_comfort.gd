extends TestCase
## AI 판단 창의 편안함 막대(GD-63): 만난 이웃의 이름 줄 아래에 편안함만큼 채운 막대가 있고, 머묾 자리에 눈금이 있음.
## 아직 못 만난 이웃과 이미 깃든 이웃에는 없음. 폰 배치에서 막대가 줄과 화면 밖으로 나가지 않고 이름 줄과 겹치지 않음.

var main: Node
var ui: GameUi
var _size0: Vector2i
## 이 시험은 1.0의 글 꼴을 봄(GD-66: 글 줄인 꼴에서는 이 글이 한 겹 뒤로 감. 그쪽은 test_ui_settle_need.gd)
var _compact0 := true


func _boot(kind: String, size: Vector2i) -> void:
	_compact0 = UiToolBar.compact
	UiToolBar.compact = false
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
	UiToolBar.compact = _compact0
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


## 네 이웃을 들름(25), 머묾(75), 깃듦(100), 아직 못 만남으로 둠. 돌려주는 것은 그 id 넷
func _stage_four() -> Array:
	var ids: Array = GameUi.shown_species("field").map(func(s): return s.id)
	Game.state.met[ids[0]] = 1
	Game.state.comfort[ids[0]] = 25
	Game.state.met[ids[1]] = 1
	Game.state.comfort[ids[1]] = 75
	Game.state.met[ids[2]] = 1
	Game.state.comfort[ids[2]] = 100
	Game.state.met.erase(ids[3])
	Game.state.comfort[ids[3]] = 0
	ui.ai.refresh()
	await frames(3)
	return [ids[0], ids[1], ids[2], ids[3]]


func _bar(id: String) -> UiKit.Comfort:
	var row: Control = ui.ai.find_child("Row_" + id, true, false)
	if row == null:
		return null
	return row.find_child("Comfort", true, false) as UiKit.Comfort


func _check(tag: String) -> void:
	var ids: Array = await _stage_four()
	var b0 := _bar(ids[0])
	var b1 := _bar(ids[1])
	ok(b0 != null and b1 != null, tag + ": 들름과 머묾의 줄에 막대가 있음")
	ok(_bar(ids[2]) == null, tag + ": 깃든 이웃에는 막대가 없음")
	ok(_bar(ids[3]) == null, tag + ": 아직 못 만난 이웃에는 막대가 없음")
	if b0 == null or b1 == null:
		return
	near(b0.value, 0.25, 1e-6, tag + ": 편안함 25는 4분의 1")
	near(b1.value, 0.75, 1e-6, tag + ": 편안함 75는 4분의 3")
	near(b0.mark, 0.5, 1e-6, tag + ": 머묾 눈금은 절반 자리")
	eq(b0.st, 1, tag + ": 들름 빛깔")
	eq(b1.st, 2, tag + ": 머묾 빛깔")
	var view := Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0)
	for id in [ids[0], ids[1]]:
		var row: Control = ui.ai.find_child("Row_" + str(id), true, false)
		var b := _bar(str(id))
		var br := b.get_global_rect()
		ok(br.size.x > float(ui.ai.m.btn) and br.size.y >= 6.0, tag + ": 막대가 보일 만한 크기 " + str(br.size))
		ok(row.get_global_rect().grow(1.0).encloses(br), tag + ": 막대가 줄 안에 있음")
		ok(view.encloses(Rect2(br.position.x, 0.0, br.size.x, 1.0)), tag + ": 막대가 화면 옆으로 나가지 않음")
		var head: Control = b.get_parent()
		var l1: Control = head.get_child(0)
		ok(br.position.y >= l1.get_global_rect().end.y - 0.5, tag + ": 막대가 이름 줄 아래에 있고 겹치지 않음")
		ok(row.find_child("ComfortCap", true, false) == null, tag + ": 접힌 줄에는 설명 글이 없음")
	# 고른 줄에는 막대가 무엇인지 한 줄
	ui.state.sel_sp = ""
	ui.ai._pick(str(ids[0]))
	await _wait_busy()
	var on_row: Control = ui.ai.find_child("Row_" + str(ids[0]), true, false)
	var cap: Label = on_row.find_child("ComfortCap", true, false) as Label
	ok(cap != null, tag + ": 고른 줄에는 막대의 뜻 한 줄")
	if cap != null:
		ok(on_row.get_global_rect().grow(1.0).encloses(Rect2(cap.get_global_rect().position.x, on_row.get_global_rect().position.y, cap.get_global_rect().size.x, 1.0)), tag + ": 설명 글이 줄 밖으로 밀리지 않음")
	var v: Control = on_row.get_child(0)
	eq(v.get_child(0).name, &"Head", tag + ": 첫 칸은 이름 줄과 막대의 묶음")
	ok(v.get_child_count() >= 2 and v.get_child(1).name != &"Comfort", tag + ": 둘째 칸은 그대로 할 것 한 문장")


func test_폰_이웃_줄에_편안함_막대() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	await _check("폰")
	await _done()
	return true


func test_PC_이웃_줄에_편안함_막대() -> bool:
	await _boot(UiLayout.PC, Vector2i(1280, 720))
	await _check("PC")
	await _done()
	return true


func test_막대_셈() -> bool:
	var b := UiKit.Comfort.new(40.0, 50.0, 100.0, 1)
	near(b.value, 0.4, 1e-6, "편안함 40")
	near(b.mark, 0.5, 1e-6, "머묾 50")
	b.free()
	var over := UiKit.Comfort.new(140.0, 30.0, 60.0, 9)
	near(over.value, 1.0, 1e-6, "넘치면 끝까지만")
	near(over.mark, 0.5, 1e-6, "기준이 달라도 비율로")
	eq(over.st, 3, "단계는 1~3")
	over.free()
	return true
