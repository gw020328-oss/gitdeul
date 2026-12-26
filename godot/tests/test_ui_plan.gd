extends TestCase
## 예산 계획을 AI 판단 표에서 부름(G7, 규칙은 G1의 Game.request_plan).
## 1 들녘: 고른 이웃의 귀띔 아래 "계획 세우기"와 바꿀 칸 수. 누르면 기다리는 표시, 답이 오면 말과 칠할 칸 단추
## 2 이유 다섯 가지마다 맞는 한 줄(no_model은 단추 자체가 없음)
## 3 냇가(모델 없음)는 계획 칸이 없음
## 4 폰 두 크기와 PC 두 크기에서 계획 칸이 AI 판 안이고 넘치지 않음

const CASES := [
	[UiLayout.PHONE, Vector2i(1200, 540), true],
	[UiLayout.PHONE, Vector2i(1280, 720), true],
	[UiLayout.PC, Vector2i(1920, 1080), false],
	[UiLayout.PC, Vector2i(1280, 720), false],
]
const PHONE_INSETS := Rect2(162, 0, 162, 58)

var game: Node
var main: Node
var ui: GameUi
var _release0: Release
var _size0: Vector2i
## 이 시험은 1.0의 글 꼴을 봄(GD-66: 글 줄인 꼴에서는 답이 한 문장. 그쪽은 test_ui_settle_need.gd)
var _compact0 := true


func _boot() -> void:
	game = tree.root.get_node("Game")
	_compact0 = UiToolBar.compact
	UiToolBar.compact = false
	_size0 = tree.root.size
	_release0 = game.release
	var r := Release.all_open()
	game.release = r
	game.sim.release = r
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.intro.start_new("누리", "")
	ui.tutorial.finish(true)
	game.state.money = 300
	game.set_mode(Game.MODE_TEND)
	UiAiPanel._budget = 3
	ui.state.ai_pc_open = true
	ui.state.ai_open = true
	ui.relayout()
	await frames(2)


func _restore() -> void:
	UiToolBar.compact = _compact0
	game.release = _release0
	game.sim.release = _release0
	UiLayout.override_kind = ""
	UiLayout.use_override_insets = false
	if _size0 != Vector2i.ZERO:
		tree.root.size = _size0
	game._set_input_kind(Game.INPUT_PC)
	game.sim.paused = false
	UiAiPanel._budget = 3


func _pick(id: String) -> void:
	ui.state.sel_sp = id
	ui.refresh()
	await frames(2)
	# 귀띔 셈(따로 돎)이 끝날 때까지
	for i in 600:
		if ui.ai.find_child("Busy", true, false) == null:
			break
		await frames(1)
	await frames(1)


func _lines() -> PackedStringArray:
	var out := PackedStringArray()
	for l in ui.ai.find_children("PlanLine*", "Label", true, false):
		out.append(UiKit.plain((l as Label).text))
	return out


func _wait_answer() -> bool:
	for i in 1200:
		if ui.ai.find_child("PlanAnswer", true, false) != null:
			return true
		await frames(1)
	return false


func _field_ids() -> Array:
	return GameUi.shown_species("field").map(func(x): return str(x.id)).filter(func(id): return game.rules.is_f(id))


func test_들녘에서_부르면_기다렸다가_답() -> bool:
	await _boot()
	var ids := _field_ids()
	ok(ids.size() == 7, "모델이 있는 이웃 일곱 (%d)" % ids.size())
	# 기억을 비워 기다리는 표시를 볼 수 있게
	game.planner = Planner.new(FieldModel.shared())
	var found := ""
	var first := true
	for k in [3, 5]:
		UiAiPanel._budget = k
		for id in ids:
			await _pick(id)
			var go: Button = ui.ai.find_child("PlanGo", true, false)
			ok(go != null, id + ": 계획 세우기 단추")
			if go == null:
				continue
			eq((ui.ai.find_child("PlanBudget", true, false) as Label).text, str(k) + "칸", id + ": 바꿀 칸 수")
			go.pressed.emit()
			await frames(1)
			if first:
				ok(ui.ai.find_child("PlanBusy", true, false) != null or ui.ai.find_child("PlanAnswer", true, false) != null, "누르면 기다리는 표시(또는 기억한 답)")
				first = false
			ok(await _wait_answer(), id + ": 답이 옴")
			var res: Dictionary = ui.ai._plan.res
			var want: Array = UiAiPanel.plan_lines(res, "field", id, ui.ai.find_child("HintChip", true, false) != null)
			eq(Array(_lines()), want, id + ": 글이 답에서 나온 말과 같음")
			var nm := str(game.content.sp[id].name)
			if Num.truthy(res.ok):
				var t := "\n".join(_lines())
				ok(t.contains(nm), id + ": 그 이웃의 이름")
				ok(t.contains("바꾸면"), id + ": 무엇을 무엇으로 바꾸는지")
				var hint: Control = ui.ai.find_child("Hint", true, false)
				ok(hint == null or not hint.visible, id + ": 찾은 계획이 귀띔을 대신함")
				ok(t.contains("돈"), id + ": 드는 돈")
				ok(t.ends_with("다른 이웃은 내려가지 않아요."), id + ": 다른 이웃은 내려가지 않음")
				var chips: Node = ui.ai.find_child("PlanChips", true, false)
				ok(chips != null and chips.get_child_count() > 0, id + ": 칠할 칸 단추")
				if found == "" and chips != null and chips.get_child_count() > 0:
					found = id
					var c: Button = chips.get_child(0)
					var to := str(c.name).trim_prefix("PlanChip_")
					c.pressed.emit()
					await frames(2)
					ok(ui.tools != null and str(ui.tools.chips.find_child("Chip_" + to, true, false) != null), id + ": 칠할 칸 단추를 누르면 칸 고르기의 그 칸")
				print("  계획 예 ", id, " k=", k, ": ", " ".join(_lines()))
			else:
				print("  못 찾음 예 ", id, " k=", k, " ", res.reason, ": ", " ".join(_lines()))
	ok(found != "", "찾은 계획이 하나는 있음")
	_restore()
	return true


