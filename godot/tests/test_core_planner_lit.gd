extends TestCase
## 길잡이는 부르는 이웃의 문헌 방향대로만 권함(규원 12월 26일): 늘리는 땅은 좋은 땅만, 좋은 땅은 줄이지 않음.
## 판은 처음 판과, 거기서 2~10칸을 바꾼 48판(씨앗 고정). 일곱 이웃, 3칸에서 5칸, 돈 30과 6.

const TO := ["paddy", "paddy", "marsh", "marsh", "marsh", "water", "water", "wood", "grass"]


func _boards(n0: Dictionary) -> Array:
	var out := [n0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 46
	for i in 48:
		var n: Dictionary = n0.duplicate()
		for j in 2 + i % 9:
			var fr: String = ["grass", "grass", "paddy", "wood"][rng.randi() % 4]
			var to: String = TO[rng.randi() % TO.size()]
			if fr != to and Rules.g(n, fr) > 0:
				n[fr] = Rules.g(n, fr) - 1
				n[to] = Rules.g(n, to) + 1
		out.append(n)
	return out


func test_문헌대로만() -> bool:
	Game.new_game("", "")
	var state0 := Num.js_json(Game.state)
	var fm: FieldModel = Game.rules.fm
	var n0: Dictionary = Game.rules.counts("field")
	var score0 := fm.species_ids.map(func(id): return fm.score(id, n0))
	var spend: Dictionary = Game.plan_spend("field")
	ok(Game.plan_lit(), "처음 값은 켬")
	var bad_add := 0
	var bad_cut := 0
	var found := 0
	var other := 0
	for money in [30.0, 6.0]:
		spend.money = money
		for n in _boards(n0):
			for id in fm.species_ids:
				for k in [3, 4, 5]:
					var r: Dictionary = Game.planner.plan(n, [id], k, Planner.MAX_TRY, spend, true)
					if not r.ok:
						continue
					found += 1
					# 문헌 방향은 자료에서 바로 읽어 견줌
					var dirs: Dictionary = fm.M.species[id].dirs
					for mv in r.moves:
						bad_add += int(float(dirs.get(fm.M.tile2land[mv.to], 0)) <= 0.0)
						bad_cut += int(float(dirs.get(fm.M.tile2land[mv.from], 0)) > 0.0)
					for o in r.species:
						if o != id and int(r.species[o].after) < int(r.species[o].before) and fm.ratio(o, n) <= Planner.R_OTHER and fm.ratio(o, Planner.n_of([r.to.paddy, r.to.grass, r.to.wood, r.to.water, r.to.marsh, r.to.greenhouse], n)) <= Planner.R_OTHER:
							other += 1
					if r.cost > money + 1e-6 or r.used > k:
						fail("돈이나 칸을 넘음 " + str(r))
	ok(found > 300, "답이 있는 물음 " + str(found))
	eq(bad_add, 0, "좋은 땅이 아닌 땅을 늘리는 답")
	eq(bad_cut, 0, "좋은 땅을 줄이는 답")
	eq(other, 0, "다른 이웃의 단계를 내리는 답")
	eq(Num.js_json(Game.state), state0, "저장할 것은 그대로")
	eq(fm.species_ids.map(func(id): return fm.score(id, n0)), score0, "예보의 값은 그대로")
	return true


func test_끄면_앞의_답() -> bool:
	Game.new_game("", "")
	var n0: Dictionary = Game.rules.counts("field")
	var spend: Dictionary = Game.plan_spend("field")
	var g: Dictionary = GuideSteps.cfg()
	g.literature = false
	ok(not Game.plan_lit(), "config 하나로 끔")
	g.literature = true
	ok(Game.plan_lit(), "다시 켬")
	var a: Dictionary = Game.planner.plan(n0, ["stork"], 3, Planner.MAX_TRY, spend, false)
	var b: Dictionary = Game.planner.plan(n0, ["stork"], 3, Planner.MAX_TRY, spend)
	eq(a.moves, b.moves, "인자를 안 주면 거르지 않음(기준 구현과 같음)")
	return true
