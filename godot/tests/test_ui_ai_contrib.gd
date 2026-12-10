extends TestCase
## AI 판단 창의 점수 기여표(Game.contrib, core/contrib.gd). 사양: model/experiments/score_contrib/앱_사양.md
## 12월 11일(3차 회의 민영)부터 기여표는 상자가 아니라 근거 창에 있음. 근거 창에서 기여표의 줄이 먼저, 그다음 판단 글(Why).
## 줄은 폰과 PC 모두 다 보이고, 막대(숫자 없이, 색과 함께 글과 방향으로 올림, 내림)와 끝의 한 줄이 그 아래.
## 모름이면 자리째 없음. 상자에는 기여표가 없고, 펼친 줄의 이름은 늘 보임.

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


func _row(id: String) -> Control:
	return ui.ai.find_child("Row_" + id, true, false)


func _texts(c: Control) -> PackedStringArray:
	var out := PackedStringArray()
	if c == null:
		return out
	for l in c.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append(UiKit.plain((l as Label).text).replace(UiKit.WJ, ""))
	return out


func _open(id: String) -> void:
	ui.state.sel_sp = ""
	ui.ai._pick(id)
	await _wait_busy()


## 근거 창을 열고 그 이웃의 몫을 돌려줌. 닫는 것은 부른 쪽
func _basis(id: String) -> Control:
	ui.ai.open_basis(id)
	await frames(3)
	return ui.ai.basis.find_child("BasisSp", true, false)


func _close() -> void:
	ui.ai.basis.close()
	await frames(1)


## 근거 창의 차례: 기여표가 판단 글(Why)보다 먼저, 줄 글은 Game.contrib 그대로. 상자에는 기여표가 없음
func _order(tag: String, id: String) -> Dictionary:
	var c: Dictionary = Game.contrib("field", id)
	ok(_row(id).find_child("Contrib", true, false) == null and _row(id).find_child("ContribDetail", true, false) == null, tag + ": 상자에는 기여표가 없음")
	var bs: Control = await _basis(id)
	ok(bs != null, tag + ": 근거 창의 이웃 몫")
	if bs == null:
		return c
	var cb: Control = bs.find_child("Contrib", true, false)
	var why: Control = bs.find_child("Why", true, false)
	if not bool(c.get("shown", false)):
		ok(cb == null, tag + ": 모름이면 기여표 자리가 없음")
		ok(bs.find_child("ContribDetail", true, false) == null, tag + ": 막대도 없음")
		await _close()
		return c
	ok(cb != null and why != null, tag + ": 기여표와 판단 글")
	if cb != null and why != null:
		ok(cb.get_index() < why.get_index() and cb.get_parent() == why.get_parent(), tag + ": 기여표가 판단 글보다 먼저")
		eq(Array(_texts(cb)), Array(c.lines), tag + ": 줄 모두")
	await _close()
	return c


func _detail(tag: String, id: String, c: Dictionary) -> void:
	var bs: Control = await _basis(id)
	var d: Control = bs.find_child("ContribDetail", true, false) if bs != null else null
	ok(d != null, tag + ": 근거 창에 막대")
	if d == null:
		await _close()
		return
	var t := "\n".join(_texts(d))
	ok(t.contains(str(c.note)), tag + ": 끝의 한 줄")
	var rx := RegEx.create_from_string("[0-9]")
	ok(rx.search(t) == null, tag + ": 숫자가 보이지 않음 " + t)
	for b in c.bars:
		var bar: Control = d.find_child("Len_" + str(b.name), true, false)
		var dl: Label = d.find_child("Dir_" + str(b.name), true, false)
		ok(bar != null and bar.is_visible_in_tree() and bar.size.x > 0.0, tag + " " + str(b.name) + ": 막대")
		ok(dl != null and UiKit.plain(dl.text) == ("올림" if b.dir == "up" else "내림"), tag + " " + str(b.name) + ": 색 말고 글로도 방향")
		var nm: Control = d.find_child("Bar_" + str(b.name), true, false)
		ok(nm != null and "\n".join(_texts(nm)).contains(str(b.name) + (" 늘어" if b.change == "more" else " 줄어")), tag + " " + str(b.name) + ": 늘어, 줄어")
	var sr: Rect2 = ui.ai.basis.sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, ui.ai.basis.get_viewport_rect().size).grow(1.0).encloses(sr), tag + ": 근거 창이 화면 안")
	await _close()


func _run(kind: String, size: Vector2i) -> void:
	await _boot(kind, size)
	var tag := "폰" if kind == UiLayout.PHONE else "PC"
	var ids: Array = GameUi.shown_species("field").map(func(s): return s.id)
	# 1) 처음 땅 그대로: 바꾼 땅이 없다는 한 줄(두루미는 잠자리 줄을 더함), 막대 없음
	for id in ids:
		await _open(id)
		var c: Dictionary = await _order(tag + " 처음 " + id, id)
		if bool(c.get("shown", false)):
			eq(c.lines[0], "처음 땅과 견주어 판단을 크게 바꾼 땅은 아직 없어요.", tag + " 처음 " + id + ": 첫 줄")
			eq(c.bars.size(), 0, tag + " 처음 " + id + ": 막대 없음")
		_head_visible(tag + " 처음 " + id, id)
	# 2) 보통 판: 습지와 물을 칠해 올린 땅과 내린 땅이 다 있는 종을 찾음
	_paint("marsh", 3)
	_paint("water", 2)
	ui.refresh()
	await frames(2)
	var both := 0
	var crane_seen := false
	for id in ids:
		await _open(id)
		var c: Dictionary = await _order(tag + " 보통 " + id, id)
		if id == "crane" and bool(c.get("shown", false)):
			crane_seen = true
			ok(str(c.lines[-1]).begins_with("잠잘 물가"), tag + ": 두루미의 잠자리 줄")
			var bs: Control = await _basis(id)
			ok(bs != null and "\n".join(_texts(bs)).contains(str(c.lines[-1])), tag + ": 잠자리 줄이 근거 창에 보임")
			await _close()
		if not bool(c.get("shown", false)) or c.bars.is_empty():
			continue
		var dirs := {}
		for b in c.bars:
			dirs[b.dir] = true
		if dirs.size() == 2:
			both += 1
		await _detail(tag + " 보통 " + id, id, c)
		_head_visible(tag + " 근거 뒤 " + id, id)
	ok(both >= 1, tag + ": 올린 땅과 내린 땅이 다 있는 종 " + str(both))
	ok(crane_seen, tag + ": 두루미를 지남")
	# 3) 모름인 판(새 판에서 습지를 많이)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	ui.relayout()
	await frames(2)
	_paint("marsh", 12)
	ui.refresh()
	await frames(2)
	var unk := 0
	for id in ids:
		await _open(id)
		var w: Label = _row(id).find_child("Say", true, false)
		if w != null and UiKit.plain(w.text).contains("본 적이 없어요"):
			unk += 1
			await _order(tag + " 모름 " + id, id)
			_head_visible(tag + " 모름 " + id, id)
	ok(unk >= 1, tag + ": 모름 종 " + str(unk))
	await _done()


func test_폰_기여표() -> bool:
	await _run(UiLayout.PHONE, Vector2i(1200, 540))
	return true


func test_PC_기여표() -> bool:
	await _run(UiLayout.PC, Vector2i(1920, 1080))
	return true
