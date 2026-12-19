extends TestCase
## 흔적 살피기와 내기(modes/walk/walk_survey.gd, GD-46): 다가가기만으로는 안 찾아짐, 1.5초 살피면 찾아지고 수첩에 적힘,
## 걸으면 그만둠, 폐비닐은 다가가면 주움, 탐조대 밖에서는 못 냄, 내면 돈과 수첩이 맞음, 화면의 단추와 기록 카드.

const DT := 1.0 / 30.0


func _rig() -> WalkMode:
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.set_process(false)
	w.switch.finish()
	Game.sim.paused = true
	return w


func _done(w: WalkMode) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


func _run(w: WalkMode, sec: float) -> void:
	for i in int(round(sec / DT)):
		w.step(DT)


## 사람 옆 off(m) 자리에 흔적 하나만 놓음
func _one_trace(w: WalkMode, off: Vector2, what := "footprint") -> Dictionary:
	var Z: Dictionary = Game.state.z.field
	var p: Vector2 = w.pos + off
	Z.traces = [{"sp": "crane", "type": "passed", "what": what, "cell": WorldHex.at_k(p.x / Terrain.U, p.y / Terrain.U), "x": p.x / Terrain.U, "z": p.y / Terrain.U, "found": false}]
	Bus.objects.emit()
	return Z.traces[0]


func test_다가가기만으로는_안_찾아지고_살피면_찾아짐() -> bool:
	var w: WalkMode = await _rig()
	var t := _one_trace(w, Vector2(0.4, 0.0))
	_run(w, 2.0)
	ok(not Num.truthy(t.found), "바로 곁에 서 있어도 저절로 찾아지지 않음")
	eq(w.survey.near_i, 0, "손이 닿는 흔적으로 잡힘")
	eq(Survey.pending(Game.state), 0, "수첩 빈 것")
	w.survey.key()  # PC 의 G
	ok(w.survey.surveying(), "살피기 시작")
	_run(w, 1.0)
	ok(not Num.truthy(t.found), "1초에는 아직")
	ok(w.survey.k > 0.6 and w.survey.k < 0.7, "고리가 차는 중 %.2f" % w.survey.k)
	ok(w.sit_k > 0.5, "앉는 몸짓")
	_run(w, 0.55)
	ok(Num.truthy(t.found), "1.5초 뒤 찾아짐")
	ok(not w.survey.surveying(), "살피기 끝")
	eq(Survey.pending(Game.state), 1, "수첩에 하나")
	eq(Game.state.today.traces, ["crane"], "규칙의 흔적 기록(sim.find_trace)")
	eq(w.world.trace_marks.trace_count(), 0, "찾은 흔적은 땅에서 사라짐")
	var card = w.get_node("/root/Main/UI/Root").find_child("TraceCard", false, false)
	ok(card is UiTraceCard, "기록 카드가 뜸")
	_done(w)
	return true


func test_멀면_못_살피고_걸으면_그만둠() -> bool:
	var w: WalkMode = await _rig()
	var t := _one_trace(w, Vector2(5.0, 0.0))
	eq(w.survey.near_i, -1, "5m 는 손이 닿지 않음")
	w.step(DT)
	eq(w.survey.near_i, -1, "5m 는 손이 닿지 않음(장면 뒤)")
	ok(not w.survey.start(0), "멀면 시작하지 않음")
	_one_trace(w, Vector2(1.0, 0.0))
	w.step(DT)
	ok(w.survey.start(0), "1m 면 시작")
	_run(w, 0.5)
	Input.action_press("move_forward")
	_run(w, 0.3)
	Input.action_release("move_forward")
	ok(not w.survey.surveying(), "걸으면 그만둠")
	ok(not Num.truthy(Game.state.z.field.traces[0].found), "찾지 않음")
	eq(w.survey.k, 0.0, "고리가 비워짐")
	_done(w)
	return true


func test_폐비닐은_다가가면_주움() -> bool:
	var w: WalkMode = await _rig()
	var Z: Dictionary = Game.state.z.field
	ok(Z.trash.size() > 0, "폐비닐이 있음")
	var t: Dictionary = Z.trash[0]
	var tp := Vector2(float(t.x), float(t.z)) * Terrain.U
	var m0 := float(Game.state.money)
	w.pos = tp + Vector2(1.1, 0)
	w.step(DT)
	ok(Num.truthy(t.get("got")), "1.2m 안이면 주움")
	ok(float(Game.state.money) > m0, "돈")
	_done(w)
	return true


