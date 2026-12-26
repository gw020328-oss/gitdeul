extends TestCase
## 길잡이(GD-46): 같은 땅의 어느 칸을 칠해도 하나로 침, 되돌리면 다시 남음, 짚은 칸을 누르면 바로 칠해지고 다음 도구로 바뀜, 다 하면 저절로 닫힘.

var main: Node
var ui: GameUi
var tend: TendMode


func _res(moves: Array) -> Dictionary:
	return {"ok": true, "moves": moves, "species": {}}


func test_짝짓기() -> bool:
	var tiles := {"0,0": "grass", "1,0": "grass", "2,0": "grass", "0,1": "wood", "1,1": "reedbed", "2,1": "paddy"}
	var s := PlanSteps.new("field", "crane", _res([{"from": "grass", "to": "marsh", "n": 2}]), tiles)
	eq(s.open_slots().size(), 2, "점선 둘")
	ok(s.to_at("1,0") == "marsh", "이미 같은 땅(갈대밭도 습지) 곁의 칸을 먼저")
	var other := ""
	for k in ["0,0", "1,0", "2,0"]:
		if s.to_at(k) == "":
			other = k
	# 점선이 없는 다른 풀밭을 칠함
	tiles[other] = "marsh"
	ok(s.update(tiles), "바뀜을 앎")
	eq(s.done_count(), 1, "다른 풀밭을 칠해도 점선 하나가 줄어듦")
	# 상관없는 칸과 땅
	tiles["0,1"] = "paddy"
	s.update(tiles)
	eq(s.done_count(), 1, "다른 바꾸기는 치지 않음")
	# 되돌리기
	tiles[other] = "grass"
	s.update(tiles)
	eq(s.done_count(), 0, "되돌리면 다시 남음")
	eq(s.open_slots().size(), 2, "점선이 다시 둘")
	# 점선 칸을 다른 땅으로: 점선이 남은 풀밭으로 옮겨 감
	var k0: String = s.open_slots()[0].cell
	tiles[k0] = "water"
	s.update(tiles)
	ok(not s.lost() and s.to_at(k0) == "", "점선이 다른 풀밭으로")
	# 갈대밭으로 칠해도 습지로 침
	tiles[s.open_slots()[0].cell] = "reedbed"
	s.update(tiles)
	eq(s.done_count(), 1, "갈대밭도 습지로 침")
	tiles[s.open_slots()[0].cell] = "wood"
	s.update(tiles)
	ok(s.lost(), "남은 풀밭이 없으면 앎")
	return true


func test_점선이_둘일_때_겹치는_칸() -> bool:
	# 같은 풀밭에서 둘로 갈리는 답: 논 점선 칸에 습지를 칠하면 습지가 줄고, 논 점선은 남은 자리로 옮김
	var tiles := {"0,0": "grass", "1,0": "grass", "3,0": "wood"}
	var s := PlanSteps.new("field", "crane", _res([{"from": "grass", "to": "paddy", "n": 1}, {"from": "grass", "to": "marsh", "n": 1}]), tiles)
	var at: String = s.slots[0].cell
	tiles[at] = "marsh"
	s.update(tiles)
	eq(s.done_count(), 1, "습지 하나를 침")
	ok(not s.lost() and s.open_slots()[0].to == "paddy" and s.open_slots()[0].cell != at, "논 점선은 남은 풀밭에")
	return true


func _start(kind: String) -> PlanSteps:
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
	Game.state.money = 40
	# 논 12, 풀밭 20, 숲 4: 두루미의 답이 논과 습지인 판
	for mv in [["paddy", "grass", 2], ["wood", "grass", 3]]:
		var left: int = mv[2]
		for k in Game.state.z.field.tiles:
			if left > 0 and Game.state.z.field.tiles[k] == mv[0]:
				Game.state.z.field.tiles[k] = mv[1]
				left -= 1
	ui.state.ai_open = true
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(3)
	tend = ui.tend_node()
	tend.ask_here = false
	ui.state.sel_sp = "crane"
	ui.ai._ask_plan("field", "crane")
	for i in 1200:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	await frames(2)
	return ui.ai._plan.get("steps")


func _end() -> void:
	UiLayout.override_kind = ""
	Game._set_input_kind(Game.INPUT_PC)
	main.queue_free()
	await frames(2)


func _press(k: String) -> void:
	tend._on_tap(tend.cell_screen_pos(k))
	await frames(3)


