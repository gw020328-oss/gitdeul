extends TestCase
## 폰 AI 판단 창에서 이웃을 펼쳤을 때(12월 8일, 1.0.4에서 팀원이 겪음).
## 귀띔 줄의 글이 hbox에서 넓이를 못 받아 한 글자씩 세로로 내려가고, 칩이 그 높이만큼 늘어나고, 창이 도구 칸 뒤로 넘쳤음.
## 일곱 종을 하나씩 펼쳐: 글이 한두 글자 넓이로 줄지 않음, 칩은 제 높이, 창은 화면과 도구 칸 위에서 끝남, 고른 줄의 단추는 눌림.
## 귀띔 칩이 있는 판(L < 2), 머묾 귀띔(L == 2), 계획 답이 있는 판을 모두 지남.

var main: Node
var ui: GameUi
var _size0: Vector2i
var seen := {}


func _boot() -> void:
	_size0 = tree.root.size
	UiLayout.override_kind = UiLayout.PHONE
	GameUi.test_bars_folded = 0
	# 폰의 안전 영역(노치, 아래 막대) 흉내. 그림 찍기(ui_shots.gd)와 같은 값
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
	ui.relayout()
	await frames(2)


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


func _wait_busy() -> void:
	for i in 300:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(4)


## 칸 몇 개를 바꿈(판마다 귀띔이 달라지게)
func _paint(id: String, k: int) -> void:
	Game.state.money = 500
	var n := 0
	var keys: Array = Game.state.z.field.tiles.keys()
	keys.sort()
	for key in keys:
		if n >= k:
			break
		if Game.state.z.field.tiles[key] in ["paddy", "grass"]:
			if Game.sim.apply("field", key, {"t": "tile", "id": id}).get("ok", false):
				n += 1


func _check(tag: String) -> void:
	var m: Dictionary = ui.ai.m
	var sheet: Control = ui.ai.sheet
	var vp := sheet.get_viewport_rect().size
	var r := sheet.get_global_rect()
	ok(Rect2(Vector2.ZERO, vp).grow(1.0).encloses(r), tag + ": 창이 화면 안 " + str(r))
	if ui.tools.visible:
		var tb := ui.tools.get_global_rect()
		ok(not r.intersects(tb), tag + ": 창이 도구 칸과 겹치지 않음 " + str(r) + " / " + str(tb))
	var sr: Rect2 = ui.ai.scroll.get_global_rect()
	ok(r.grow(1.0).encloses(sr), tag + ": 굴림 칸이 창 안")
	# 글이 있는 Label은 한두 글자 넓이로 줄지 않음
	for l in sheet.find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or lb.autowrap_mode == TextServer.AUTOWRAP_OFF:
			continue
		var t := UiKit.plain(lb.text).replace(UiKit.WJ, "")
		if t.length() < 4:
			continue
		var fs := float(lb.get_theme_font_size("font_size"))
		ok(lb.size.x >= fs * 4.0, tag + ": 글의 넓이 " + str(lb.size.x) + " (" + t.left(16) + ")")
		ok(lb.get_line_count() <= maxi(1, t.length() / 3), tag + ": 줄 수 " + str(lb.get_line_count()) + " (" + t.left(16) + ")")
	for c in sheet.find_children("HintChip", "Button", true, false):
		var b := c as Button
		ok(b.size.y <= float(m.btn) * 1.3, tag + ": 칩은 제 높이 " + str(b.size.y) + " / " + str(m.btn))
		seen["chip"] = true


