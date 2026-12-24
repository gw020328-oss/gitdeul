extends TestCase
## 첫 아침의 장 다섯(GD-46): 장 진행(n/5)과 장 제목, 안내 종이의 자리(왼쪽 위, 두 줄 이하), 건너뛰기 두 번,
## 첫 아침 동안 소식을 숨김, 예보 장의 걸음, 정리 한 장, 옛 저장(장이 없던 꼴과 1.0 판)이 열리는지.

var main: Node
var ui: GameUi
var tut: UiTutorial:
	get:
		return ui.tutorial


func _boot(kind: String) -> void:
	UiLayout.override_kind = kind
	main = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	ui = tree.get_first_node_in_group("game_ui")
	ui.intro.start_new("지킴이", "깃들 보호구역")
	await frames(2)


func _end() -> void:
	UiLayout.override_kind = ""
	Game.sim.paused = false
	Game.sim.clock_max = -1.0
	main.queue_free()
	await frames(2)


## 안내 종이가 왼쪽 위(위 띠 아래)에 있고 말이 두 줄을 넘지 않음
func _card_ok(where: String) -> void:
	await frames(2)
	ok(tut.visible, where + ": 안내가 보임")
	var r := tut.get_global_rect()
	var vp := tree.root.get_visible_rect().size
	ok(r.position.x < vp.x * 0.25 and r.position.y < vp.y * 0.4, where + ": 왼쪽 위 " + str(r))
	ok(r.end.x <= vp.x * 0.55, where + ": 화면 반을 넘지 않음")
	ok(tut.line.get_line_count() <= 2, where + ": 두 줄 이하(%d줄) %s" % [tut.line.get_line_count(), tut.said()])


## 기호 카드는 test_기호_표와 test_ui_first_path 가 봄. 여기서는 장의 흐름만
func _learned_all() -> void:
	for g in UiTutorialWords.GLYPHS:
		Game.state.tut.g[str(g.key)] = 1


