extends TestCase
## 화면 틀(G7)의 조각: 결산 창의 글, AI 패널(가능성, 까닭, 귀띔, 살펴보는 중), 도구 칸, 누르는 것 가리기, 개발용 띠.

var game: Node
var main: Node
var ui: GameUi
var _size0: Vector2i


func _boot(kind: String = UiLayout.PC) -> void:
	game = tree.root.get_node("Game")
	_size0 = tree.root.size
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	game.new_game()
	game.set_mode(Game.MODE_TEND)
	tree.root.size = Vector2i(1920, 1080)
	ui.relayout()
	await frames(2)


func _done() -> void:
	UiLayout.override_kind = ""
	tree.root.size = _size0
	game.sim.paused = false


func _web_ui() -> String:
	var path := ProjectSettings.globalize_path("res://").path_join("../game/demo/js/ui.js")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t


func _texts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for c in n.find_children("*", "Label", true, false):
		out.append(UiKit.plain((c as Label).text))
	return out


func test_결산_창의_줄은_규칙의_글과_같음() -> bool:
	await _boot()
	# 칸을 몇 개 바꾸고 아이템을 놓아 결산에 줄이 생기게 함
	game.state.money = 999
	var n := 0
	for k in game.state.z.field.tiles.keys():
		if game.state.z.field.tiles[k] == "paddy" and n < 3:
			var r: Dictionary = game.sim.apply("field", k, {"t": "tile", "id": "marsh"})
			if r.get("ok", false):
				n += 1
	ok(n > 0, "칸을 바꿈")
	ui.open_settlement(true)
	await frames(1)
	ok(ui.settlement.visible, "결산 창이 열림")
	ok(game.sim.paused, "결산 동안 시간이 멈춤")
	var st: Dictionary = game.sim.settlement()
	eq(ui.settlement.shown_rows, st.rows, "보인 줄이 Game.sim.settlement().rows 와 같음")
	var shown := _texts(ui.settlement.get_node("Sheet"))
	for r in st.rows:
		ok(str(r[0]) in shown and str(r[1]) in shown, "줄의 글이 그대로 보임: " + str(r[0]) + " / " + str(r[1]))
	ok((Num.js_str(game.state.day) + "일째의 결산") in shown, "제목")
	# 웹 판 ui.js 와 같은 글(화면이 덧붙이는 말)
	var web := _web_ui()
	ok(web != "", "웹 판 ui.js 를 읽음")
	for w in ["일째의 결산", "오늘 한 일", "달라진 것", "둘러보기만 했어요", "땅은 그대로예요", "오늘 돈 ", "잠자리에 들기", "조금 더 있기"]:
		ok(web.contains(w), "웹 판에 있는 글: " + w)
	# 이 문장은 1.1에서 고도 판만 쉬운 말로 바꿔 웹 판과 견주지 않음
	ok(ui.settlement.shown_note.begins_with("예보가 높아도 매번 오지는 않아요. "), "처음 한 번 하는 말: " + ui.settlement.shown_note)
	ok(ui.settlement.shown_note.ends_with("오늘 돈 " + ("+" if float(st.moneyDelta) >= 0 else "") + Num.js_str(st.moneyDelta)), "오늘 돈")
	ok(ui.settlement.get_node_or_null("Sheet") != null and ui.settlement.find_child("Stay", true, false) == null, "밤이 깊어 연 결산은 '조금 더 있기'가 없음")
	ui.settlement.close()
	ok(not game.sim.paused, "닫으면 시간이 다시 감")
	_done()
	return true


func test_빈_하루의_결산() -> bool:
	await _boot()
	ui.open_settlement(true)
	await frames(1)
	var st: Dictionary = game.sim.settlement()
	if (st.rows as Array).is_empty():
		eq(ui.settlement.shown_rows, [["둘러보기만 했어요", "땅은 그대로예요"]], "한 일이 없으면 웹 판과 같은 한 줄")
	ui.settlement.close()
	_done()
	return true


