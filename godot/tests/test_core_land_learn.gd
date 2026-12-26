extends TestCase
## 내 땅을 배우는 예보(core/land_learn.gd, GD-46): 성격 짓기, 살펴본 날의 증거, 배우기, 말하기, 옛 저장, 스위치

const Driver := preload("res://tools/golden/driver.gd")
const BANNED := ["AI", "모델", "베이즈", "확률", "똑똑", "정확"]


func _dr() -> Object:
	LandLearn.test_on = 1
	return Driver.new()


func _fresh(dr: Object, land_seed: int = 7) -> Dictionary:
	dr.store.reset()
	LandLearn.ensure(dr.store.S, dr.content, land_seed)
	return dr.store.S


func _done() -> bool:
	LandLearn.test_on = -1
	return true


func _ev(S: Dictionary, id: String, n: Array, k: Array) -> void:
	S.land.ev[id] = {"n": n, "k": k}


func test_성격은_대부분_작고_몇만_뚜렷함() -> bool:
	var dr := _dr()
	var sum := 0.0
	var sq := 0.0
	var big := 0
	var N := 0
	var low := 0.0
	for i in 400:
		var S := _fresh(dr, i)
		for sp in dr.content.allsp.filter(LandLearn.has_bias):
			var b: float = S.land.bias[sp.id]
			if sp.tier == "hard" or sp.id == "wfgoose":
				low = minf(low, b)
			else:
				sum += b
				sq += b * b
				big += 1 if absf(b) > 0.6 else 0
				N += 1
	eq(low, 0.0, "어려운 발길과 첫 아침의 이웃은 0 아래가 없음")
	near(sum / N, 0.0, 0.05, "가운데는 0")
	var got := sqrt(sq / N)
	var want := float(LandLearn.cfg().sd)
	ok(got > want * 0.85 and got < want * 1.02, "표준편차는 설정의 값(끝을 자른 만큼 조금 작음): %.3f" % got)
	ok(float(big) / N < float(LandLearn.cfg().strongShare), "뚜렷한 이웃은 설정의 몫 아래")
	var a: Dictionary = _fresh(dr, 3).land.bias.duplicate()
	eq(_fresh(dr, 3).land.bias, a, "같은 씨앗이면 같은 성격")
	ok(_fresh(dr, 4).land.bias != a, "다른 씨앗이면 다른 성격")
	return _done()


func test_치우침을_더한_값() -> bool:
	eq(LandLearn.shift(0.45, 0.0), 0.45, "0이면 끝자리까지 그대로")
	near(LandLearn.shift(0.5, 1.0), 0.7310585786, 1e-9, "로짓에 1을 더함")
	near(LandLearn.shift(LandLearn.shift(0.08, 1.3), -1.3), 0.08, 1e-12, "더했다 빼면 처음 값")
	return true


func test_성격이_없거나_꺼지면_그대로() -> bool:
	var dr := _dr()
	var texts := []
	for mode in ["없음", "꺼짐"]:
		LandLearn.test_on = 1 if mode == "없음" else 0
		dr.at_start = Callable() if mode == "없음" else func():
			LandLearn.test_on = 1
			LandLearn.ensure(dr.store.S, dr.content, 1)
			LandLearn.test_on = 0
		dr.run("field", "light", 5, 16, false)
		var S: Dictionary = dr.store.S.duplicate(true)
		if mode == "꺼짐":
			ok(S.land.ev.is_empty(), "꺼져 있으면 증거를 모으지 않음")
		dr.at_start = Callable()  # 자기를 쥔 부름이 남아 새지 않게
		S.erase("land")
		texts.append(Num.js_json(S))
	eq(texts[0], texts[1], "꺼 두면 성격이 있는 저장도 성격이 없는 판과 같음")
	return _done()


func test_살펴본_날만_셈() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	dr.sim.start_day()
	ok(not S.land.day.field.is_empty(), "아침에 그날의 칸이 참")
	dr.sim.next_morning()
	ok(S.land.ev.is_empty(), "살펴보지 않은 날은 셈에 없음")
	S.z.field.here["wfgoose"] = {"cell": "0,0"}
	var day: Dictionary = S.land.day.field.duplicate(true)
	dr.sim.watched("wfgoose")
	ok(S.land.ev.is_empty(), "그날은 아직 셈하지 않음")
	dr.sim.next_morning()
	eq(S.land.ev.size(), day.size(), "바라본 다음 아침에 그날 칸의 이웃이 모두 하나씩")
	for id in day:
		var t := LandLearn.tally(S, id)
		eq([t.n, t.k], [1, int(day[id][1])], id + ": 하루, 왔는가")
	return _done()


