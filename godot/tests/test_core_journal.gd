extends TestCase
## 관찰 일지의 규칙(GD-46): 하루 한 쪽, 그날 일로 채움, 돈과 한도, 일곱 쪽마다 지원금, 저장


func _day(seen: Array, recs: Array) -> void:
	Game.state.today.watched = {}
	Game.state.today.recs = recs
	for id in seen:
		Game.state.today.watched[id] = 1


func test_돈과_한도() -> bool:
	Game.new_game("", "")
	ok(not Game.state.has("journal"), "안 쓴 판의 저장에는 열쇠가 없음")
	_day([], [])
	eq(Journal.draft(Game.state).m, 0.0, "아무도 못 보면 0")
	_day(["crane", "mallard"], [])
	eq(Journal.draft(Game.state).m, 2.0, "두 종이면 2")
	_day(["crane", "mallard", "kestrel", "swan", "stork"], [])
	eq(Journal.draft(Game.state).m, 2.0, "다섯 종이어도 2")
	_day(["crane"], [{"sp": "crane", "k": 1}])
	eq(Journal.draft(Game.state).m, 2.0, "처음 본 이웃이 있으면 +1")
	_day(["crane"], [{"sp": "crane", "k": 2}])
	var d := Journal.draft(Game.state)
	eq(d.m, 2.0, "단계가 오른 이웃이 있으면 +1")
	ok(d.new.is_empty() and d.up.size() == 1, "둘째 단계는 처음 본 것이 아님")
	_day(["crane", "mallard", "kestrel", "swan"], [{"sp": "crane", "k": 1}, {"sp": "swan", "k": 3}])
	eq(Journal.draft(Game.state).m, 3.0, "하루에 많아야 3")
	return true


func test_하루_한_쪽과_지원금() -> bool:
	Game.new_game("", "")
	_day(["crane"], [])
	var m0 := float(Game.state.money)
	ok(not Journal.write(Game.state).is_empty(), "씀")
	eq(float(Game.state.money), m0 + 1.0, "돈 +1")
	ok(Journal.written_today(Game.state), "오늘 썼음")
	ok(Journal.write(Game.state).is_empty(), "하루에 한 번")
	eq(float(Game.state.money), m0 + 1.0, "두 번 받지 않음")
	# 하루 걸러 써도 일곱째 쪽에 지원금
	for i in range(2, 15):
		Game.state.day += 2
		_day(["crane"], [])
		var a := float(Game.state.money)
		var pg := Journal.write(Game.state)
		eq(float(Game.state.money) - a, 11.0 if i % 7 == 0 else 1.0, "%d쪽째" % i)
		eq(pg.has("g"), i % 7 == 0, "%d쪽째 지원금" % i)
	eq(Journal.pages(Game.state).size(), 14, "열네 쪽")
	# 저장을 거쳐도 그대로이고, 옛 저장(일지 없음)도 읽힘
	ok(Game.store.import_text(Game.store.export_text()), "읽힘")
	eq(Journal.pages(Game.state).size(), 14, "쪽이 남음")
	ok(Journal.written_today(Game.state), "오늘 쓴 것도 앎")
	Game.state.erase("journal")
	ok(Game.store.import_text(Game.store.export_text()), "옛 저장도 읽힘")
	eq(Journal.pages(Game.state).size(), 0, "쪽 없음")
	return true


func test_결산에_한_줄() -> bool:
	Game.new_game("", "")
	var n: int = Game.sim.settlement().rows.size()
	_day(["crane"], [])
	var n1: int = Game.sim.settlement().rows.size()
	Journal.write(Game.state)
	var rows: Array = Game.sim.settlement().rows
	eq(rows.size(), n1 + 1, "일지 줄")
	eq(rows[-1], ["관찰 일지를 씀", "돈 +1"], "글")
	ok(n <= n1, "일지 전에는 줄이 없음")
	return true


func test_쪽의_글과_한_줄() -> bool:
	Game.new_game("", "")
	var sp: Dictionary = Game.content.sp
	var zn := func(z): return str(Game.content.zone(z).name)
	_day([], [])
	eq(Journal.lines(Journal.draft(Game.state), sp, zn), ["겨울 들녘에서 조용한 하루를 보냈어요. 만난 이웃은 없어요."] as Array[String], "만난 이웃이 없는 날도 한 줄")
	_day(["crane", "kestrel"], [{"sp": "crane", "k": 1}])
	eq(Journal.lines(Journal.draft(Game.state), sp, zn), ["겨울 들녘에서 두루미와 황조롱이를 만났어요.", "처음 본 이웃은 두루미예요."] as Array[String], "만난 이웃과 처음 본 이웃")
	_day(["crane", "kestrel", "swan", "mallard", "stork"], [])
	ok(Journal.lines(Journal.draft(Game.state), sp, zn)[0].ends_with(" 외 2종을 만났어요."), "다섯부터는 셋과 나머지 수")
	# 하루에 두 구역을 다닌 날
	var other := ""
	for id in sp:
		if str(sp[id].zone) == "stream":
			other = id
			break
	_day(["crane", other], [])
	ok(Journal.lines(Journal.draft(Game.state), sp, zn)[0].begins_with("겨울 들녘과 " + str(Game.content.zone("stream").name) + "에서 "), "두 구역을 모두 적음")
	# 직접 남긴 한 줄: 앞뒤 빈칸을 떼고 30자까지. 비면 열쇠가 없음(옛 쪽과 같은 꼴)
	_day([], [])
	var pg := Journal.write(Game.state, "   ")
	ok(not pg.has("memo") and not pg.has("sv") and not pg.has("sm"), "안 적으면 새 열쇠가 없음")
	Game.state.day += 1
	pg = Journal.write(Game.state, " " + "가".repeat(40))
	eq(pg.memo, "가".repeat(30), "30자까지")
	ok(Game.store.import_text(Game.store.export_text()), "저장을 거침")
	eq(Journal.pages(Game.state)[-1].memo, "가".repeat(30), "한 줄이 남음")
	# 조사 기록: 그날 낸 수와 함께 받은 돈
	Game.state.day += 1
	Game.state.today.surveyN = 0
	Survey.add(Game.state, {"sp": "crane", "what": "track", "type": "passed"}, "field")
	pg = Journal.write(Game.state)
	var m0 := float(Game.state.money)
	Journal.note_survey(Game.state, pg, Survey.submit(Game.state))
	eq(pg.sv, 1, "기록 수")
	eq(pg.sm, float(Game.state.money) - m0, "함께 받은 돈")
	eq(Journal.lines(pg, sp, zn)[-1], "흔적 조사 기록을 1장 냈어요.", "글")
	return true