func test_잠들면_다음_아침() -> bool:
	await _boot()
	var d0 := int(game.state.day)
	ui.open_settlement(true)
	await frames(1)
	(ui.settlement.find_child("Sleep", true, false) as Button).pressed.emit()
	await frames(60)
	eq(int(game.state.day), d0 + 1, "다음 날")
	ok(not ui.settlement.visible, "창이 닫힘")
	_done()
	return true


func test_AI_패널의_줄은_규칙의_가능성과_같음() -> bool:
	await _boot()
	ui.state.ai_pc_open = true
	ui.refresh()
	await frames(1)
	var n: Dictionary = game.rules.counts("field")
	var z: Dictionary = game.content.zone("field")
	for sp in z.species:
		var row: Control = ui.ai.find_child("Row_" + sp.id, true, false)
		ok(row != null, "줄이 있음: " + sp.id)
		if row == null:
			continue
		var mt: UiKit.Meter = null
		for c in row.find_children("*", "Control", true, false):
			if c is UiKit.Meter:
				mt = c
		ok(mt != null, "막대가 있음: " + sp.id)
		var silent: bool = game.rules.silent(sp.id) or game.rules.unknown("field", n) or game.rules.unknown_sp(sp.id, n)
		eq(mt.silent, silent, "모름 표시가 규칙과 같음: " + sp.id)
		if not silent:
			eq(mt.lv, game.rules.level(game.rules.score(sp.id, n)), "가능성 단계가 규칙과 같음: " + sp.id)
	_done()
	return true


func test_고른_이웃의_까닭과_귀띔() -> bool:
	await _boot()
	ui.state.ai_pc_open = true
	game.rules.fm.clear_cache()
	# 가능성이 낮은 이웃을 고름
	var n: Dictionary = game.rules.counts("field")
	var pick := ""
	for sp in game.content.zone("field").species:
		if not game.rules.silent(sp.id) and game.rules.level(game.rules.score(sp.id, n)) < 2:
			pick = sp.id
			break
	ok(pick != "", "낮거나 보통인 이웃이 있음")
	ui.ai._pick(pick)
	await frames(1)
	var busy := ui.ai.find_child("Busy", true, false)
	ok(busy != null, "셈이 끝나기 전에는 '살펴보는 중'")
	var t := 0
	while ui.ai.find_child("Busy", true, false) != null and t < 600:
		await frames(1)
		t += 1
	ok(ui.ai.find_child("Busy", true, false) == null, "셈이 끝나면 글이 옴(%d장면)" % t)
	# 까닭 한 줄은 근거 창에(12월 11일, 3차 회의 민영: 상자에는 할 것 한 문장만)
	ok(ui.ai.find_child("Why", true, false) == null, "상자에는 까닭 줄이 따로 없음")
	ui.ai.open_basis(pick)
	await frames(3)
	var why: Label = ui.ai.basis.find_child("Why", true, false)
	ok(why != null, "근거 창에 까닭 한 줄")
	if why != null:
		eq(UiKit.plain(why.text), game.rules.why(pick, n), "까닭이 규칙(Rules.why)과 같음")
	ui.ai.basis.close()
	await frames(1)
	var h = game.rules.hint(pick, n, "field")
	var chip: Button = ui.ai.find_child("HintChip", true, false)
	if h != null:
		ok(chip != null, "귀띔 칩")
		var z: Dictionary = game.content.zone("field")
		var T: String = h.T
		var nm: String = (z.item[T.substr(1)] if T.begins_with("@") else z.tile[T]).name
		ok(chip.text.strip_edges() == nm + " " + ("-" if Num.truthy(h.get("less")) else "+") + Num.js_str(h.k), "칩의 글: " + chip.text.strip_edges())
		chip.pressed.emit()
		await frames(1)
		var tend = ui.tend_node()
		if not T.begins_with("@"):
			eq(tend.tool_id, T, "칩을 누르면 그 칸을 듦")
	# 근거의 갈래
	var stamps := PackedStringArray()
	for c in ui.ai.find_children("*", "Label", true, false):
		stamps.append(UiKit.plain((c as Label).text))
	ok("관찰 기록" in stamps, "근거 도장: 관찰 기록")
	_done()
	return true


