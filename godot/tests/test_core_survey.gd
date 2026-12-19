extends TestCase
## 흔적 조사의 규칙(core/survey.gd, GD-46): 기록 넣기, 안 낸 것, 값 셈(하루 상한, 다섯 장마다 지원금), 내기, 결산의 줄, 1.0 저장 열기


func _note(d: int, sp := "crane") -> void:
	var y = Game.state.year
	var d0 = Game.state.day
	Game.state.day = d
	Survey.add(Game.state, {"sp": sp, "what": "footprint", "type": "passed"}, "field")
	Game.state.day = d0
	Game.state.year = y


func test_값은_설정에서() -> bool:
	var c := Survey.cfg()
	eq(float(c.pay), 1.0, "기록 하나 1")
	eq(float(c.perDay), 2.0, "하루 둘까지")
	eq(float(c.every), 5.0, "다섯 장마다")
	eq(float(c.grant), 2.0, "지원금 2")
	eq(float(c.time), 1.5, "살피는 1.5초")
	eq(float(c.reach), 3.0, "손이 닿는 3m")
	return true


func test_넣기와_안_낸_것() -> bool:
	Game.new_game("", "")
	ok(not Game.state.has("survey"), "기록 전에는 저장에 열쇠가 없음")
	eq(Survey.pending(Game.state), 0, "없으면 빈 것")
	eq(Survey.sent(Game.state), 0, "낸 것 0")
	var nt := Survey.add(Game.state, {"sp": "crane", "what": "feather", "type": "passed"}, "field")
	ok(Game.state.has("survey"), "처음 기록할 때 생김")
	eq(Survey.pending(Game.state), 1, "하나")
	eq(nt.sp, "crane", "누구")
	eq(nt.what, "feather", "무엇")
	eq(nt.zone, "field", "어디")
	eq(float(nt.d), float(Game.state.day), "언제")
	return true


func test_하루_상한과_값() -> bool:
	Game.new_game("", "")
	var m0 := float(Game.state.money)
	for i in 3:
		_note(1)
	var q := Survey.quote(Game.state)
	eq(int(q.n), 3, "셋을 냄")
	eq(int(q.paid), 2, "값은 둘까지")
	eq(float(q.m), 2.0, "돈 2")
	eq(float(q.g), 0.0, "아직 지원금 없음")
	eq(float(Game.state.money), m0, "견적은 돈을 바꾸지 않음")
	var r := Survey.submit(Game.state)
	eq(float(Game.state.money), m0 + 2.0, "내면 돈 +2")
	eq(Survey.pending(Game.state), 0, "수첩이 빔")
	eq(Survey.sent(Game.state), 3, "낸 것 셋(값 없는 것도 셈)")
	eq(int(r.n), 3, "답의 수")
	# 같은 날 하나 더 찾아 내면 이미 둘을 받았으니 값이 없음
	_note(1)
	eq(float(Survey.submit(Game.state).m), 0.0, "같은 날 셋째는 값 없음")
	# 그날 안 내고 다음 날 내도 잃지 않음: 찾은 날로 셈
	_note(2)
	_note(2)
	_note(3)
	Game.state.day = 4
	var r2 := Survey.quote(Game.state)
	eq(int(r2.paid), 3, "둘째 날 둘, 셋째 날 하나")
	Game.state.day = 1
	return true


func test_다섯_장마다_지원금() -> bool:
	Game.new_game("", "")
	var m0 := float(Game.state.money)
	for d in [1, 1, 2, 2]:
		_note(d)
	var r := Survey.submit(Game.state)
	eq(float(r.g), 0.0, "넷째까지 지원금 없음")
	_note(3)
	r = Survey.submit(Game.state)
	eq(float(r.g), 2.0, "다섯째에 +2")
	eq(float(r.m), 1.0, "기록 값 1")
	eq(float(Game.state.money), m0 + 4.0 + 1.0 + 2.0, "모두 7")
	# 한 번에 다섯 장을 넘겨 내면 넘은 만큼 지원금
	for d in [4, 4, 5, 5, 6, 6, 7, 7, 8, 8]:
		_note(d)
	r = Survey.submit(Game.state)
	eq(Survey.sent(Game.state), 15, "열다섯 장")
	eq(float(r.g), 4.0, "열째와 열다섯째에 둘")
	# 상한을 넘겨 값이 없는 기록은 지원금 셈에도 들지 않음(설계의 모의값)
	for i in 6:
		_note(9)
	r = Survey.submit(Game.state)
	eq(Survey.sent(Game.state), 21, "스물한 장")
	eq(Survey.paid_all(Game.state), 17, "값을 받은 것은 열일곱")
	eq(float(r.g), 0.0, "값 없는 넷은 지원금에 안 듦")
	return true


func test_결산의_줄은_낸_날에만() -> bool:
	Game.new_game("", "")
	var rows0: Array = Game.sim.settlement().rows
	ok(not rows0.any(func(r): return str(r[0]).begins_with("조사 기록")), "안 낸 날에는 줄 없음")
	_note(int(Game.state.day))
	_note(int(Game.state.day))
	_note(int(Game.state.day))
	Survey.submit(Game.state)
	var rows: Array = Game.sim.settlement().rows
	ok(rows.has(["조사 기록 3장을 냄", "돈 +2"]), "낸 날의 줄")
	eq(float(Game.state.today.survey), 2.0, "오늘 받은 돈")
	return true


func test_탐조대에서만_냄() -> bool:
	Game.new_game("", "")
	ok(not Survey.can_submit_at(Game.state, "hide"), "기록이 없으면 못 냄")
	_note(1)
	ok(not Survey.can_submit_at(Game.state, ""), "탐조대 밖에서는 못 냄")
	for h in ["hide", "pavilion", "water_cam", "mud_cam", "tree_hide"]:
		ok(Survey.can_submit_at(Game.state, h), h + " 에서 냄")
	return true


func test_조사_기록이_없는_저장도_열림() -> bool:
	Game.new_game("", "")
	ok(not Game.state.has("survey"), "1.0 꼴의 저장")
	ok(Game.store.import_text(Game.store.export_text()), "읽힘")
	eq(Survey.pending(Game.state), 0, "빈 수첩")
	eq(Survey.quote(Game.state).n, 0, "낼 것 없음")
	eq(Survey.submit(Game.state).n, 0, "내도 아무 일 없음")
	ok(not Game.state.has("survey"), "내기를 불러도 열쇠가 생기지 않음")
	# 1.0 웹 판에서 내보낸 저장(조사 기록 없음)
	var text := FileAccess.get_file_as_string("res://tests/fixtures/core/web_save.json")
	ok(Game.store.import_text(text), "웹 판 저장이 읽힘")
	eq(Survey.pending(Game.state), 0, "빈 수첩")
	_note(1)
	ok(Game.store.import_text(Game.store.export_text()), "기록이 든 저장도 읽힘")
	eq(Survey.pending(Game.state), 1, "기록이 남음")
	Game.new_game("", "")
	return true