func test_일부러_부른_날과_자리_잡은_이웃은_뺌() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	dr.sim.start_day()
	dr.sim.ensure_here("field", "wfgoose")
	ok(not S.land.day.field.has("wfgoose"), "안내가 부른 이웃")
	dr.sim.start_day({"ensure": ["mallard"]})
	ok(not S.land.day.field.has("mallard"), "반드시 오게 한 이웃")
	dr.sim.start_day({"force": true})
	ok(S.land.day.field.is_empty(), "모두 오게 한 날")
	var n: Dictionary = dr.rules.counts("field")
	var id := ""
	for sp in dr.content.zone("field").species:
		if dr.rules.level(dr.rules.score(sp.id, n)) >= 1:
			id = sp.id
	ok(id != "", "보통 이상인 이웃이 있음")
	S.comfort[id] = 60
	dr.sim.start_day()
	ok(not S.land.day.field.has(id), "돌아오는 이웃")
	return _done()


func test_풀에는_성격이_없음() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	S.z.coast.open = true
	dr.sim.start_day()
	ok(not S.land.day.coast.is_empty(), "바닷가의 그날 칸은 참")
	for id in ["rugosa", "reed", "suaeda"]:
		ok(not S.land.bias.has(id), id + ": 성격이 없음")
		ok(not S.land.day.coast.has(id), id + ": 증거로 세지 않음")
	return _done()


func test_앉을_칸이_없으면_뺌() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	for k in S.z.field.tiles:
		if S.z.field.tiles[k] == "water":
			S.z.field.tiles[k] = "paddy"
	dr.sim.start_day()
	ok(not S.land.day.field.has("swan"), "물이 없으면 큰고니는 셈에 없음")
	return _done()


func test_배우기() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	var goose: Dictionary = dr.content.sp.beangoose
	var crane: Dictionary = dr.content.sp.crane
	for L in 3:
		eq(LandLearn.learned_p(S, goose, L), float(Cfg.d().arriveP.seldom[L]), "살펴본 날이 없으면 예보 그대로")
	eq(int(LandLearn.said(S, goose).dir), 0, "아직 말하지 않음")
	_ev(S, "beangoose", [4, 0, 0], [4, 0, 0])
	eq(int(LandLearn.said(S, goose).dir), 0, "네 번 보고는 아무리 자주 와도 말하지 않음")
	_ev(S, "beangoose", [5, 0, 0], [5, 0, 0])
	eq(int(LandLearn.said(S, goose).dir), 1, "다섯 번째부터 말함")
	_ev(S, "beangoose", [0, 9, 0], [0, 9, 0])
	eq(int(LandLearn.said(S, goose).dir), 1, "보통인데 아홉 날 내내 오면 자주")
	ok(LandLearn.learned_p(S, goose, 1) > 0.6, "배운 값이 오름")
	_ev(S, "beangoose", [0, 9, 0], [0, 4, 0])
	eq(int(LandLearn.said(S, goose).dir), 0, "예보만큼 오면 말하지 않음")
	_ev(S, "beangoose", [0, 0, 9], [0, 0, 2])
	eq(int(LandLearn.said(S, goose).dir), -1, "높음인데 아홉 날에 두 번이면 드묾")
	S.comfort.beangoose = 60
	eq(int(LandLearn.said(S, goose).dir), 0, "자리를 잡은 이웃에게는 드물다고 하지 않음")
	_ev(S, "crane", [0, 0, 20], [0, 0, 0])
	eq(int(LandLearn.said(S, crane).dir), 0, "어려운 발길에는 드묾이 없음")
	return _done()