func test_폰에서_일곱_종을_펼쳐도_창이_깨지지_않음() -> bool:
	await _boot()
	ui.state.ai_open = true
	ui.relayout()
	await frames(2)
	var ids: Array = GameUi.shown_species("field").map(func(s): return s.id)
	eq(ids.size(), 7, "들녘 일곱 종")
	var boards := [["처음 판", "", 0], ["습지 여섯", "marsh", 6], ["물 열", "water", 10]]
	for bd in boards:
		if str(bd[1]) != "":
			_paint(str(bd[1]), int(bd[2]))
			ui.refresh()
			await frames(2)
		for id in ids:
			ui.state.sel_sp = ""
			ui.ai._pick(id)
			await _wait_busy()
			var row: Control = ui.ai.find_child("Row_" + id, true, false)
			var t := ""
			if row != null:
				for l in row.find_children("*", "Label", true, false):
					t += (l as Label).text.replace(UiKit.WJ, "")
			if t.contains("머물게"):
				seen["stay"] = true
			_check(str(bd[0]) + " " + id)
	# 계획 답이 있는 판
	for id in ids:
		if not UiAiPanel.plan_available("field", id):
			continue
		ui.state.sel_sp = ""
		ui.ai._pick(id)
		await _wait_busy()
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, Game.rules.counts("field")), "busy": false, "res": {"ok": false, "reason": "no_valid"}}
		ui.refresh()
		await frames(4)
		if ui.ai._plan.res != null:
			seen["plan"] = true
		_check("계획 " + id)
		break
	ok(seen.get("chip", false), "귀띔 칩이 나온 판을 지남")
	ok(seen.get("stay", false), "머묾 귀띔이 나온 판을 지남")
	ok(seen.get("plan", false), "계획 답이 나온 판을 지남")
	await _done()
	return true


## 띠를 접으면 창이 그만큼 더 내려와도 됨. 접어도 펴도 도구 칸과 겹치지 않음
func test_띠를_접으면_창이_더_씀() -> bool:
	await _boot()
	ui.state.ai_open = true
	_paint("marsh", 3)
	ui.relayout()
	await frames(2)
	ui.ai._pick("swan")
	await _wait_busy()
	_check("펴짐")
	var open_room := ui.tools.get_global_rect().position.y
	ui.set_bars_folded(true)
	await frames(4)
	_check("접힘")
	ok(ui.tools.get_global_rect().position.y >= open_room - 1.0, "접힌 단추는 펴진 띠보다 위로 오지 않음")
	await _done()
	return true


## 창이 열린 동안 창 밖(도구 칸)과 창 안(칩, 굴림)이 모두 눌림
func test_창_안과_밖이_모두_눌림() -> bool:
	await _boot()
	_paint("marsh", 3)
	ui.state.ai_open = true
	ui.relayout()
	await frames(2)
	ui.ai._pick("swan")
	await _wait_busy()
	var sheet: Control = ui.ai.sheet
	var vp := sheet.get_viewport_rect().size
	# 도구 칸의 칩 가운데를 누르면 그 칩이 받음
	var chip: Control = ui.tools.find_child("Chip_water", true, false)
	ok(chip != null, "도구 칸의 물 칩")
	if chip != null:
		var at := chip.get_global_rect().get_center()
		ok(not sheet.get_global_rect().has_point(at), "칩이 창 밖에 있음")
		ok(_top_at(at) == chip or chip.is_ancestor_of(_top_at(at)), "도구 칸 칩이 눌림 " + str(_top_at(at)))
	# 창 안의 귀띔 칩이나 굴림 칸
	var hc: Control = sheet.find_child("HintChip", true, false)
	if hc != null and hc.is_visible_in_tree():
		var c := hc.get_global_rect().get_center()
		ok(Rect2(Vector2.ZERO, vp).has_point(c), "귀띔 칩이 화면 안")
		ok(_top_at(c) == hc, "귀띔 칩이 눌림 " + str(_top_at(c)))
	await _done()
	return true


## 그 자리에서 가장 위에 있고 마우스를 받는 Control(고도의 gui 고르기와 같은 차례: 나중 것이 위)
func _top_at(p: Vector2) -> Control:
	var best: Control = null
	for c in ui.find_children("*", "Control", true, false):
		var cc := c as Control
		if not cc.is_visible_in_tree() or cc.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if cc.get_global_rect().has_point(p):
			best = cc
	return best