func test_도구_칸의_칩과_되돌리기() -> bool:
	await _boot()
	var tend = ui.tend_node()
	var chip: Button = ui.tools.find_child("Chip_marsh", true, false)
	ok(chip != null, "습지 칩")
	chip.pressed.emit()
	await frames(1)
	eq(tend.tool_id, "marsh", "칩을 누르면 가꾸는 화면이 습지를 듦")
	chip = ui.tools.find_child("Chip_marsh", true, false)
	eq(str(chip.theme_type_variation), "ChipOn", "고른 칩은 먹빛 테")
	chip.pressed.emit()
	await frames(1)
	eq(tend.tool_id, "", "다시 누르면 내려놓음")
	# 돌봄 갈래
	(ui.tools.find_child("Tab_care", true, false) as Button).pressed.emit()
	await frames(1)
	ok(ui.tools.find_child("Chip_watergate", true, false) != null, "돌봄 갈래에 물꼬")
	(ui.tools.find_child("Tab_earn", true, false) as Button).pressed.emit()
	await frames(1)
	ok(ui.tools.find_child("Chip_expand", true, false) != null, "벌이 갈래에 넓히기")
	# 되돌리기: 칸 하나를 바꾸고 단추로 되돌림
	(ui.tools.find_child("Tab_tile", true, false) as Button).pressed.emit()
	await frames(1)
	tend.set_tool("marsh")
	var key := ""
	for k in game.state.z.field.tiles.keys():
		if game.state.z.field.tiles[k] == "paddy":
			key = k
			break
	tend.undo.begin(game.state, "field")
	tend.use_cell(key)
	tend.undo.end()
	ui.refresh()
	await frames(1)
	var undo: Button = ui.tools.find_child("Undo", true, false)
	ok(not undo.disabled, "바꾼 뒤 되돌리기가 켜짐")
	undo.pressed.emit()
	await frames(1)
	eq(game.state.z.field.tiles[key], "paddy", "되돌리기 단추로 칸이 돌아옴")
	tend.set_tool("")
	_done()
	return true


func test_누르는_것_위는_땅으로_가지_않음() -> bool:
	await _boot()
	var chip: Control = ui.tools.find_child("Chip_marsh", true, false)
	var p := chip.get_global_rect().get_center()
	ok(UiHit.blocks(tree, p), "도구 칸 위는 막힘")
	var info: Control = ui.top.info
	ok(UiHit.blocks(tree, info.get_global_rect().get_center()), "위 띠 위는 막힘")
	var vp := tree.root.get_visible_rect().size
	ok(not UiHit.blocks(tree, Vector2(vp.x * 0.5, vp.y * 0.55)), "판 가운데는 막히지 않음")
	_done()
	return true


func test_개발용_띠를_잠재움() -> bool:
	GameUi.quiet_in_tests = true
	await _boot()
	game._set_input_kind(Game.INPUT_TOUCH)
	await frames(2)
	var tend = ui.tend_node()
	ok(not tend.dev_bar_on, "가꾸는 화면의 개발용 띠는 처음부터 꺼져 있음(G3)")
	var w = ui.walk_node()
	ok(not w.hud.buttons.is_visible_in_tree(), "걷는 화면의 개발용 단추를 숨김")
	ok(not w.switch.button.visible, "개발용 화면 바꾸기 단추를 숨김")
	GameUi.quiet_in_tests = false
	game._set_input_kind(Game.INPUT_PC)
	_done()
	return true