func test_눌러서_다_칠함() -> bool:
	var steps := await _start(UiLayout.PHONE)
	ok(steps != null and steps.slots.size() > 1, "길잡이가 시작됨")
	if steps == null:
		return true
	var all := steps.slots.size()
	var cell: String = steps.slots[0].cell
	var to: String = steps.slots[0].to
	ok(not ui.ai.sheet.visible, "예보 창이 접힘")
	ok(ui.guide.visible and ui.guide.find_child("Job_" + to, true, false) != null, "할 일 카드")
	eq(tend.tool_id, to, "맞는 땅 도구를 미리 들고 있음")
	eq(tend.plan.next_cell(), cell, "손가락이 첫 칸을 짚음")
	ok(tend.plan.hand.visible and tend.plan.veil.visible, "손가락과 어두운 막")
	var box: Rect2 = ui.guide.get_global_rect()
	ok(Rect2(Vector2.ZERO, tree.root.get_visible_rect().size).encloses(box), "카드가 화면 안 " + str(box))
	for s in steps.slots:
		ok(not box.has_point(tend.cell_screen_pos(s.cell)), "짚은 칸이 카드에 안 가림")
	# 엉뚱한 도구와 갈래여도 짚은 칸을 누르면 그 땅으로
	ui.state.tab = "care"
	tend.set_tool("water" if to != "water" else "wood")
	await _press(cell)
	eq(Game.state.z.field.tiles[cell], to, "짚은 칸을 누르면 바로 칠해짐")
	eq(ui.state.tab, "tile", "도구 칸도 칸 갈래로")
	eq(steps.done_count(), 1, "하나 됨")
	eq(tend.tool_id, steps.open_slots()[0].to, "다음 땅의 도구로 저절로 바뀜")
	eq(tend.plan._marks.size(), all - 1, "밝은 칸이 하나 줄어듦")
	eq(tend.plan.next_cell(), steps.open_slots()[0].cell, "손가락이 다음 칸으로")
	ok(tend.undo_last(), "되돌리기")
	await frames(3)
	eq(steps.done_count(), 0, "되돌리면 다시 남음")
	eq(tend.plan._marks.size(), all, "밝은 칸도 돌아옴")
	# 짚지 않은 같은 땅의 칸을 칠해도 하나로 침
	var other := ""
	for k in Game.state.z.field.tiles:
		if Game.state.z.field.tiles[k] == steps.slots[0].from and not steps.slots.any(func(s): return s.cell == k):
			other = k
	Game.sim.apply("field", other, {"t": "tile", "id": to})
	await frames(3)
	eq(steps.done_count(), 1, "다른 칸을 칠해도 하나로 침")
	# 화면 틀을 다시 지어도 이어짐
	ui.relayout()
	await frames(3)
	ok(ui.ai._plan.get("steps") == steps and ui.guide.visible, "다시 지어도 이어짐")
	for i in all:
		if steps.finished():
			break
		await _press(steps.open_slots()[0].cell)
	ok(steps.finished(), "다 칠함")
	eq(tend.plan._marks.size(), 0, "밝은 칸이 없음")
	ok(not tend.plan.hand.visible and not tend.plan.veil.visible, "판이 다시 밝아짐")
	var w: Label = ui.guide.find_child("Wait", true, false)
	ok(w != null and UiKit.plain(w.text) == "이제 두루미를 기다려 봐요", "기다려 봐요")
	eq(tend.tool_kind(), "", "도구를 내려놓음")
	ui.guide._process(UiGuide.DONE_SEC + 0.1)
	await frames(2)
	ok(not ui.guide.visible and ui.ai._plan.res == null, "저절로 닫힘")
	ok(not ui.ai.sheet.visible, "폰은 예보를 접은 채")
	await _end()
	return true


func test_닫기와_움직임_줄이기() -> bool:
	TendPlan.test_still = 1
	var steps := await _start(UiLayout.PC)
	ok(steps != null and ui.guide.visible, "시작")
	var pin: Control = tend.plan._marks.values()[0].pin
	var p0 := pin.position
	await frames(5)
	eq(pin.position, p0, "움직임을 줄이면 기호가 멈춤")
	eq(tend.plan.hand.press(), 1.0, "손가락도 짚은 채 멈춤")
	TendPlan.test_still = 0
	await frames(8)
	ok(pin.position != p0, "아니면 통통 뜀")
	TendPlan.test_still = 1
	var money: float = Game.state.money
	ui.guide.close_btn.pressed.emit()
	await frames(3)
	ok(not ui.guide.visible and tend.plan._marks.is_empty(), "닫으면 카드와 밝은 칸이 걷힘")
	eq(Game.state.money, money, "닫아도 돈은 그대로")
	ok(ui.ai.sheet.visible, "PC는 접어 둔 예보를 다시 폄")
	eq(GuideSteps.count(Game.state), 0, "처음 하나를 씀")
	# 걷는 화면에서는 숨고, 돌아오면 이어짐
	ui.ai._ask_plan("field", "crane")
	for i in 600:
		await frames(1)
		if ui.guide.visible:
			break
	Game.set_mode(Game.MODE_WALK)
	await frames(3)
	ok(not ui.guide.visible, "걷는 화면에서는 숨음")
	Game.set_mode(Game.MODE_TEND)
	await frames(3)
	ok(ui.guide.visible, "돌아오면 이어짐")
	eq(GuideSteps.count(Game.state), 0, "그날 다시 열어도 또 쓰지 않음")
	Bus.morning.emit()
	await frames(2)
	ok(not ui.guide.visible, "하룻밤이 지나면 걷힘")
	TendPlan.test_still = -1
	await _end()
	return true


