extends TestCase
## 폰 AI 판단 창: "모름" 뒤 첫 문장(닮은 실제 땅)만 보이고, 둘째 문장부터와 절충 한 줄은 "자세히"로 접힘(12월 9일, GD-50).
## 누르면 다 보이고 이름 줄은 그대로 보임. 다른 이웃을 고르면 다시 접힘. PC는 접지 않음.

const LONG := {
	"unknown": [
		"철원 동송읍의 논과 닮았어요. 물을 댄 논이 넓고 둘레에 갈대밭이 있는 곳이에요.",
		"숲이 이렇게 많은 들녘은 기록에 거의 없어서 AI에게 낯설어요.",
		"판단의 출처: 모델이 배운 것이 아니라 문헌 규칙(겨울 철새 서식지 조사)이에요.",
	],
	"tradeoff": "이 변화는 쇠기러기와 큰기러기에게 불리해요. 논이 줄면 겨울에 먹을 낟알이 줄어요.",
}

var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String, size: Vector2i) -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	GameUi.test_bars_folded = 0
	UiAiPanel.test_more = LONG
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


## 펼친 줄의 이름 줄과 올 가능성 줄이 굴림 칸 안에 보임
func _head_visible(tag: String, id: String) -> void:
	var row: Control = ui.ai.find_child("Row_" + id, true, false)
	ok(row != null, tag + ": 줄이 있음")
	if row == null:
		return
	var v: Control = row.get_child(0)
	var l1: Control = v.get_child(0)
	var l2: Control = v.get_child(1)
	var sr: Rect2 = ui.ai.scroll.get_global_rect().grow(1.0)
	ok(sr.encloses(l1.get_global_rect()), tag + ": 이름 줄이 보임 " + str(l1.get_global_rect()) + " / " + str(sr))
	ok(sr.encloses(l2.get_global_rect()), tag + ": 올 가능성 줄이 보임 " + str(l2.get_global_rect()) + " / " + str(sr))
	var sheet: Rect2 = ui.ai.sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0).encloses(sheet), tag + ": 창이 화면 안")
	if ui.tools.visible:
		ok(not sheet.intersects(ui.tools.get_global_rect()), tag + ": 창이 도구 칸과 겹치지 않음")


func _vis(id: String) -> Dictionary:
	var row: Control = ui.ai.find_child("Row_" + id, true, false)
	var u: Control = row.find_child("Unknown", true, false) if row != null else null
	var t: Control = row.find_child("Tradeoff", true, false) if row != null else null
	var shown := []
	if u != null:
		for c in u.get_children():
			shown.append((c as Control).is_visible_in_tree())
	return {"row": row, "lines": shown, "trade": t != null and t.is_visible_in_tree(), "more": row.find_child("More", true, false) if row != null else null}


func _unknown_id() -> String:
	for id in GameUi.shown_species("field").map(func(s): return s.id):
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		var u: Control = ui.ai.find_child("Unknown", true, false)
		if u != null and u.is_visible_in_tree():
			return id
	return ""


func test_폰은_첫_문장만_두고_접음() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	var id: String = await _unknown_id()
	ok(id != "", "모름 종이 있음")
	if id == "":
		await _done()
		return true
	var v := _vis(id)
	eq(v.lines, [true, false, false], "첫 문장만 보임")
	ok(not v.trade, "절충 한 줄은 접힘")
	ok(v.more != null and (v.more as Control).is_visible_in_tree(), "자세히 단추")
	if v.more != null:
		ok((v.more as Control).size.y >= float(UiLayout.MIN_BTN[UiLayout.PHONE]) - 0.5, "자세히는 누르는 크기")
		(v.more as Button).pressed.emit()
		await frames(6)
	v = _vis(id)
	eq(v.lines, [true, true, true], "누르면 다 보임")
	ok(v.trade, "절충 한 줄도 보임")
	ok(v.more != null and str((v.more as Button).text) == "자세히 접기", "접기 단추로 바뀜")
	_head_visible("펼친 뒤", id)
	# 다른 이웃을 골랐다가 돌아오면 다시 접힘
	ui.ai._pick(id)
	await frames(2)
	ui.ai._pick(id)
	await _wait_busy()
	eq(_vis(id).lines, [true, false, false], "다시 고르면 접힘")
	await _done()
	return true


func test_아는_종의_절충_한_줄도_접음() -> bool:
	await _boot(UiLayout.PHONE, Vector2i(1200, 540))
	ui.ai._pick("crane")
	await _wait_busy()
	var v := _vis("crane")
	eq(v.lines, [], "모름 문장 없음")
	ok(not v.trade and v.more != null, "절충은 자세히 뒤")
	_head_visible("두루미", "crane")
	await _done()
	return true


func test_PC는_접지_않음() -> bool:
	await _boot(UiLayout.PC, Vector2i(1920, 1080))
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	var id: String = await _unknown_id()
	if id != "":
		var v := _vis(id)
		eq(v.lines, [true, true, true], "PC는 다 보임")
		ok(v.trade and v.more == null, "PC: 절충 보이고 자세히 단추 없음")
	ok(id != "", "PC 모름 종")
	await _done()
	return true