func test_알림은_폰에서_하나만() -> bool:
	await _boot(UiLayout.PHONE)
	for i in 4:
		Bus.toast.emit("알림 " + str(i), "둘째 줄", 0)
	await frames(1)
	var live := ui.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion())
	eq(live.size(), 1, "폰은 하나만")
	var sub: Label = live[0].find_child("Sub", true, false)
	ok(sub != null and not sub.visible, "폰은 둘째 줄을 접어 둠")
	_done()
	return true


func test_폰_서랍에서_고른_줄은_다_보임() -> bool:
	await _boot(UiLayout.PHONE)
	tree.root.size = Vector2i(1200, 540)
	ui.state.ai_open = true
	ui.relayout()
	await frames(2)
	ui.ai._pick("mallard")
	for i in 120:
		await frames(1)
		if ui.ai.find_child("Busy", true, false) == null:
			break
	await frames(4)
	var row: Control = ui.ai.find_child("Row_mallard", true, false)
	var sc: ScrollContainer = ui.ai.scroll
	ok(row != null and sc != null, "고른 줄과 굴림 칸")
	if row != null and sc != null:
		var rr := row.get_global_rect()
		var sr := sc.get_global_rect()
		# 줄이 굴림 칸보다 길면(기여표가 붙은 뒤) 줄의 위(이름과 올 가능성)가 보이면 됨(UiAiPanel.row_scroll)
		if rr.size.y <= sr.size.y + 1.0:
			ok(sr.grow(1.0).encloses(rr), "고른 줄이 굴림 칸 안에 다 보임 " + str(rr) + " / " + str(sr))
		else:
			ok(absf(rr.position.y - sr.position.y) <= 1.0, "긴 줄은 위가 굴림 칸 위에 맞음 " + str(rr) + " / " + str(sr))
	_done()
	return true


## 폰 가꾸기 화면에서 AI 판단 표를 열어도 판이 보임: 표는 화면 너비의 3할 남짓만 차지하고, 줄은 표 안에 다 들고, 글자는 가장 작은 글자 아래로 줄지 않음
func test_폰_AI_판단_표는_판을_덜_덮음() -> bool:
	await _boot(UiLayout.PHONE)
	for sz in [Vector2i(1200, 540), Vector2i(1280, 720)]:
		tree.root.size = sz
		ui.state.ai_open = true
		ui.state.sel_sp = ""
		ui.relayout()
		await frames(3)
		for pick: String in ["", "swan"]:
			if pick != "":
				ui.ai._pick(pick)
				ok(ui.state.sel_sp == pick, "줄을 고름 " + pick)
				for i in 120:
					await frames(1)
					if ui.ai.find_child("Busy", true, false) == null:
						break
				await frames(3)
			var sheet: Control = ui.ai.sheet
			var vp := ui.ai.get_viewport_rect().size
			var r := sheet.get_global_rect()
			var tag: String = str(sz) + " " + (pick if pick != "" else "고르지 않음")
			ok(sheet.visible, tag + ": 표가 열림")
			ok(r.size.x <= vp.x * 0.32, tag + ": 표의 너비가 화면의 3할 남짓 " + str(r.size.x) + " / " + str(vp.x))
			ok(Rect2(Vector2.ZERO, vp).grow(1.0).encloses(r), tag + ": 표가 화면 안 " + str(r))
			var tb := ui.tools.get_global_rect()
			ok(r.end.y <= tb.position.y + 1.0, tag + ": 표가 도구 칸 위에서 끝남")
			var sr: Rect2 = ui.ai.scroll.get_global_rect()
			for row in ui.ai.rows_box.get_children():
				var rr := (row as Control).get_global_rect()
				ok(rr.position.x >= sr.position.x - 1.0 and rr.end.x <= sr.end.x + 1.0, tag + ": 줄이 표 너비 안 " + str(row.name))
			var small := int(UiLayout.MIN_SMALL[UiLayout.PHONE])
			for l in sheet.find_children("*", "Label", true, false):
				var fs := (l as Label).get_theme_font_size("font_size")
				ok(fs >= small, tag + ": 글자 크기 " + str(fs) + " " + UiKit.plain((l as Label).text))
	_done()
	return true