func test_이유마다_한_줄() -> bool:
	await _boot()
	var id := "swan"
	await _pick(id)
	var nm := str(game.content.sp[id].name)
	var n: Dictionary = game.rules.counts("field")
	var cases := {
		"already_high": "예보는 지금도",
		"out_of_range": "기록에 없는 모습이라 계획을 말할 수 없어요",
		"no_gain": "3칸 안에서, 가진 돈으로는 " + Text.josa(nm, "을/를") + " 부를 길이 없어요",
		"no_valid": "부를 길은 있지만, 그러면 다른 이웃이 내려가요",
	}
	for reason in cases:
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, n), "busy": false, "res": {"ok": false, "reason": reason, "budget": 3, "moves": [], "species": {}}}
		ui.refresh()
		await frames(1)
		var t := "\n".join(_lines())
		ok(t.contains(cases[reason]), reason + ": " + t)
		ok(ui.ai.find_child("PlanChips", true, false) == null, reason + ": 칠할 칸 단추 없음")
		if reason in ["no_gain", "no_valid"]:
			ok(_lines().size() == 2, reason + ": 다른 길(귀띔이나 칸 수)로 넘기는 둘째 줄")
	# 찾은 답(대조 꼴): 숲 2칸을 논으로, 풀밭 1칸을 습지로. 황새도 오름
	var other := "stork" if id != "stork" else "crane"
	var res := {"ok": true, "reason": "", "budget": 3, "used": 3, "up": true, "cost": 9.0,
		"moves": [{"from": "wood", "to": "paddy", "n": 2}, {"from": "grass", "to": "marsh", "n": 1}],
		"species": {id: {"before": 0, "after": 1}, other: {"before": 0, "after": 1}, "mallard": {"before": 2, "after": 2}}}
	var L: Array = UiAiPanel.plan_lines(res, "field", id)
	eq(L[0], "지금 " + nm + " 예보는 '낮음'이에요.", "지금")
	eq(L[1], "숲 2칸을 논으로, 풀밭 1칸을 습지로 바꾸면 '보통'으로 올라요.", "바꾸면")
	eq(L[2], "돈이 9 들어요.", "드는 돈")
	eq(L[3], str(game.content.sp[other].name) + "도 '보통'으로 함께 올라요.", "함께 오르는 이웃")
	eq(L[4], "다른 이웃은 내려가지 않아요.", "다른 이웃")
	res.up = false
	res.species[id].after = 0
	ok(str(UiAiPanel.plan_lines(res, "field", id)[1]).ends_with("조금 나아지지만 '낮음' 그대로예요."), "점수만 오르면 단계 그대로라고 말함")
	res.cost = -5.0
	ok(UiAiPanel.plan_lines(res, "field", id).has("비닐하우스를 헐어 돈이 5 늘어요."), "돈이 돌아오면")
	# 바꿀 칸 수
	(ui.ai.find_child("PlanMore", true, false) as Button).pressed.emit()
	await frames(1)
	eq((ui.ai.find_child("PlanBudget", true, false) as Label).text, "4칸", "칸 수를 늘림")
	ok(ui.ai.find_child("PlanAnswer", true, false) == null, "칸 수를 바꾸면 앞의 답을 걷음")
	for i in 3:
		(ui.ai.find_child("PlanMore", true, false) as Button).pressed.emit()
		await frames(1)
	eq((ui.ai.find_child("PlanBudget", true, false) as Label).text, "5칸", "5칸이 끝")
	ok((ui.ai.find_child("PlanMore", true, false) as Button).disabled, "5칸에서 늘리기 막힘")
	_restore()
	return true


