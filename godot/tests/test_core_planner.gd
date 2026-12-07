extends TestCase
## 예산 계획기(core/planner.gd)가 기준 구현과 같은 답을 내는가, 그리고 화면이 부르는 길(Game.request_plan).
## 금본은 tests/fixtures/core/plans.json: tools/golden/ref_plan.js가 model/experiments/plan_budget/out/py_plans.json
## (파이썬 기준 plan.py, 판 100곳, 1,264건)에서 예산(3, 5) x (찾음, no_gain, no_valid)마다 24건씩 같은 간격으로 뽑고,
## 시작이 범위 밖(out_of_range)과 이미 높음(already_high)을 6건씩 더한 156건. 뽑기 전에 1,264건 모두가 파이썬과 같은 상태임을 봄.

const FIX := "res://tests/fixtures/core/plans.json"


static func board_n(b: Dictionary) -> Dictionary:
	# 기준 구현(05_plan.js의 toN)과 같은 칸 개수: 갈대밭과 물꼬는 0
	return {"paddy": b.paddy, "grass": b.grass, "wood": b.wood, "water": b.water, "marsh": b.marsh, "greenhouse": b.greenhouse,
		"house": b.house, "reedbed": 0, "@watergate": 0}


static func state_list(c: Dictionary) -> Array:
	var out := []
	for land in Planner.LANDS:
		out.append(int(c[land]))
	return out


