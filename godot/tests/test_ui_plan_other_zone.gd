extends TestCase
## 길잡이의 화면 쪽이 답("어느 땅을 어느 땅으로 몇 칸")만 받으면 다른 구역에서도 도는가(GD-46).
## 지금 게임에서 길잡이는 겨울 들녘에만 있음. 여기의 답은 시험이 지어낸 것이고 계획기는 부르지 않음.

## 구역: [바꿀 땅, 될 땅]. 두 칸
const ANSWER := {"stream": ["farm", "bankwood"], "forest": ["conifer", "broadleaf"], "coast": ["farmflat", "mud"]}


func test_답만_넣으면_다른_구역도() -> bool:
	var rel0: Release = Game.release
	Game.release = Release.all_open()
	Game.sim.release = Game.release
	UiLayout.override_kind = UiLayout.PHONE
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	var ui: GameUi = main.get_node("UI")
	await frames(2)
	for zid in ANSWER:
		Game.new_game("", "")
		Game.state.tut = {"done": true, "step": 0}
		Game.state.z[zid].open = true
		Game.state.flags["opened_" + zid] = true
		Game.state.money = 60
		Game._set_input_kind(Game.INPUT_TOUCH)
		ok(Game.sim.set_zone(zid), zid + ": 구역을 옮김")
		Game.set_mode(Game.MODE_TEND)
		ui.relayout()
		await frames(4)
		var tend: TendMode = ui.tend_node()
		tend.ask_here = false
		var from: String = ANSWER[zid][0]
		var to: String = ANSWER[zid][1]
		var tiles: Dictionary = Game.state.z[zid].tiles
		# 바꿀 땅이 두 칸보다 적은 판이면 채움
		for k in tiles:
			if tiles.values().count(from) >= 3:
				break
			if tiles[k] != from:
				tiles[k] = from
		var id: String = GameUi.shown_species(zid)[0].id
		ok(not UiAiPanel.plan_available(zid, id), zid + ": 길잡이 단추는 없음")
		ok(not ui.ai.start_guide("field", "crane", {"moves": []}), zid + ": 지금 구역이 아니면 시작하지 않음")
		ok(not ui.ai.start_guide(zid, id, {"moves": [{"from": from, "to": to, "n": 90}]}), zid + ": 칸이 모자라면 시작하지 않음")
		var before := GuideSteps.count(Game.state)
		ok(ui.ai.start_guide(zid, id, {"moves": [{"from": from, "to": to, "n": 2}], "up": true}), zid + ": 시작")
		await frames(4)
		eq(GuideSteps.count(Game.state), before - 1, zid + ": 발자국 하나를 씀")
		var steps: PlanSteps = ui.ai._plan.get("steps")
		ok(steps != null and ui.guide.visible, zid + ": 할 일 카드")
		if steps == null:
			continue
		var t: Label = ui.guide.find_child("JobText", true, false)
		eq(UiKit.plain(t.text), str(Game.content.zone(zid).tile[to].name) + " 2칸 만들기", zid + ": 그 구역의 땅 이름")
		eq(tend.plan._marks.size(), 2, zid + ": 밝은 칸 둘")
		ok(tend.plan.hand.visible and tend.plan.veil.visible, zid + ": 손가락과 어두운 막")
		eq(tend.tool_id, to, zid + ": 맞는 도구")
		for i in 2:
			var k: String = steps.open_slots()[0].cell
			tend._on_tap(tend.cell_screen_pos(k))
			await frames(3)
			eq(tiles[k], to, zid + ": 누르면 칠해짐")
		ok(steps.finished() and ui.guide.find_child("Done", true, false) != null, zid + ": 다 됐어요")
		ui.guide._process(UiGuide.DONE_SEC + 0.1)
		await frames(2)
		ok(not ui.guide.visible, zid + ": 저절로 닫힘")
		# 바꿀 땅이 사라지면 다시 물을 데가 없으니 조용히 걷음
		Game.state.guide = {"n": 1}
		ok(ui.ai.start_guide(zid, id, {"moves": [{"from": from, "to": to, "n": 1}]}), zid + ": 이웃의 단계와 up 이 없는 답")
		await frames(3)
		for k in tiles:
			if tiles[k] == from:
				tiles[k] = "sand" if zid == "coast" else ("rock" if zid == "forest" else "pool")
		ui.refresh()
		await frames(3)
		ok(not ui.guide.visible and tend.plan._marks.is_empty(), zid + ": 길이 없어지면 걷힘")
	UiLayout.override_kind = ""
	Game._set_input_kind(Game.INPUT_PC)
	main.queue_free()
	await frames(2)
	Game.release = rel0
	Game.sim.release = rel0
	Game.new_game("", "")
	return true
