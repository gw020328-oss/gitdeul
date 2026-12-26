extends TestCase
## 부르는 길 찾기를 예보 창에서 부름(규칙은 Game.request_plan, 새 흐름은 GD-46).
## 1 들녘: 고른 이웃 아래 단추 하나. 누르면 찾는 글, 답이 오면 막대 둘과 드는 돈과 다른 이웃 한 줄씩, 판 위에 점선 칸
## 2 길이 없을 때 까닭마다 두 줄(왜, 다음에 해 볼 것). "더 적게", "더 많이"
## 3 냇가(모델 없음)는 자리가 없음
## 4 폰 두 크기와 PC 두 크기에서 예보 창 안이고 넘치지 않음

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


func _boot() -> void:
	game = tree.root.get_node("Game")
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


func _slots() -> Array:
	return ui.ai._plan.steps.slots


func test_들녘에서_부르면_기다렸다가_답() -> bool:
	await _boot()
	var ids := _field_ids()
	ok(ids.size() == 7, "모델이 있는 이웃 일곱 (%d)" % ids.size())
	game.planner = Planner.new(FieldModel.shared())
	var found := 0
	var first := true
	for k in [3, 5]:
		for id in ids:
			UiAiPanel._budget = k
			await _pick(id)
			var go: Button = ui.ai.find_child("PlanGo", true, false)
			if game.rules.level(game.rules.score(id, game.rules.counts("field"))) == 2:
				ok(go == null, id + ": 이미 높음이면 단추가 없음")
				continue
			ok(go != null and go.text == UiPlanLook.GO, id + ": 부르는 길 찾기 단추")
			if go == null:
				continue
			ok(ui.ai.find_child("PlanBar", true, false) == null, id + ": 누르기 전에는 칸 수 고르기가 없음")
			go.pressed.emit()
			await frames(1)
			if first:
				ok(ui.ai.find_child("PlanBusy", true, false) != null or ui.ai.find_child("PlanAnswer", true, false) != null, "누르면 찾는 글(또는 기억한 답)")
				first = false
			ok(await _wait_answer(), id + ": 답이 옴")
			var res: Dictionary = ui.ai._plan.res
			if Num.truthy(res.ok):
				found += 1
				var hint: Control = ui.ai.find_child("Hint", true, false)
				ok(hint == null or not hint.visible, id + ": 찾은 답이 귀띔을 대신함")
				ok(ui.ai.find_child("PlanNow", true, false) != null and ui.ai.find_child("PlanThen", true, false) != null, id + ": 막대 둘")
				eq((ui.ai.find_child("PlanThen", true, false) as UiKit.Meter).lv, int(res.species[id].after), id + ": 바꾼 뒤의 막대가 답과 같음")
				ok(_lines().has(UiPlanLook.cost_text(float(res.cost))), id + ": 드는 돈 " + str(_lines()))
				ok(_lines().has(str(UiPlanLook.others(res, id).text)), id + ": 다른 이웃")
				eq(_slots().size(), int(res.used), id + ": 점선이 바꿀 칸 수만큼")
				var cells := {}
				for s in _slots():
					cells[s.cell] = true
					eq(PlanSteps.land(str(game.state.z.field.tiles[s.cell])), s.from, id + ": 점선은 바꿀 땅 위에")
				eq(cells.size(), _slots().size(), id + ": 점선이 서로 다른 칸")
				eq(ui.tend_node().plan._marks.size(), _slots().size(), id + ": 판 위에 그려짐")
			else:
				eq(_lines().size(), 2, id + ": 못 찾으면 두 줄")
	ok(found > 0, "찾은 답이 하나는 있음")
	await _pick("")
	eq(ui.tend_node().plan._marks.size(), 0, "이웃을 접으면 점선도 걷힘")
	_restore()
	return true


func test_까닭마다_두_줄() -> bool:
	await _boot()
	game.state.money = 300
	var id := "swan"
	await _pick(id)
	var n: Dictionary = game.rules.counts("field")
	var cases := {
		"already_high": "지금 땅으로도 잘 올 수 있어요.",
		"out_of_range": "이런 땅은 본 적이 없어서",
		"no_gain": "3칸까지 바꿔서는 큰고니를 부를 길이 없어요.",
		"no_valid": "다른 이웃까지 지키면서 부를 길은",
	}
	for reason in cases:
		UiAiPanel._budget = 3
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, n), "busy": false, "res": {"ok": false, "reason": reason, "budget": 3, "moves": [], "species": {}}}
		ui.refresh()
		await frames(1)
		ok("\n".join(_lines()).contains(cases[reason]), reason + ": " + str(_lines()))
		eq(_lines().size(), 2, reason + ": 왜 없는지와 다음에 해 볼 것")
		eq(ui.tend_node().plan._marks.size(), 0, reason + ": 점선 없음")
		eq(ui.ai.find_child("PlanMore", true, false) != null, reason in ["no_gain", "no_valid"], reason + ": 칸을 더 바꿔 볼 수 있을 때만 더 많이")
	var none := {"ok": false, "reason": "no_gain"}
	eq(UiPlanLook.fail_lines(none, id, 3, false, 1.0, 3.0)[0], "돈이 모자라 바꿀 수 있는 칸이 없어요.", "한 칸 값도 없을 때")
	eq(UiPlanLook.fail_lines(none, id, 3, false, 9.0, 3.0)[1], "돈을 조금 모은 뒤 다시 찾아보세요.", "돈이 세 칸 값뿐일 때")
	# 더 많이를 누르면 네 칸으로 다시 찾음
	(ui.ai.find_child("PlanMore", true, false) as Button).pressed.emit()
	eq(UiAiPanel.plan_budget(), 4, "더 많이는 한 칸 더")
	ok(await _wait_answer(), "다시 찾은 답이 옴")
	eq(int(ui.ai._plan.res.budget), 4, "네 칸의 답")
	# 글
	eq(UiPlanLook.cost_text(9.0), "9 들어요", "돈")
	eq(UiPlanLook.cost_text(-5.0), "5 돌아와요", "돈이 돌아오면")
	var sp := {"swan": {"before": 0, "after": 1}, "stork": {"before": 1, "after": 1}}
	eq(UiPlanLook.others({"species": sp}, id).text, "다른 이웃은 그대로예요", "그대로")
	sp.stork.after = 2
	eq(UiPlanLook.others({"species": sp}, id).text, "황새도 함께 올라요", "함께 오름")
	sp.stork.after = 0
	eq(UiPlanLook.others({"species": sp}, id).text, "황새는 오기 어려워질 수 있어요", "낮아지면 숨기지 않음")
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
		ok(_lines().size() >= 2, tag + ": 돈과 다른 이웃")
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