func test_탐조대에서_냄() -> bool:
	var w: WalkMode = await _rig()
	_one_trace(w, Vector2(0.5, 0.0))
	w.step(DT)
	w.survey.key()
	_run(w, 1.6)
	eq(Survey.pending(Game.state), 1, "기록 하나")
	ok(w.hide == "", "탐조대 밖")
	ok(not w.survey.can_submit(), "밖에서는 못 냄")
	ok(w.survey.submit().is_empty(), "밖에서 불러도 아무 일 없음")
	eq(Survey.pending(Game.state), 1, "그대로")
	var hs: Array[Vector2] = w.world.hide_spots()
	ok(hs.size() > 0, "들녘에 탐조대가 있음")
	w.pos = hs[0] + (-hs[0].normalized()) * 0.15
	w.step(DT)
	ok(w.hide != "", "탐조대 안")
	ok(w.survey.can_submit(), "낼 수 있음")
	var m0 := float(Game.state.money)
	var got := {}
	var cb := func(r): got.merge(r)
	w.survey.submitted.connect(cb)
	w.survey.key()  # 탐조대 안에서 G: 가까운 흔적이 없으면 냄
	eq(float(Game.state.money), m0 + 1.0, "돈 +1")
	eq(Survey.pending(Game.state), 0, "수첩이 빔")
	eq(Survey.sent(Game.state), 1, "낸 것 하나")
	eq(int(got.get("n", 0)), 1, "알림")
	ok(not w.survey.can_submit(), "낼 것이 없으면 단추 없음")
	_done(w)
	return true


func test_화면의_수첩과_단추() -> bool:
	var w: WalkMode = await _rig()
	var ui: GameUi = w.get_node("/root/Main/UI")
	Game._set_input_kind(Game.INPUT_TOUCH)
	ui.relayout()
	await frames(2)
	var hud: UiSurveyHud = ui.survey_hud
	ok(hud != null and hud.visible, "걷는 화면에 수첩")
	eq(hud.pips.full, 0, "빈 점")
	_one_trace(w, Vector2(0.6, 0.0))
	w.step(DT)
	await frames(1)
	ok(hud.btn.visible, "손가락이면 손이 닿는 흔적에 돋보기 단추")
	hud.btn.pressed.emit()
	ok(w.survey.surveying(), "단추로 살핌")
	_run(w, 1.6)
	await frames(1)
	eq(hud.pips.full, 1, "점 하나가 참")
	var hs: Array[Vector2] = w.world.hide_spots()
	w.pos = hs[0] + (-hs[0].normalized()) * 0.15
	w.step(DT)
	await frames(1)
	ok(hud.btn.visible and hud._btn_kind == "submit", "탐조대에서는 조사함 단추")
	hud.btn.pressed.emit()
	await frames(1)
	eq(hud.pips.full, 0, "내면 점이 빔")
	eq(int(hud.last_submit.get("n", 0)), 1, "낸 것을 보임")
	Game._set_input_kind(Game.INPUT_PC)
	_done(w)
	return true


func test_손가락으로_흔적을_누름() -> bool:
	var w: WalkMode = await _rig()
	var t := _one_trace(w, Vector2(0.0, -6.0))
	w.yaw = 0.0
	w.pitch = -0.3
	w.step(DT)
	var top: Vector3 = w.world.trace_marks.top_of(0)
	ok(top != Vector3.INF, "돋보기 자리")
	ok(not w.cam.is_position_behind(top), "카메라 앞")
	var sp := w.cam.unproject_position(top)
	ok(w.survey.tap(sp), "누름을 받음")
	ok(not w.survey.surveying() and w.survey.goal_i == 0 and w.routing(), "멀면 걸어감")
	for i in 300:
		w.step(DT)
		if w.survey.surveying() or Num.truthy(t.found):
			break
	ok(w.survey.surveying() or Num.truthy(t.found), "다가가면 살피기 시작(남은 거리 %.2f, 걷는 중 %s)" % [WalkSurvey.trace_xz(t).distance_to(w.pos), w.routing()])
	_done(w)
	return true
