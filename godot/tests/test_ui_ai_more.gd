extends TestCase
## "모름" 뒤의 문장(닮은 실제 땅, 낯선 까닭, 판단의 출처)과 절충 한 줄(12월 9일, GD-50).
## 12월 11일(3차 회의 민영): 상자 안에서 "자세히"로 접던 것을 근거 창으로 옮김. 상자의 줄에는 없고, 근거 창에는 다 보임.
## 상자의 고른 줄은 짧아져 이름 줄이 늘 보임. 폰과 PC가 같음.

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
	# 둘째 줄(할 것 한 문장의 머리). 12월 11일부터 올 가능성 낱말은 근거 창에 있고, 둘째 칸은 귀띔과 계획을 담아 길 수 있어 머리만 봄
	var l2r := l2.get_global_rect()
	l2r.size.y = minf(l2r.size.y, float(ui.ai.m.btn))
	ok(sr.encloses(l2r), tag + ": 둘째 줄의 머리가 보임 " + str(l2r) + " / " + str(sr))
	var sheet: Rect2 = ui.ai.sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, ui.ai.sheet.get_viewport_rect().size).grow(1.0).encloses(sheet), tag + ": 창이 화면 안")
	if ui.tools.visible:
		ok(not sheet.intersects(ui.tools.get_global_rect()), tag + ": 창이 도구 칸과 겹치지 않음")


## 상자의 줄과 근거 창에서 "모름" 뒤 문장과 절충이 보이는가
func _where(id: String) -> Dictionary:
	var row: Control = ui.ai.find_child("Row_" + id, true, false)
	var in_row := row != null and (row.find_child("Unknown", true, false) != null or row.find_child("Tradeoff", true, false) != null or row.find_child("More", true, false) != null)
	ui.ai.open_basis(id)
	await frames(3)
	var u: Control = ui.ai.basis.find_child("Unknown", true, false)
	var t: Control = ui.ai.basis.find_child("Tradeoff", true, false)
	var lines := 0
	if u != null:
		for c in u.get_children():
			if (c as Control).is_visible_in_tree():
				lines += 1
	var trade := t != null and t.is_visible_in_tree()
	ui.ai.basis.close()
	await frames(1)
	return {"in_row": in_row, "lines": lines, "trade": trade}


func _unknown_id() -> String:
	for id in GameUi.shown_species("field").map(func(s): return s.id):
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		var r: Dictionary = {}
		for x in ui.ai._rows("field", Game.content.zone("field"), Game.rules.counts("field")):
			if x.id == id:
				r = x
		if bool(r.get("unk", false)) or bool(r.get("usp", false)) or bool(r.get("silent", false)):
			return id
	return ""


func _run(kind: String, size: Vector2i, tag: String) -> void:
	await _boot(kind, size)
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	var id: String = await _unknown_id()
	ok(id != "", tag + ": 모름 종")
	if id != "":
		var w: Dictionary = await _where(id)
		ok(not w.in_row, tag + ": 상자의 줄에는 모름 뒤 문장, 절충, 자세히가 없음")
		eq(w.lines, 3, tag + ": 근거 창에 모름 뒤 문장 셋")
		ok(w.trade, tag + ": 근거 창에 절충 한 줄")
		_head_visible(tag + " " + id, id)
	# 아는 종(처음 땅)도 절충은 근거 창에만
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	ui.relayout()
	await frames(2)
	ui.state.sel_sp = ""
	ui.ai._pick("wfgoose")
	await _wait_busy()
	var w2: Dictionary = await _where("wfgoose")
	ok(not w2.in_row, tag + ": 아는 종도 상자에 절충이 없음")
	ok(w2.trade, tag + ": 아는 종의 절충은 근거 창에")
	_head_visible(tag + " wfgoose", "wfgoose")
	await _done()


func test_폰_모름_뒷말은_근거_창에() -> bool:
	await _run(UiLayout.PHONE, Vector2i(1200, 540), "폰")
	return true


func test_PC_모름_뒷말은_근거_창에() -> bool:
	await _run(UiLayout.PC, Vector2i(1920, 1080), "PC")
	return true