func test_스스로_넓히고_까닭을_말함() -> bool:
	var steps := await _start(UiLayout.PHONE)
	ok(steps != null, "시작")
	ui.ai.drop_plan()
	ui.state.ai_open = true
	Game.state.guide = {"n": 2}
	Game.state.money = 0
	ui.refresh()
	ui.ai._ask_plan("field", "crane")
	for i in 1200:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	await frames(2)
	eq(int(ui.ai._plan.k), 5, "세 칸에서 다섯 칸까지 넓혀 봄")
	eq(str(ui.ai._plan.res.reason), "money", "돈 때문임을 앎")
	eq(GuideSteps.count(Game.state), 2, "길이 없으면 발자국이 줄지 않음")
	var l: Label = ui.ai.find_child("PlanLine0", true, false)
	ok(l != null and UiKit.plain(l.text) == "돈이 " + Num.js_str(ui.ai._plan.res.lack) + " 모자라요", "모자란 돈")
	ok(not ui.guide.visible and tend.plan._marks.is_empty(), "길잡이는 시작하지 않음")
	var sp: Dictionary = Game.plan_spend("field")
	sp.money = float(ui.ai._plan.res.lack) - 1.0
	ok(not Game.planner.plan(Game.rules.counts("field"), ["crane"], 3, Planner.MAX_TRY, sp, true).up, "말한 돈보다 1 적으면 세 칸으로는 아직 길이 없음")
	# 모자란 만큼 채우면 시작됨
	Game.state.money = float(ui.ai._plan.res.lack)
	ui.refresh()
	await frames(2)
	ok(ui.ai.find_child("PlanGo", true, false) != null, "돈이 바뀌면 단추가 돌아옴")
	ui.ai._ask_plan("field", "crane")
	for i in 1200:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	ok(Num.truthy(ui.ai._plan.res.ok) and Num.truthy(ui.ai._plan.res.up), "그 돈이면 길이 있음")
	await _end()
	return true


func test_발자국이_없을_때와_얻을_때() -> bool:
	TendPlan.test_still = 0
	var steps := await _start(UiLayout.PHONE)
	ok(steps != null, "시작")
	# 하는 중에 길이 어긋나 다시 찾아도 또 쓰지 않음
	Game.state.guide.n = 1
	for k in Game.state.z.field.tiles:
		if Game.state.z.field.tiles[k] == "grass":
			Game.state.z.field.tiles[k] = "paddy"
	ui.refresh()
	for i in 1200:
		await frames(1)
		if not ui.ai._plan.busy:
			break
	eq(GuideSteps.count(Game.state), 1, "다시 찾는 것은 공짜")
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	Game.state.guide = {"n": 0}
	ui.state.ai_open = true
	ui.state.sel_sp = ""
	ui.ai._pick("crane")
	for i in 300:
		await frames(1)
		if ui.ai.find_child("PlanGo", true, false) != null:
			break
	var go: Button = ui.ai.find_child("PlanGo", true, false)
	ok(go != null and not go.disabled and go.modulate.a < 1.0, "흐리지만 눌림")
	go.pressed.emit()
	await frames(3)
	var l: Label = ui.ai.find_child("PlanLine0", true, false)
	ok(l != null and UiKit.plain(l.text) == UiPlanLook.NO_STEP, "얻는 법 한 줄")
	ok(not ui.guide.visible, "길잡이는 시작하지 않음")
	var w: Button = ui.ai.find_child("GuideWalk", true, false)
	ok(w != null and ui.ai.sheet.get_global_rect().encloses(w.get_global_rect()), "걷기 단추가 창 안")
	w.pressed.emit()
	await frames(3)
	eq(Game.mode, Game.MODE_WALK, "걷기로 감")
	# 얻는 순간의 그림
	ui.step_gain.show_gain({"got": 0, "n": 1, "full": false})
	ok(not ui.step_gain.visible, "얻은 것이 없으면 뜨지 않음")
	ui.step_gain.show_gain({"got": 1, "n": 3, "full": true})
	ok(ui.step_gain.visible, "얻으면 날아감")
	ok(Rect2(Vector2.ZERO, tree.root.get_visible_rect().size).encloses(ui.step_gain.strip()), "화면 안")
	ui.step_gain._process(10.0)
	ok(not ui.step_gain.visible, "잠깐 뒤 사라짐")
	Game.set_mode(Game.MODE_TEND)
	TendPlan.test_still = -1
	await _end()
	return true