func test_장_다섯() -> bool:
	await _boot(UiLayout.PHONE)
	_learned_all()
	tut.frame(0.1)
	await frames(1)
	eq(tut.chapter(), 1, "첫 장")
	eq(tut.step_word(), "걷기와 둘러보기", "첫 장의 제목")
	ok(tut.steps_box.get_node_or_null("Pips/Ch1_now") != null, "지금 장 표시")
	eq((tut.steps_box.get_node("Count") as Label).text, "1/5", "장 진행")
	ok(tut.band.visible and tut.band_lbl.text.contains("걷기와 둘러보기"), "장 제목 띠")
	ok(not ui.news.visible, "첫 아침 동안 소식을 숨김")
	await _card_ok("1장")
	tut._set_step(2)
	tut.frame(0.1)
	var mk: Node3D = tut._mark
	ok(mk != null and mk.is_inside_tree() and mk.visible, "쇠기러기 논에 땅 위의 고리")
	if mk != null:
		var g: Vector2 = tut._goose_spot()
		ok(Vector2(mk.global_position.x, mk.global_position.z).distance_to(tut._mark_spot()) < 0.1, "고리가 정한 자리")
		near(tut._mark_spot().distance_to(g), UiTutorial.MARK_AWAY, 0.1, "고리가 쇠기러기 칸의 앞쪽")
	tut._set_step(3)
	tut.frame(0.1)
	await frames(1)
	eq(tut.step_word(), "이웃 만나기", "둘째 장")
	ok(tut.steps_box.get_node_or_null("Pips/Ch1_done") != null, "앞 장은 한 것으로")
	tut._set_step(5)
	tut.frame(0.1)
	ok(tut.said().contains("도감"), "도감을 열어 보라는 안내: " + tut.said())
	ok(tut.coach.target != null and str(tut.coach.target.name) == "Screen_dex", "도감 단추에 고리")
	tut.frame(25.0)
	eq(int(Game.state.tut.step), 5, "도감을 열기 전에는 넘어가지 않음")
	ui.open_screen("dex")
	await frames(1)
	tut.frame(0.1)
	ui.dex.close()
	await frames(1)
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 6, "도감을 열었다 닫으면 가꾸기로")
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	tut.frame(0.1)
	eq(tut.chapter(), 3, "가꾸기 장")
	eq(tut.step_word(), "가꾸기", "가꾸기 장의 제목")
	# 칸 둘과 볏짚을 마치면 예보 장
	Game.state.tut.t0 = float(Game.state.get("tally", {}).get("tiles", 0)) - 2.0
	Game.state.tut.straw = "left"
	tut.frame(0.1)
	eq(tut.chapter(), 4, "예보 장")
	eq(int(Game.state.tut.fc), 0, "예보 장의 첫 걸음")
	ui.ai._set_open(false)
	await frames(1)
	tut.frame(0.1)
	ok(tut.said().contains("예보"), "예보를 열라는 안내: " + tut.said())
	ok(tut.coach.target == ui.ai.tab, "예보 단추에 고리")
	await _card_ok("4장 예보 열기")
	ui.ai._set_open(true)
	await frames(1)
	tut.frame(0.1)
	ok(tut.said().contains("두루미"), "두루미를 고르라는 안내: " + tut.said())
	ui.ai._pick("wfgoose")
	tut.frame(0.1)
	eq(int(Game.state.tut.fc), 0, "다른 이웃을 고르면 그대로")
	ui.ai._pick("wfgoose")
	ui.ai._pick("crane")
	await frames(1)
	tut.frame(0.1)
	eq(int(Game.state.tut.fc), 1, "두루미를 고름")
	ok(tut.said().contains("관찰 기록") and tut.said().contains("연구"), "관찰 기록과 연구: " + tut.said())
	await _card_ok("4장 근거")
	ok(tut.coach.target != null and str(tut.coach.target.name) == "Basis", "근거 보기에 고리")
	(tut.coach.target as Button).pressed.emit()
	await frames(1)
	ok(ui.ai.basis.visible, "근거 창")
	tut.frame(0.1)
	ui.ai.basis.close()
	await frames(1)
	tut.frame(0.1)
	eq(int(Game.state.tut.fc), 2, "근거를 봄")
	ok(tut.act_btn.visible and tut.act_btn.text == "다음", "다음 단추")
	await _card_ok("4장 근거 읽기")
	tut.act_btn.pressed.emit()
	tut.frame(0.1)
	ok(tut.said().contains("귀띔"), "귀띔 읽기: " + tut.said())
	tut.act_btn.pressed.emit()
	eq(int(Game.state.tut.step), 7, "하루 마치기")
	tut.frame(0.1)
	eq(tut.step_word(), "하루 마치기", "다섯째 장")
	ok(tut.coach.target == ui.top.sleep_btn, "잠자리 단추에 고리")
	# 둘째 아침: 세 단계를 말하고 정리 한 장
	Game.state.tut.step = 8
	tut.t = 0.0
	tut.frame(0.1)
	ok(tut.said().contains("들름") and tut.said().contains("머묾") and tut.said().contains("깃듦"), "세 단계: " + tut.said())
	await _card_ok("5장 둘째 아침")
	tut.frame(30.0)
	ok(tut.active(), "시간이 지나도 저절로 끝나지 않음")
	tut.act_btn.pressed.emit()
	await frames(2)
	ok(tut.recap.visible, "정리 한 장")
	tut.frame(0.1)
	ok(tut.coach.target == null, "정리 위에 고리를 겹치지 않음")
	eq(tut.recap.title_lbl.text, UiTutorialRecap.TITLE, "정리의 제목")
	eq(tut.recap.find_children("Learned?", "", true, false).size(), 3, "배운 것 셋")
	ok(tut.recap.find_child("Next", true, false) != null, "다음에 해 볼 것 하나")
	(tut.recap.find_child("Done", true, false) as Button).pressed.emit()
	await frames(1)
	ok(Num.truthy(Game.state.tut.done), "정리를 닫으면 끝")
	ok(not tut.recap.visible, "정리가 닫힘")
	tut.frame(0.1)
	await frames(1)
	ok(not tut.steps_box.visible, "첫 아침이 끝나면 장 표시도 없음")
	ui.refresh()
	ok(ui.news.visible, "끝나면 소식이 돌아옴")
	await _end()
	return true


func test_건너뛰기는_두_번() -> bool:
	await _boot(UiLayout.PC)
	tut.frame(0.1)
	await _card_ok("PC 1장")
	tut.skip_btn.pressed.emit()
	ok(tut.active(), "한 번 누르면 아직")
	eq(tut.skip_btn.text, UiTutorial.SKIP_AGAIN, "한 번 더 누르라는 말")
	tut.frame(3.5)
	eq(tut.skip_btn.text, UiTutorial.SKIP, "잠시 뒤 되돌아옴")
	tut.skip_btn.pressed.emit()
	tut.skip_btn.pressed.emit()
	ok(not tut.active(), "두 번 누르면 건너뜀")
	# 이미 바라봐 적었으면 다가가기 차례가 바로 넘어감
	tut.start(false)
	tut._set_step(3)
	tut.watched = true
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 5, "이미 본 이웃은 다가가기와 바라보기를 다시 말하지 않음")
	tut.finish(true)
	await _end()
	return true


