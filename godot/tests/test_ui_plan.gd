extends TestCase
## 길잡이를 예보 창에서 부름(규칙은 Game.request_plan, 흐름은 GD-46).
## 1 들녘의 일곱 종: 단추 하나, 누르면 예보가 접히고 카드의 할 일과 밝은 칸이 답과 같음. 길이 없으면 단추 자리에 한 줄
## 2 길이 없는 까닭마다 한 줄
## 3 냇가(모델 없음)는 자리가 없음
## 4 폰 두 크기와 PC 두 크기에서 카드가 화면 안이고 넘치지 않음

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


func _field_ids() -> Array:
	return GameUi.shown_species("field").map(func(x): return str(x.id)).filter(func(id): return game.rules.is_f(id))


func _slots() -> Array:
	return ui.ai._plan.steps.slots


func test_들녘에서_누르면_길잡이() -> bool:
	await _boot()
	var ids := _field_ids()
	ok(ids.size() == 7, "모델이 있는 이웃 일곱 (%d)" % ids.size())
	game.planner = Planner.new(FieldModel.shared())
	var found := 0
	for id in ids:
		ui.ai.drop_plan()
		ui.state.ai_pc_open = true
		game.state.guide = {"n": 3}
		await _pick(id)
		var go: Button = ui.ai.find_child("PlanGo", true, false)
		if game.rules.level(game.rules.score(id, game.rules.counts("field"))) == 2:
			ok(go == null, id + ": 이미 높음이면 단추가 없음")
			continue
		ok(go != null and UiKit.plain(go.text) == "3  길잡이", id + ": 길잡이 단추")
		if go == null:
			continue
		go.pressed.emit()
		for i in 1200:
			await frames(1)
			if ui.ai._plan.res != null:
				break
		await frames(2)
		var res: Dictionary = ui.ai._plan.res
		eq(GuideSteps.count(game.state), 2 if Num.truthy(res.ok) and Num.truthy(res.up) else 3, id + ": 막대가 오르는 길일 때만 발자국을 씀")
		if not Num.truthy(res.ok):
			eq(_lines().size(), 1, id + ": 길이 없으면 한 줄")
			ok(not ui.guide.visible, id + ": 카드 없음")
			continue
		found += 1
		ok(not ui.ai.sheet.visible and ui.guide.visible, id + ": 예보가 접히고 카드가 뜸")
		eq(_slots().size(), int(res.used), id + ": 밝은 칸이 바꿀 칸 수만큼")
		eq(float(ui.ai._plan.cost), float(res.cost), id + ": 드는 돈")
		var cells := {}
		for s in _slots():
			cells[s.cell] = true
			eq(PlanSteps.land(str(game.state.z.field.tiles[s.cell])), s.from, id + ": 바꿀 땅 위에")
		eq(cells.size(), _slots().size(), id + ": 서로 다른 칸")
		eq(ui.tend_node().plan._marks.size(), _slots().size(), id + ": 판 위에 그려짐")
		var n := 0
		for j in ui.ai._plan.steps.jobs():
			n += j.n
		eq(n, int(res.used), id + ": 할 일의 합")
	ok(found > 0, "찾은 답이 하나는 있음")
	await _pick("")
	eq(ui.tend_node().plan._marks.size(), 0, "이웃을 접으면 걷힘")
	_restore()
	return true


func test_까닭마다_한_줄() -> bool:
	await _boot()
	var id := "swan"
	await _pick(id)
	var n: Dictionary = game.rules.counts("field")
	var cases := {"money": "돈이 3 모자라요", "no_valid": "다른 이웃이 떠날 수 있어요", "no_gain": "칸 몇 개로는 아직 어려워요", "out_of_range": "이런 땅은 본 적이 없어요", "no_step": "흔적을 조사하면 발자국을 얻어요", "already_high": "이미 오기 좋은 땅이에요"}
	for reason in cases:
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, n), "busy": false, "res": {"ok": false, "reason": reason, "lack": 3.0}}
		ui.refresh()
		await frames(1)
		eq("|".join(_lines()), cases[reason], reason)
		ok(ui.ai.find_child("PlanGo", true, false) == null, reason + ": 단추 자리에 대신")
		ok(not ui.guide.visible, reason + ": 카드 없음")
	# 그대로인 이웃
	var sp := {"swan": {"before": 0, "after": 1}, "stork": {"before": 1, "after": 1}, "crane": {"before": 0, "after": 1}}
	eq(UiPlanLook.kept({"species": sp}, id), ["stork"], "그대로인 이웃만")
	sp.stork.after = 0
	eq(UiPlanLook.kept({"species": sp}, id), [], "낮아지는 이웃이 있으면 그대로라고 말하지 않음")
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
		"species": {"swan": {"before": 0, "after": 0}, "stork": {"before": 0, "after": 0}, "crane": {"before": 0, "after": 0}, "kestrel": {"before": 0, "after": 0}, "mallard": {"before": 0, "after": 0}}}
	for cs in CASES:
		UiLayout.override_kind = cs[0]
		UiLayout.use_override_insets = cs[2]
		UiLayout.override_insets = PHONE_INSETS if cs[2] else Rect2()
		tree.root.size = cs[1]
		game._set_input_kind(Game.INPUT_TOUCH if cs[0] == UiLayout.PHONE else Game.INPUT_PC)
		ui.ai.drop_plan()
		ui.relayout()
		await frames(2)
		ui.state.sel_sp = id
		ui.ai._plan = {"key": ui.ai._plan_key("field", id, n), "busy": false, "res": res}
		ui.state.ai_open = false
		ui.state.ai_pc_open = false
		for done in [false, true]:
			ui.refresh()
			if done:
				ui.ai._plan.done = true
				ui.ai._plan.rose = true
				ui.guide.refresh()
			await frames(3)
			var tag := "%s %dx%d %s" % [cs[0], cs[1].x, cs[1].y, "다 함" if done else "하는 중"]
			var g: Control = ui.guide
			ok(g.visible, tag + ": 카드")
			var gr := g.get_global_rect()
			ok(Rect2(Vector2.ZERO, tree.root.get_visible_rect().size).grow(0.5).encloses(gr), tag + ": 화면 안 " + str(gr))
			for c in [ui.top.info, ui.top.right, ui.tools]:
				ok(not gr.intersects(c.get_global_rect()), tag + ": " + str(c.name) + "와 겹치지 않음")
			var bad := ""
			for c in g.find_children("*", "Label", true, false):
				if (c as Label).get_minimum_size().x > (c as Label).size.x + 1.0 or not gr.grow(0.5).encloses((c as Label).get_global_rect()):
					bad += " " + (c as Label).text
			ok(bad == "", tag + ": 잘림 없음" + bad)
			ok(ui.guide.close_btn.size.y >= UiLayout.MIN_BTN[UiLayout.metrics().kind] - 0.5, tag + ": 닫기의 누르는 크기")
			ok(g.find_children("Job_*", "Control", true, false).size() <= 2, tag + ": 할 일은 두 줄까지")
	_restore()
	return true
