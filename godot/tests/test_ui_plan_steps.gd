extends TestCase
## 부르는 길 찾기의 점선 칸(GD-46): 같은 땅의 어느 칸을 칠해도 하나로 침, 되돌리면 다시 남음, 점선을 누르면 바로 칠해짐, 다 칠하면 기다리라고 말함.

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


func test_눌러서_다_칠함() -> bool:
	UiLayout.override_kind = UiLayout.PHONE
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	Game._set_input_kind(Game.INPUT_TOUCH)
	Game.state.money = 40
	ui.state.ai_open = true
	ui.relayout()
	await frames(3)
	tend = ui.tend_node()
	ui.ai._pick("crane")
	for i in 600:
		await frames(1)
		if ui.ai.find_child("PlanGo", true, false) != null:
			break
	ui.state.tab = "care"
	ui.ai._ask_plan("field", "crane")
	for i in 1200:
		await frames(1)
		if ui.ai._plan.res != null:
			break
	var steps: PlanSteps = ui.ai._plan.steps
	ok(steps != null and steps.slots.size() > 0, "점선이 나옴")
	var all := steps.slots.size()
	var cell: String = steps.slots[0].cell
	var to: String = steps.slots[0].to
	# 엉뚱한 도구를 들고 있어도 점선의 땅으로
	tend.set_tool("water" if to != "water" else "wood")
	tend._on_tap(tend.cell_screen_pos(cell))
	await frames(3)
	eq(Game.state.z.field.tiles[cell], to, "점선을 누르면 그 땅으로 바로 칠해짐")
	eq(tend.tool_id, to, "그 땅이 도구로 들림")
	eq(ui.state.tab, "tile", "도구 칸도 칸 갈래로")
	eq(steps.done_count(), 1, "하나 줄어듦")
	eq(tend.plan._marks.size(), all - 1, "판 위의 점선도 하나 줄어듦")
	ok(tend.undo_last(), "되돌리기")
	await frames(3)
	eq(steps.done_count(), 0, "되돌리면 점선이 돌아옴")
	eq(tend.plan._marks.size(), all, "판 위에도")
	# 화면 틀을 다시 지어도 이어짐
	ui.relayout()
	await frames(3)
	ok(ui.ai._plan.get("steps") == steps, "다시 지어도 답이 남음")
	for i in all:
		if steps.finished():
			break
		tend.ask_here = false
		tend._on_tap(tend.cell_screen_pos(steps.open_slots()[0].cell))
		await frames(3)
	ok(steps.finished(), "다 칠함")
	eq(tend.plan._marks.size(), 0, "점선이 없음")
	var w: Label = ui.ai.find_child("PlanWait", true, false)
	ok(w != null and UiKit.plain(w.text) == UiPlanLook.WAIT, "이제 기다려 봐요")
	Bus.morning.emit()
	await frames(2)
	ok(ui.ai._plan.res == null, "하룻밤이 지나면 걷힘")
	UiLayout.override_kind = ""
	Game._set_input_kind(Game.INPUT_PC)
	return true


func test_찾는_동안() -> bool:
	TendPlan.test_still = 0
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.set_mode(Game.MODE_TEND)
	ui.state.ai_pc_open = true
	ui.relayout()
	await frames(2)
	ui.state.sel_sp = "crane"
	ui.ai._ask_plan("field", "crane")
	ok(ui.tend_node().plan.searching(), "칸들이 반짝임")
	var t0 := Time.get_ticks_msec()
	while ui.ai._plan.res == null and Time.get_ticks_msec() - t0 < 10000:
		await frames(1)
	ok(float(ui.ai._plan.t) >= UiAiPanel.FIND_SEC, "셈이 먼저 끝나도 이만큼은 보임")
	ok(not ui.tend_node().plan.searching(), "답이 오면 그침")
	TendPlan.test_still = 1
	ui.ai._ask_plan("field", "crane")
	ok(not ui.tend_node().plan.searching(), "움직임을 줄이면 건너뜀")
	await frames(3)
	TendPlan.test_still = -1
	return true