## 장이 없던 꼴의 저장(fc, dex 가 없음)이 그 차례부터 이어지고, 1.0 판의 저장(tut 가 없음)은 다시 시키지 않음
func test_옛_저장() -> bool:
	await _boot(UiLayout.PC)
	var d = Num.parse_json(Game.store.to_text(), true)
	d.tut = {"done": false, "step": 6, "day0": d.day, "year0": d.year, "t0": float(d.get("tally", {}).get("tiles", 0)) - 2.0, "straw": "left", "ai": false}
	Game.store.S = Game.store.patch(d)
	tut.resume()
	Game.set_mode(Game.MODE_TEND)
	await frames(2)
	tut.frame(0.1)
	ok(tut.active(), "옛 꼴의 첫 아침이 이어짐")
	eq(tut.chapter(), 4, "칸 둘과 볏짚을 마친 저장은 예보 장부터")
	ok(tut.said().contains("예보") or tut.said().contains("두루미"), "예보 장의 말: " + tut.said())
	var d2 = Num.parse_json(Game.store.to_text(), true)
	d2.tut = {"done": false, "step": 4, "day0": d2.day, "year0": d2.year, "t0": 0.0, "straw": "", "ai": false}
	Game.store.S = Game.store.patch(d2)
	tut.resume()
	eq(tut.chapter(), 2, "바라보기 차례의 저장은 이웃 만나기 장부터")
	var old = Num.parse_json(Game.store.to_text(), true)
	old.erase("tut")
	old.started = true
	Game.store.S = Game.store.patch(old)
	ok(Num.truthy(Game.state.tut.done), "1.0 판의 저장은 첫 아침을 마친 것으로")
	ok(not tut.active(), "다시 시키지 않음")
	await _end()
	return true


## 말과 기호의 표(words.gd): 장마다 기호가 있고, 열쇠가 겹치지 않고, 안내 종이에서 모든 말이 두 줄 안(폰과 PC)
func test_기호_표() -> bool:
	var keys := {}
	var chs := {}
	for g in UiTutorialWords.GLYPHS:
		ok(not keys.has(g.key), "기호 열쇠가 하나뿐: " + str(g.key))
		keys[g.key] = true
		chs[int(g.ch)] = true
		ok((g.say as Array).size() >= 1 and str(g.say[0]) != "", "기호의 말: " + str(g.key))
		for nm in g.show:
			if not (str(nm) == "meter" or str(nm).begins_with("stage")):
				ok(ResourceLoader.exists("res://ui/theme/icons/" + str(nm) + ".svg"), "기호 그림이 있음: " + str(nm))
	for c in range(1, 6):
		ok(chs.has(c), "%d장에서 배우는 기호가 있음" % c)
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		await _boot(kind)
		var texts := []
		for g in UiTutorialWords.GLYPHS:
			for t in g.say:
				texts.append([str(t), g.show, UiTutorial.BTN_NEXT])
		var args := tut._args()
		args.way = "오른쪽"
		args.n = "1"
		for k in UiTutorialWords.LINES:
			for t in UiTutorialWords.LINES[k]:
				if str(t) != "":
					texts.append([str(t).format(args), UiTutorialWords.LINE_ICONS.get(k, []), UiTutorial.BTN_NEXT])
		for e in texts:
			tut.say(str(e[0]), str(e[2]), Callable(), false, false, e[1])
			await frames(2)
			ok(tut.line.get_line_count() <= 2, kind + ": 두 줄 이하(%d줄) %s" % [tut.line.get_line_count(), e[0]])
		await _end()
	return true


## 논에 다 가기 전에 멀리서 쇠기러기를 바라봐 적으면 걷기 차례에 머물지 않고 도감으로(마지막 점검)
func test_가기_전에_적으면_다음으로() -> bool:
	await _boot(UiLayout.PHONE)
	_learned_all()
	tut._set_step(2)
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 2, "아직 걷기 차례")
	Game.sim.record("kestrel")
	await frames(1)
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 2, "다른 이웃을 적으면 그대로")
	Game.sim.record(UiTutorial.SP)
	await frames(1)
	tut.frame(0.1)
	eq(int(Game.state.tut.step), 5, "쇠기러기를 적으면 도감 차례로")
	tut.frame(0.1)
	ok(tut.said().contains("도감"), "도감을 열어 보라는 말: " + tut.said())
	await _end()
	return true


## 논(고리)이 보는 쪽에 없으면 방향을 처음부터 말하고, 그쪽을 보면 짧은 말로 바뀜(마지막 점검)
func test_논이_옆이면_방향을_처음부터_말함() -> bool:
	await _boot(UiLayout.PHONE)
	_learned_all()
	tut._set_step(2)
	var w = ui.walk_node()
	var v: Vector2 = tut._mark_spot() - w.pos
	var to := atan2(-v.x, -v.y)
	for row: Array in [[1.3, "오른쪽"], [-1.3, "왼쪽"], [PI, "뒤쪽"]]:
		w.yaw = to + float(row[0])
		tut.frame(0.1)
		ok(tut.t < 16.0 and tut.said().contains(str(row[1])), "처음부터 %s: %s" % [row[1], tut.said()])
		await _card_ok("방향 " + str(row[1]))
	w.yaw = to
	tut.frame(0.1)
	ok(not tut.said().contains("쪽"), "보고 있으면 방향을 말하지 않음: " + tut.said())
	await _end()
	return true