func test_기준_구현과_같은_답() -> bool:
	var F: Dictionary = Num.parse_json(FileAccess.get_file_as_string(FIX))
	var pl := Planner.new(FieldModel.shared())
	var same := 0
	var same_cap := 0
	var bad := []
	var t0 := Time.get_ticks_msec()
	for c in F.cases:
		var n := board_n(c.board)
		var r := pl.plan(n, [c.id], int(c.k), 0)
		var got = state_list(r.to) if r.ok else null
		var want = c.s.map(func(x): return int(x)) if c.s != null else null
		var ok_case: bool = got == want and r.reason == c.reason
		if c.py_s != null or c.s != null:
			ok_case = ok_case and (c.py_s == null) == (c.s == null)
		if ok_case:
			same += 1
		elif bad.size() < 5:
			bad.append("%s 판 %d %s 예산 %d: 바란 값 %s %s, 나온 값 %s %s" % [c.group, int(c.b), c.id, int(c.k), str(want), c.reason, str(got), r.reason])
		# 후보 상한 100(게임에서 쓰는 값)
		var rc := pl.plan(n, [c.id], int(c.k), 100)
		var gotc = state_list(rc.to) if rc.ok else null
		var wantc = c.cap100.s.map(func(x): return int(x)) if c.cap100.s != null else null
		if gotc == wantc and rc.reason == c.cap100.reason and rc.capped == c.cap100.capped:
			same_cap += 1
		elif bad.size() < 5:
			bad.append("상한 100, %s 판 %d %s: 바란 값 %s %s, 나온 값 %s %s" % [c.group, int(c.b), c.id, str(wantc), c.cap100.reason, str(gotc), rc.reason])
	print("  계획기 금본: 상한 없이 %d/%d, 상한 100 %d/%d 같음 (%.1f초)" % [same, F.cases.size(), same_cap, F.cases.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	eq(bad, [], "다른 건")
	eq(same, F.cases.size(), "상한 없이 같은 건")
	eq(same_cap, F.cases.size(), "상한 100에서 같은 건")
	var reasons := {}
	for c in F.cases:
		reasons[c.reason] = true
	eq(reasons.size(), 5, "찾음과 못 찾은 이유 넷(이미 높음, 범위 밖, 오름 없음, 제약)이 다 들어 있음")
	return true


func test_바꾸는_일과_칸_수() -> bool:
	var pl := Planner.new(FieldModel.shared())
	var n := {"paddy": 15, "grass": 14, "wood": 7, "water": 0, "marsh": 0, "greenhouse": 0, "house": 1, "reedbed": 0, "@watergate": 0}
	for k in [3, 5]:
		var r := pl.plan(n, ["swan"], k)
		ok(r.ok, "예산 %d: 큰고니의 계획이 있음" % k)
		var moved := 0
		for m in r.moves:
			moved += m.n
			ok(m.from != m.to and m.from in Planner.LANDS and m.to in Planner.LANDS, "바꾸는 짝")
		eq(moved, r.used, "바꾸는 일의 칸 수의 합이 쓴 칸 수")
		ok(r.used <= k, "예산 안")
		ok(r.species.swan.score_after > r.species.swan.score_before, "목표 점수가 오름")
		for o in r.species:
			if o != "swan" and r.species[o].after < r.species[o].before:
				# 단계가 내려간 다른 종은 바꾼 뒤 기록 범위 밖이어야 함(그때만 허용)
				ok(FieldModel.shared().ratio(o, Planner.n_of(state_list(r.to), n)) > Planner.R_OTHER, o + "가 내려가면 범위 밖일 때뿐")
	return true


func test_그날의_돈에_맞춤() -> bool:
	var pl := Planner.new(FieldModel.shared())
	var n := {"paddy": 15, "grass": 14, "wood": 7, "water": 0, "marsh": 0, "greenhouse": 2, "house": 1, "reedbed": 0, "@watergate": 0}
	var cost := {"paddy": 3.0, "grass": 3.0, "wood": 3.0, "water": 3.0, "marsh": 3.0}
	for money in [0.0, 2.0, 3.0, 7.0, 9.0, 100.0]:
		var spend := {"money": money, "cost": cost, "refund": 8.0}
		var r := pl.plan(n, ["swan"], 5, 100, spend)
		if r.ok:
			ok(r.cost <= money + 1e-9, "돈 %s: 드는 돈 %s가 가진 돈 안" % [money, r.cost])
			var g: int = n.greenhouse - int(r.to.greenhouse)
			ok(Planner.affordable(state_list(r.from), state_list(r.to), money, cost, 8.0), "돈 %s: 그날 할 수 있음" % money)
			if g == 0:
				ok(r.used * 3.0 <= money, "돈 %s: 헐지 않으면 바꾸는 칸마다 3" % money)
		else:
			ok(r.reason in [Planner.NO_GAIN, Planner.NO_VALID], "돈 %s: 못 찾은 이유 %s" % [money, r.reason])
	eq(pl.plan(n, ["swan"], 5, 100, {"money": 0.0, "cost": cost, "refund": 8.0}).reason, Planner.NO_GAIN, "돈이 없으면 바꿀 수 있는 상태가 없음")
	# 헐면 돈이 돌아오므로 가진 돈이 3이어도 비닐하우스를 헐고 더 바꿀 수 있음
	ok(Planner.affordable([15, 14, 7, 0, 0, 2], [15, 14, 7, 2, 0, 0], 3.0, cost, 8.0), "돈 3: 비닐하우스 둘을 헐어 물 둘")
	ok(not Planner.affordable([15, 14, 7, 0, 0, 0], [15, 14, 5, 2, 0, 0], 3.0, cost, 8.0), "돈 3: 숲 둘을 물로는 못 함")
	return true


func test_화면이_부르는_길() -> bool:
	Game.store.reset()
	Game.state.money = 30
	var got := []
	var busy := [0]
	var on_ready := func(z, ids, res): got.append([z, ids, res])
	var on_busy := func(z, ids): busy[0] += 1
	Game.plan_ready.connect(on_ready)
	Game.plan_busy.connect(on_busy)
	# 모델이 없는 구역은 곧바로 없음
	Game.request_plan("stream", ["eoreumchi"], 3)
	eq(got.size(), 1, "냇가: 곧바로 답")
	eq(got[0][2].reason, Planner.NO_MODEL, "냇가: 모델이 없다는 이유(화면은 지금의 귀띔을 씀)")
	got.clear()
	Game.planner = Planner.new(FieldModel.shared())  # 기억을 비움
	var t0 := Time.get_ticks_usec()
	Game.request_plan("field", ["swan"], 3)
	var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
	eq(busy[0], 1, "기억이 없으면 먼저 '살펴보는 중'")
	ok(call_ms < 16.0, "부르는 쪽은 한 장면 안(%.2fms)" % call_ms)
	var f := 0
	while got.is_empty() and f < 600:
		await frames(1)
		f += 1
	eq(got.size(), 1, "따로 돌린 답이 옴")
	var res: Dictionary = got[0][2]
	for k in ["ok", "reason", "targets", "budget", "used", "from", "to", "moves", "cost", "up", "species", "tries", "capped", "states", "ms"]:
		ok(res.has(k), "답의 열쇠 " + k)
	eq(res.targets, ["swan"], "목표 종")
	ok(res.cost <= 30.0, "가진 돈 안")
	eq(res.species.keys().size(), 7, "일곱 종의 단계 앞뒤")
	got.clear()
	busy[0] = 0
	Game.request_plan("field", ["swan"], 3)
	ok(got.size() == 1 and busy[0] == 0, "같은 판은 곧바로(기억)")
	Game.plan_ready.disconnect(on_ready)
	Game.plan_busy.disconnect(on_busy)
	return true
