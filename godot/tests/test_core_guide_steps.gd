extends TestCase
## 길잡이를 쓰는 값, 발자국의 규칙(core/guide_steps.gd, GD-46): 처음 하나, 하루 하나, 셋까지, 쓰기, 그날은 다시 안 씀, 옛 저장


func _submit() -> Dictionary:
	Survey.add(Game.state, {"sp": "crane", "what": "footprint", "type": "passed"}, "field")
	return Survey.submit(Game.state).step


func test_값은_설정에서() -> bool:
	var c := GuideSteps.cfg()
	eq([float(c.start), float(c.perDay), float(c.max), float(c.cost)], [1.0, 1.0, 3.0, 1.0], "처음 1, 하루 1, 셋까지, 한 번에 1")
	return true


func test_얻기() -> bool:
	Game.new_game("", "")
	ok(not Game.state.has("guide"), "새 판의 저장에 열쇠가 없음")
	eq(GuideSteps.count(Game.state), 1, "처음 하나")
	eq(_submit(), {"got": 1, "n": 2, "full": false}, "기록을 내면 하나")
	eq(int(_submit().got), 0, "같은 날에는 하나뿐")
	eq(GuideSteps.count(Game.state), 2, "그대로 둘")
	Game.state.day = 2
	eq(_submit(), {"got": 1, "n": 3, "full": true}, "다음 날 하나 더, 가득")
	Game.state.day = 3
	eq(_submit(), {"got": 0, "n": 3, "full": true}, "셋까지")
	# 가득 차 못 얻은 날에 하나를 쓰고 또 내면 얻음
	ok(GuideSteps.open(Game.state, "crane"), "하나 씀")
	eq(int(_submit().got), 1, "빈자리가 나면 얻음")
	# 여러 날 모은 기록을 한 번에 내도 하나
	GuideSteps.open(Game.state, "stork")
	GuideSteps.open(Game.state, "swan")
	Game.state.day = 6
	for i in 4:
		Survey.add(Game.state, {"sp": "crane", "what": "footprint", "type": "passed"}, "field")
	eq(int(Survey.submit(Game.state).step.got), 1, "넉 장을 한 번에 내도 하나")
	Game.new_game("", "")
	ok(not Survey.submit(Game.state).has("step"), "낼 기록이 없으면 없음")
	eq(GuideSteps.count(Game.state), 1, "그대로")
	return true


func test_쓰기() -> bool:
	Game.new_game("", "")
	ok(GuideSteps.open(Game.state, "crane"), "두루미")
	eq(GuideSteps.count(Game.state), 0, "하나 줄어듦")
	ok(GuideSteps.open(Game.state, "crane"), "그날 다시 열어도 됨")
	eq(GuideSteps.count(Game.state), 0, "또 쓰지 않음")
	var before: Dictionary = Game.state.guide.duplicate(true)
	ok(not GuideSteps.open(Game.state, "stork"), "다른 이웃은 모자라 못 엶")
	eq(Game.state.guide, before, "못 열면 바꾸지 않음")
	GuideSteps.finish(Game.state, "crane")
	ok(not GuideSteps.can_open(Game.state, "crane"), "다 칠한 뒤에는 새로 써야 함")
	Game.new_game("", "")
	GuideSteps.open(Game.state, "crane")
	Game.state.day = 2
	ok(not GuideSteps.opened(Game.state, "crane"), "날이 바뀌면 끝")
	Game.new_game("", "")
	return true


func test_저장() -> bool:
	# 1.0 웹 판, 그리고 기록을 여러 장 낸 1.1 저장: 시작값 하나만
	ok(Game.store.import_text(FileAccess.get_file_as_string("res://tests/fixtures/core/web_save.json")), "옛 저장이 읽힘")
	eq(GuideSteps.count(Game.state), 1, "시작값")
	ok(not Game.state.has("guide"), "읽기만 해서는 열쇠가 생기지 않음")
	Game.new_game("", "")
	Game.state.survey = {"notes": [], "sent": 30, "paidAll": 25}
	ok(Game.store.import_text(Game.store.export_text()), "기록 서른 장을 낸 저장")
	eq(GuideSteps.count(Game.state), 1, "지난 기록은 소급하지 않음")
	# 쓴 뒤 껐다 켜도 그날은 이어짐
	GuideSteps.open(Game.state, "crane")
	ok(Game.store.import_text(Game.store.export_text()), "다시 읽힘")
	eq(GuideSteps.count(Game.state), 0, "쓴 것이 남음")
	ok(GuideSteps.opened(Game.state, "crane"), "연 것도 남음")
	Game.new_game("", "")
	return true