func test_냇가에는_계획_칸이_없음() -> bool:
	await _boot()
	for zid in Release.ALL_ZONES:
		game.state.z[zid].open = true
	for zid in ["stream", "forest", "coast"]:
		game.sim.set_zone(zid)
		var sp: Dictionary = GameUi.shown_species(zid)[0]
		await _pick(str(sp.id))
		ok(ui.ai.find_child("Row_" + str(sp.id), true, false) != null, zid + ": 고른 줄")
		ok(ui.ai.find_child("Plan", true, false) == null, zid + ": 계획 칸 없음")
		ok(ui.ai.find_child("PlanGo", true, false) == null, zid + ": 계획 단추 없음")
		ok(not UiAiPanel.plan_available(zid, str(sp.id)), zid + ": 부를 수 없음")
	game.sim.set_zone("field")
	_restore()
	return true


func test_네_크기에서_넘치지_않음() -> bool:
	await _boot()
	var id := "swan"
	var n: Dictionary = game.rules.counts("field")
	var res := {"ok": true, "reason": "", "budget": 5, "used": 5, "up": true, "cost": 15.0,
		"moves": [{"from": "wood", "to": "paddy", "n": 2}, {"from": "grass", "to": "marsh", "n": 2}, {"from": "paddy", "to": "water", "n": 1}],
		"species": {"swan": {"before": 0, "after": 1}, "stork": {"before": 0, "after": 1}, "crane": {"before": 0, "after": 2}}}
	for cs in CASES:
		UiLayout.override_kind = cs[0]
		UiLayout.use_override_insets = cs[2]
		UiLayout.override_insets = PHONE_INSETS if cs[2] else Rect2()
		tree.root.size = cs[1]
		game._set_input_kind(Game.INPUT_TOUCH if cs[0] == UiLayout.PHONE else Game.INPUT_PC)
		ui.state.ai_open = true
		ui.state.ai_pc_open = true
		ui.relayout()
		await frames(2)
		await _pick(id)
		UiAiPanel._budget = 5
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, n), "busy": false, "res": res}
		ui.refresh()
		await frames(3)
		var tag := "%s %dx%d" % [cs[0], cs[1].x, cs[1].y]
		var sheet: Control = ui.ai.sheet
		var sr := sheet.get_global_rect()
		var vp := tree.root.get_visible_rect().size
		ok(Rect2(Vector2.ZERO, vp).grow(0.5).encloses(sr), tag + ": AI 판이 화면 안")
		var plan: Control = ui.ai.find_child("Plan", true, false)
		ok(plan != null, tag + ": 계획 칸")
		if plan == null:
			continue
		var bad := ""
		var min_btn: int = UiLayout.MIN_BTN[UiLayout.metrics().kind]
		for c in plan.find_children("*", "Control", true, false):
			var ctl := c as Control
			if not ctl.is_visible_in_tree():
				continue
			var gr := ctl.get_global_rect()
			if gr.position.x < sr.position.x - 0.5 or gr.end.x > sr.end.x + 0.5:
				bad += " [넘침 " + str(ctl.name) + "]"
			if ctl is Label and (ctl as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (ctl as Label).text != "" and ctl.get_minimum_size().x > ctl.size.x + 1.0:
				bad += " [잘림 " + (ctl as Label).text + "]"
			if ctl is Button and ctl.size.y < min_btn - 0.5:
				bad += " [낮은 단추 " + str(ctl.name) + "]"
		ok(bad == "", tag + ": 계획 칸이 판 안이고 잘림 없음." + bad)
		# 줄은 띄어쓰기에서만 바뀜(낱말 가운데서 끊기지 않음)
		var split := ""
		for c in plan.find_children("PlanLine*", "Label", true, false):
			split += _split_words(c as Label)
		ok(split == "", tag + ": 낱말 가운데서 줄이 안 바뀜." + split)
		ok(_lines().size() == 5, tag + ": 다섯 줄")
	_restore()
	return true


## 글 칸의 실제 너비로 줄을 나눠 보고, 낱말 가운데서 끊긴 곳을 돌려줌
func _split_words(l: Label) -> String:
	var p := TextParagraph.new()
	var font: Font = l.get_theme_font("font")
	var fs: int = l.get_theme_font_size("font_size")
	p.add_string(l.text, font, fs)
	p.width = l.size.x
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var t := l.text
	var out := ""
	for i in range(1, p.get_line_count()):
		var at := p.get_line_range(i).x
		if at > 0 and at < t.length():
			var prev := t[at - 1]
			if prev != " " and prev != "\n" and t[at] != " ":
				out += " [" + UiKit.plain(t.substr(maxi(0, at - 4), 8)) + "]"
	return out
