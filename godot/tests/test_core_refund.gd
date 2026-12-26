extends TestCase
## 돈 되는 칸을 헐 때의 환급(12월 11일 규원이 정함): 구역의 처음 판에 놓여 있던 돈 되는 칸은 헐어도 돈이 돌아오지 않고,
## 플레이어가 지은 돈 되는 칸은 지은 값의 절반이 돌아옴. 처음 칸을 헐고 같은 자리에 다시 지은 것은 지은 칸으로 셈.
## 묻는 함수는 Sim.refund_of 하나(헐기, 가꾸는 화면의 글 TendText.refund_at, 계획 Game.plan_spend가 씀). 웹 판 sim.js와 같은 규칙.


func _setup() -> Dictionary:
	var c := Content.new()
	var st := Store.new(c)
	st.disabled = true
	var rl := Rules.new(c, st, FieldModel.shared())
	var sim := Sim.new(c, st, rl)
	st.reset()
	st.S.started = true
	st.S.money = 100
	for zid in ["stream", "forest", "coast"]:
		st.S.z[zid].open = true
	sim.start_day()
	return {"c": c, "st": st, "sim": sim}


func test_처음_칸과_지은_칸() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var S: Dictionary = o.st.S
	var Z: Dictionary = S.z.stream
	var farm := ""
	for k in Z.tiles:
		if Z.tiles[k] == "farm":
			farm = k
			break
	ok(farm != "", "냇가의 처음 판에 논밭이 있음")
	ok(sim.is_initial_money("stream", farm), "처음 놓인 칸")
	eq(sim.refund_of("stream", farm), 0.0, "처음 칸은 돌아오는 돈 0")
	var m0: float = S.money
	var r := sim.apply("stream", farm, {"t": "tile", "id": "bank"})
	eq(float(S.money), m0 - sim.tile_cost("stream", "bank"), "처음 칸을 헐면 바꾸는 값만 나감")
	eq(r.msg, "논밭을 헐었어요", "헐었다는 말")
	eq(r.sub, "처음부터 있던 칸이라 돌아오는 돈이 없어요. 날마다 들어오던 수입이 사라져요.", "돌아오는 돈이 없다는 말")
	ok(S.z.stream.has("torn") and Num.truthy(S.z.stream.torn.get(farm)), "헐었던 처음 칸을 남김")
	# 같은 자리에 다시 지으면 지은 칸
	sim.apply("stream", farm, {"t": "tile", "id": "farm"})
	ok(not sim.is_initial_money("stream", farm), "다시 지은 칸은 처음 칸이 아님")
	eq(sim.refund_of("stream", farm), 8.0, "지은 칸은 지은 값의 절반(16의 반)")
	var m1: float = S.money
	r = sim.apply("stream", farm, {"t": "tile", "id": "bank"})
	eq(float(S.money), m1 - sim.tile_cost("stream", "bank") + 8.0, "지은 칸을 헐면 8이 돌아옴")
	eq(r.sub, "지은 값의 절반이 돌아와요.", "돌아오는 말")
	# 처음 판에 없던 자리에 지은 돈 되는 칸
	var plain := ""
	for k in Z.tiles:
		if Z.tiles[k] == "bank" and k != farm:
			plain = k
			break
	sim.apply("stream", plain, {"t": "tile", "id": "farm"})
	eq(sim.refund_of("stream", plain), 8.0, "새 자리에 지은 칸도 절반")
	eq(sim.refund_of("stream", "0,0"), 0.0, "돈 되는 칸이 아니면 0")
	return true


func test_네_구역의_처음_칸은_모두_0() -> bool:
	var o := _setup()
	var sim: Sim = o.sim
	var c: Content = o.c
	var counts := {}
	for zid in ["field", "stream", "forest", "coast"]:
		var Z: Dictionary = o.st.S.z[zid]
		var n := 0
		for k in Z.tiles:
			if c.zone(zid).tile[Z.tiles[k]].money:
				n += 1
				eq(sim.refund_of(zid, k), 0.0, zid + " " + k + ": 처음 칸")
		counts[zid] = n
	eq(counts, {"field": 0, "stream": 2, "forest": 3, "coast": 5}, "처음 판의 돈 되는 칸 수")
	return true


func test_옛_저장도_그대로_읽힘() -> bool:
	# torn이 없는 옛 저장: 처음 판과 같은 자리의 돈 되는 칸은 처음 칸으로 셈하고, 다른 자리의 돈 되는 칸은 지은 칸으로 셈
	var o := _setup()
	var st: Store = o.st
	var Z: Dictionary = st.S.z.coast
	var text := st.export_text()
	var st2 := Store.new(o.c)
	st2.disabled = true
	ok(st2.import_text(text), "읽힘")
	ok(not st2.S.z.coast.has("torn"), "torn 없이 읽힘(저장의 꼴은 그대로)")
	var sim2 := Sim.new(o.c, st2, Rules.new(o.c, st2, FieldModel.shared()))
	for k in Z.tiles:
		if o.c.zone("coast").tile[Z.tiles[k]].money:
			eq(sim2.refund_of("coast", k), 0.0, "옛 저장의 처음 칸")
	return true


func test_계획은_처음_칸의_환급을_넣지_않음() -> bool:
	Game.store.reset()
	Game.state.money = 30
	Game.state.z.field.tiles["0,0"] = "greenhouse"  # 처음 판에 없던 자리: 지은 칸
	var sp := Game.plan_spend("field")
	eq(sp.refund, [8.0], "지은 비닐하우스 하나는 8")
	Game.store.reset()
	eq(Game.plan_spend("field").refund, [], "들녘의 처음 판에는 비닐하우스가 없음")
	eq(Planner.refund_sum([0.0, 8.0], 1), 0.0, "작은 것부터 셈함")
	eq(Planner.refund_sum(8.0, 2), 16.0, "한 칸 값이면 칸 수만큼")
	return true