func test_글() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	var z: Dictionary = dr.content.zone("field")
	var all := LandLearn.zone_lines(S, z.species)
	eq(all.size(), 1, "아직 없으면 한 줄")
	eq(LandLearn.news_line(S, z), "", "소식도 없음")
	_ev(S, "stork", [0, 9, 0], [0, 8, 0])
	_ev(S, "beangoose", [0, 0, 9], [0, 0, 0])
	all.append(LandLearn.why_line(S, dr.content.sp.stork))
	eq(all[-1], "내가 살펴본 9일 가운데 8일 왔어요. 이 땅에는 예보보다 자주 오는 편이에요.", "자주")
	all.append(LandLearn.why_line(S, dr.content.sp.beangoose))
	eq(all[-1], "내가 살펴본 9일 동안 한 번도 오지 않았어요. 이 땅에는 예보보다 드물게 오는 편이에요.", "한 번도")
	eq(LandLearn.why_line(S, dr.content.sp.crane), "", "모르는 이웃은 빈 글")
	var ls := LandLearn.zone_lines(S, z.species)
	eq(ls.slice(0, 2), ["내 땅에 자주 오는 이웃: 황새", "내 땅에 드물게 오는 이웃: 큰기러기"], "모아 보기")
	all.append_array(ls)
	var said := []
	for d in [1, 2, 3]:
		S.day = d
		var t := LandLearn.news_line(S, z)
		eq(LandLearn.news_line(S, z), t, "같은 날 다시 물어도 같은 글")
		said.append(t)
	said.sort()
	eq(said, ["", "이 땅은 큰기러기가 드물게 찾는 곳이에요.", "이 땅은 황새가 유난히 자주 찾는 곳이에요."], "하루에 하나, 한 번씩만")
	all.append_array(said + [LandLearn.mark_text(1), LandLearn.mark_text(-1), LandLearn.mark_tip(1), LandLearn.mark_tip(-1)])
	for t in all:
		for w in BANNED:
			ok(not str(t).contains(w), "쓰지 않는 말 '" + w + "': " + str(t))
	return _done()


func test_오늘의_소식에_나옴() -> bool:
	var dr := _dr()
	var S := _fresh(dr)
	_ev(S, "stork", [0, 9, 0], [0, 8, 0])
	dr.sim.start_day()
	eq(S.today.news[0].text, "이 땅은 황새가 유난히 자주 찾는 곳이에요.", "첫 줄")
	ok(S.today.news.size() <= 3, "소식은 셋까지")
	return _done()


func test_옛_저장을_열면_성격이_생기고_잃는_것이_없음() -> bool:
	var dr := _dr()
	var text := FileAccess.get_file_as_string("res://tests/fixtures/core/web_save.json")
	dr.store.path = "user://test_land_%d.json" % OS.get_process_id()
	dr.store.S = dr.store.patch(Num.parse_json(text, true))
	var S: Dictionary = dr.store.S
	var before := Num.js_json(S)
	ok(LandLearn.ensure(S, dr.content), "성격이 생김")
	eq(S.land.bias.size(), dr.content.allsp.size() - 3, "풀 셋을 뺀 모든 이웃에게 하나씩")
	var kept := S.duplicate(true)
	kept.erase("land")
	eq(Num.js_json(kept), before, "만난 이웃, 기록, 깃든 이웃 등 나머지는 그대로")
	# 저장했다 열어도 같은 성격과 배움
	dr.sim.start_day()
	dr.sim.watched("mallard")
	dr.sim.next_morning()
	var again: Dictionary = dr.store.patch(Num.parse_json(Num.js_json(S), true))
	ok(not LandLearn.ensure(again, dr.content), "다시 열면 새로 짓지 않음")
	eq(Num.js_json(again.land), Num.js_json(S.land), "성격과 배움이 이어짐")
	for sp in dr.content.allsp:
		eq(LandLearn.said(again, sp), LandLearn.said(S, sp), sp.id + ": 같은 말")
	return _done()


func test_새_판을_열_때() -> bool:
	Game.new_game("", "")
	ok(not Game.state.has("land"), "시험과 도구에서는 저절로 생기지 않음")
	LandLearn.test_on = 1
	Game.new_game("", "")
	ok(LandLearn.active(Game.state), "켜면 새 판에 생김")
	LandLearn.test_on = 0
	Game.new_game("", "")
	ok(not Game.state.has("land"), "꺼 두면 생기지 않음")
	return _done()
