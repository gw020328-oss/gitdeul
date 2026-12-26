extends LessonCase
## 해 보기 2차(GD-46): 며칠 뒤에 열리는 것. 며칠 지난 판은 상태를 만들어서 봄(바탕은 lesson_case.gd)

const SP := "wfgoose"


## 이웃 하나가 낮에 와 있고, 앞선 날 rec 단계까지 적었고, 편안함이 comfort 인 판
func _stay(id: String, rec: int, comfort: float) -> void:
	Game.state.day = 5
	_z().here = {id: {"cell": "0,0"}}
	Game.state.met[id] = true
	Game.state.rec[id] = rec
	Game.state.comfort[id] = comfort
	Game.state.today.recToday = {}
	Game.state.today.watched = {}
	for i in rec:
		if not (Game.state.recInfo.get(id) is Array):
			Game.state.recInfo[id] = []
		Game.state.recInfo[id].append({"k": i + 1, "year": 1, "day": i + 1, "why": "", "land": ""})


func _hard_seen() -> void:
	Game.state.flags.careOpen = true


# ---------------------------------------------------------------- 걷기

func test_흔적() -> bool:
	await _boot()
	_only("trace")
	_go(1.0)
	eq(L.now(), "", "흔적이 없으면 안 뜸")
	eq(L.cannot("trace"), UiTutorialWords.LESSONS.trace.cannot, "까닭 한 줄")
	var p := w.pos + Vector2(6, 0)
	_z().traces = [{"sp": "crane", "type": "passed", "what": "footprint", "cell": "0,0", "x": p.x / 2.7, "z": p.y / 2.7, "found": false}]
	Bus.objects.emit()
	_go(1.0)
	eq(_said(), _line("trace", "go"), "가까이 가면 뜸")
	ok(ui.tutorial._mark.visible, "흔적에 고리")
	await _putting_off("trace")
	w.pos = p + Vector2(1, 0)
	w.survey.step(DT, true)
	_go(0.1)
	eq(_said(), _line("trace", "look"), "손이 닿으면 살피기")
	ok(w.survey.start(0), "살피기 시작")
	for i in 20:
		w.survey.step(DT, true)
	_go(0.1)
	eq(Survey.pending(Game.state), 1, "수첩에 하나")
	eq(_said(), _line("trace", "carry").format({"box": UiTutorialWords.BOX.hide}), "살피면 탐조대로")
	ok(ui.tutorial._mark.visible, "탐조대에 고리")
	# 하룻밤 지나 흔적이 없어져도 내는 걸음은 남음
	_z().traces = []
	_go(12.0)
	eq(_said(), _line("trace", "carry").format({"box": UiTutorialWords.BOX.hide}), "흔적이 사라져도 이어짐")
	w.hide = "hide"
	_go(0.1)
	eq(_said(), _line("trace", "send"), "탐조대 안이면 내기")
	await frames(2)
	eq(ui.tutorial.coach.target, ui.survey_hud.btn, "조사함 단추를 가리킴")
	ok(not w.survey.submit().is_empty(), "냄")
	_go(0.1)
	_finished("trace")
	await _end()
	return true


func test_지켜보기() -> bool:
	await _boot()
	_only("watch")
	_stay(SP, 1, 30.0)
	Game.state.today.watched = {SP: 1}
	_bird(6.0)
	_go(1.0)
	eq(L.now(), "", "오늘 적었거나 지켜본 이웃에는 안 뜸")
	eq(L.cannot("watch"), UiTutorialWords.LESSONS.watch.cannot, "까닭 한 줄")
	Game.state.today.watched = {}
	Game.state.rec[SP] = 0
	_go(1.0)
	eq(L.now(), "", "안 적은 이웃에는 안 뜸")
	Game.state.rec[SP] = 1
	_go(1.0)
	eq(_said(), "'쌍안경'을 눌러 전에 적은 쇠기러기를 다시 봐요.", "전에 적은 이웃이 가까우면 뜸")
	eq(ui.tutorial.coach.target, ui.walkbar.buttons.find_child("Binoc", true, false), "쌍안경을 가리킴")
	await _putting_off("watch")
	Game.state.today.watched = {SP: 1}
	_go(0.1)
	eq(_said(), "'쌍안경'을 눌러 전에 적은 이웃을 다시 봐요.", "그 이웃이 없어져도 말이 비지 않음")
	Game.state.today.watched = {}
	w.look_mode = "watch"
	_go(0.1)
	eq(_said(), _line("watch", "calm"), "바라보면 다음 걸음")
	# 바라보는 이웃의 이름 카드(차오르는 막대)가 종이에 덮이지 않음. 이웃의 머리가 종이 밑이어도
	await frames(2)
	var paper: Rect2 = ui.walkbar._lesson_rect()
	ok(paper.has_area(), "종이의 네모를 앎")
	var vp: Vector2 = ui.walkbar.get_viewport_rect().size
	for cs: Vector2 in [Vector2(160, 50), Vector2(230, 60)]:
		var spot: Vector2 = ui.walkbar.card_spot(w, cs, vp)
		ok(not Rect2(spot, cs).intersects(paper), "이름 카드가 종이를 비킴 %s %s" % [spot, paper])
	ui.tutorial.hide()
	ok(not ui.walkbar._lesson_rect().has_area(), "숨은 종이는 세지 않음")
	ui.tutorial.show()
	Game.sim.watched(SP)
	w.look_mode = "done"
	_go(0.1)
	_finished("watch")
	await _end()
	return true


# ---------------------------------------------------------------- 이웃과 도감

func test_머묾과_이야기() -> bool:
	await _boot()
	_only("stage")
	_stay(SP, 1, 30.0)
	_go(1.0)
	eq(L.now(), "", "들름뿐이면 안 뜸")
	eq(L.cannot("stage"), UiTutorialWords.LESSONS.stage.cannot, "까닭 한 줄")
	Game.state.comfort[SP] = 55.0
	_go(1.0)
	eq(_said(), "며칠째 머무는 쇠기러기를 바라보면 도감에 '머묾'이 적혀요.", "머물기 시작하면 뜸")
	await _putting_off("stage")
	Game.sim.record(SP)
	_go(0.1)
	eq(_said(), str(UiTutorialWords.LESSON_GO.dex[1]), "적으면 도감으로 이끎")
	eq(ui.tutorial.coach.target, ui.top.find_child("Screen_dex", true, false), "도감 단추를 가리킴")
	ui.dex.open_dex("crane")
	await frames(3)
	_go(0.1)
	eq(_said(), "왼쪽에서 쇠기러기를 골라요.", "다른 이웃을 골라 두었으면")
	(ui.dex.body.find_child("Sp_" + SP, true, false) as Button).pressed.emit()
	await frames(3)
	_go(0.1)
	await frames(3)
	_go(0.1)
	eq(_said(), _line("stage", "story"), "도감 위에서 말함")
	ok(ui.tutorial.get_index() > ui.dex.get_index(), "종이가 도감 앞에 있음")
	eq(ui.tutorial.coach.target, ui.dex.body.find_child("StoryButton", true, false), "실제 이야기를 가리킴(보이는 곳까지 굴림)")
	(ui.dex.body.find_child("StoryButton", true, false) as Button).pressed.emit()
	await frames(1)
	_go(0.1)
	ok(L.done("stage"), "펴면 끝남")
	ui.dex.close()
	_go(0.1)
	ok(ui.tutorial.get_index() < ui.dex.get_index(), "도감을 닫으면 종이가 제자리로")
	_finished("stage")
	await _end()
	return true


## 앞선 판에서 이미 머묾을 적은 사람: 도감의 이야기부터
func test_앞선_판에서_적은_머묾() -> bool:
	await _boot()
	_only("stage")
	_stay(SP, 2, 60.0)
	_go(1.0)
	eq(_said(), str(UiTutorialWords.LESSON_GO.dex[1]), "도감부터")
	await _end()
	return true


func test_이름_짓기() -> bool:
	await _boot()
	_only("name")
	_stay(SP, 2, 70.0)
	_go(1.0)
	eq(L.now(), "", "아직 깃들지 않았으면 안 뜸")
	eq(L.cannot("name"), UiTutorialWords.LESSONS.name.cannot, "까닭 한 줄")
	Game.state.comfort[SP] = 100.0
	_go(1.0)
	eq(_said(), "여기에 깃든 쇠기러기를 바라보면 이름을 지어 줄 수 있어요.", "깃들면 뜸")
	await _putting_off("name")
	Game.sim.record(SP)
	await frames(1)
	ok(ui.name_spot.visible, "이름 짓는 창이 저절로 뜸")
	_go(0.5)
	eq(L.now(), "name", "이름을 짓기 전에는 안 끝남")
	ui.name_spot._go()
	_go(0.1)
	_finished("name")
	await _end()
	return true


func test_이름을_지은_저장은_해_본_것() -> bool:
	await _boot()
	_only("name")
	Game.state.names[SP] = {"zone": "field", "cell": "0,0", "name": "첫째", "y": 1, "d": 3}
	_go(1.0)
	ok(L.done("name"), "해 본 것")
	await _end()
	return true


func test_초대_카드() -> bool:
	await _boot()
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		UiLayout.override_kind = kind
		Game._set_input_kind(Game.INPUT_TOUCH if kind == UiLayout.PHONE else Game.INPUT_PC)
		ui.relayout()
		ui.tutorial.set_process(false)
		L._les_w().erase("later")
		_only("invite")
		L.gap = 0.0
		_go(1.0)
		eq(L.now(), "", "%s: 도감을 열기 전에는 안 뜸" % kind)
		ui.dex.sel = ""
		ui.dex.open()
		await frames(2)
		_go(1.0)
		eq(_said(), _line("invite", "pick"), "%s: 도감을 열면 뜸" % kind)
		ok(ui.tutorial.get_index() > ui.dex.get_index(), "%s: 종이가 도감 앞에 있음" % kind)
		(ui.dex.body.find_child("Sp_crane", true, false) as Button).pressed.emit()
		await frames(3)
		_go(0.1)
		await frames(2)
		_go(0.1)
		eq(_said(), _line("invite", "hold", 1 if kind == UiLayout.PHONE else 0), "%s: 고르면 기호" % kind)
		var card := ui.dex.body.find_child("InviteCard", true, false) as UiInviteCard
		eq(ui.tutorial.coach.target, card, "%s: 카드를 가리킴" % kind)
		var r := ui.tutorial.get_global_rect()
		for c in [card, ui.dex.sheet.find_child("Close", true, false), ui.dex.body.find_child("List", true, false), ui.dex.body.find_child("Picture", true, false)]:
			ok(not r.intersects((c as Control).get_global_rect()), "%s: 종이가 %s 를 덮지 않음 %s %s" % [kind, c.name, r, (c as Control).get_global_rect()])
		if kind == UiLayout.PHONE:
			# 도감을 닫으면 거두고, 다시 열면 다시 뜸
			ui.dex.close()
			_go(0.2)
			eq(_said(), "", "닫으면 숨음")
			_go(12.0)
			ok(L.now() == "" and not L.later("invite"), "거둠")
			ui.dex.open()
			await frames(2)
			_go(11.0)
			eq(L.now(), "invite", "다시 열면 다시 뜸")
			card = ui.dex.body.find_child("InviteCard", true, false)
			card._held = card.find_child("Like_*", true, false)
			card._show_held()
		else:
			card._make_custom_tooltip("논: 낟알을 먹는다.")
		_go(0.1)
		ok(L.done("invite"), "%s: 까닭이 뜨면 끝남" % kind)
		ui.dex.close()
		_go(4.0)
	await _putting_off_dex()
	await _end()
	return true


## 도감에서 하는 해 보기도 나중에로 미루고, 목록에서 누르면 도감부터 이끎
func _putting_off_dex() -> void:
	_only("invite")
	L.gap = 0.0
	ui.dex.open()
	await frames(2)
	_go(1.0)
	eq(L.now(), "invite", "떴음")
	ui.tutorial.skip_btn.pressed.emit()
	ok(L.later("invite") and _said() == "", "나중에")
	ui.dex.close()
	await _from_list("invite", false)
	eq(_said(), str(UiTutorialWords.LESSON_GO.dex[0]), "목록에서 열면 도감부터")
	ui.settlement.open(true)
	_go(0.1)
	ok(ui.tutorial.get_index() < ui.settlement.get_index(), "다른 창 위에는 안 뜸")
	ui.settlement.close()


# ---------------------------------------------------------------- 가꾸기

func _until_plan() -> bool:
	for i in 1200:
		if ui.ai._plan.res != null:
			return true
		await frames(1)
	return false


func test_계획() -> bool:
	await _boot()
	_only("plan")
	Game.state.money = 60
	Game.state.guide = {"n": 0}
	await _tend_mode()
	ui.state.ai_open = false
	ui.refresh()
	_go(1.0)
	eq(L.now(), "", "예보가 닫혀 있으면 안 뜸")
	L._les().done.erase("hint")
	L._put("later", "hint")
	ui.ai._set_open(true)
	await frames(2)
	_go(1.0)
	eq(L.now(), "", "귀띔대로 바꾸기를 해 보기 전에는 안 뜸")
	L._put("done", "hint")
	ui.state.sel_sp = ""
	ui.refresh()
	_go(1.0)
	eq(L.now(), "plan", "예보를 열면 뜸")
	ok(_said().begins_with("예보에서 ") and _said().ends_with("골라요."), "이웃 고르기: " + _said())
	var id := L._plan_sp()
	await _putting_off("plan")
	ui.state.sel_sp = id
	ui.refresh()
	for i in 1200:
		if L._plan_part("PlanGo") != null:
			break
		await frames(1)
	_go(0.1)
	eq(_said(), _line("plan", "plan"), "고르면 길잡이 단추")
	eq(ui.tutorial.coach.target, L._plan_part("PlanGo"), "길잡이를 가리킴")
	var land := str(_z().tiles)
	(L._plan_part("PlanGo") as Button).pressed.emit()
	ok(await _until_plan(), "답이 옴")
	await frames(2)
	_go(0.1)
	eq(str(_z().tiles), land, "땅은 그대로")
	ok(ui.guide.visible, "길잡이의 카드가 뜸")
	eq(GuideSteps.count(Game.state), 0, "발자국이 없어도 처음 한 번은 엶")
	eq(L.now(), "", "길잡이가 시작하면 해 보기는 끝남")
	ok(L.done("plan"), "해 본 것으로 적힘")
	eq(_said(), "", "길잡이의 카드가 있으니 끝났다는 종이는 없음")
	# 길잡이가 짚는 동안에는 새 해 보기가 뜨지 않음(칠하면 되돌리기의 때가 됨)
	L._les().done.erase("undo")
	var st: PlanSteps = ui.ai._plan.steps
	tend._on_tap(tend.cell_screen_pos(st.open_slots()[0].cell))
	L.gap = 0.0
	_go(2.0)
	ok(tend.can_undo() and L.now() == "", "길잡이 동안에는 되돌리기 해 보기가 안 뜸")
	L._put("done", "undo")
	# 발자국이 없으면 다시 해 보기는 까닭 한 줄
	ui.ai.close_guide()
	Game.state.guide = {"n": 0}
	eq(L.cannot("plan"), UiPlanLook.NO_STEP, "다시 할 때는 발자국이 있어야 함")
	Game.state.guide = {"n": 2}
	# 다시 해 볼 때는 앞의 답이 아니라 새로 세운 것만 침
	await _from_list("plan", true)
	eq(_said(), _line("plan", "open"), "길잡이 뒤에는 예보가 접혀 있으니 열기부터")
	ui.ai._set_open(true)
	for i in 600:
		await frames(1)
		if L._plan_part("PlanGo") != null:
			break
	_go(0.1)
	eq(_said(), _line("plan", "plan"), "열면 단추부터 다시")
	Game.state.zone = "coast"
	eq(L.cannot("plan"), UiTutorialWords.LESSON_FIELD, "들녘이 아니면 까닭 한 줄")
	eq(L.cannot("guard"), UiTutorialWords.LESSON_FIELD, "푯말도")
	Game.state.zone = "field"
	await _end()
	return true


func test_계획_못_찾음() -> bool:
	await _boot()
	_only("plan")
	Game.state.money = 0
	await _tend_mode()
	L.begin("plan", true)
	L._les_w().k = 3
	L.ev.planned_ok = false
	_go(0.1)
	eq(_said(), _line("plan", "read_no"), "길이 없으면 다른 말")
	await _end()
	return true


func test_푯말과_가림막() -> bool:
	await _boot()
	_only("guard")
	Game.state.money = 50
	await _tend_mode()
	ui.state.tab = "tile"
	_go(1.0)
	eq(L.now(), "", "열리기 전에는 안 뜸")
	eq(L.cannot("guard"), UiTutorialWords.LESSONS.guard.cannot, "까닭 한 줄")
	_hard_seen()
	Game.state.money = 2
	_go(1.0)
	eq(L.now(), "", "돈이 모자라면 안 뜸")
	Game.state.money = 50
	ui.refresh()
	_go(1.0)
	eq(_said(), _line("guard", "tab"), "열리면 뜸")
	eq(ui.tutorial.coach.target, ui.tools.find_child("Tab_care", true, false), "돌봄을 가리킴")
	await _putting_off("guard")
	(ui.tools.find_child("Tab_care", true, false) as Button).pressed.emit()
	await frames(1)
	_go(0.1)
	eq(_said(), _line("guard", "pick"), "열면 고르기")
	tend.set_tool_dict({"t": "item", "id": "rest"})
	_go(0.1)
	eq(_said(), _line("guard", "pick"), "다른 것을 들면 그대로")
	tend.set_tool_dict({"t": "item", "id": "blind"})
	_go(0.1)
	eq(_said(), _line("guard", "blind"), "가림막을 들었을 때")
	tend.set_tool_dict({"t": "item", "id": "sign"})
	_go(0.1)
	eq(_said(), _line("guard", "sign"), "푯말을 들었을 때")
	_use({"t": "item", "id": "sign"}, ["paddy"])
	_go(0.1)
	eq(_said(), _line("guard", "comfort"), "놓으면 편안함을 보는 곳")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("guard")
	ok(not L._open_items().any(func(it): return str(it.id) in ["sign", "blind"]), "물꼬와 쉴 자리의 해 보기에는 안 섞임")
	await _end()
	return true


# ---------------------------------------------------------------- 손님

func test_손님() -> bool:
	await _boot()
	for take in [true, false]:
		_only("guest")
		Game.state.today.guest = {}
		_z().guest = null
		ui.refresh()
		L.gap = 0.0
		_go(1.0)
		eq(L.now(), "", "손님이 없으면 안 뜸")
		eq(L.cannot("guest"), UiTutorialWords.LESSONS.guest.cannot, "까닭 한 줄")
		_z().guest = {"state": "waiting"}
		ui.refresh()
		await frames(1)
		_go(1.0)
		eq(_said(), "받으면 돈이 8 늘고 이웃의 편안함이 10 깎이며, 돌려보내면 둘 다 그대로예요.", "손님이 오면 둘의 값을 알림")
		eq(ui.tutorial.coach.target, ui.news.guest, "어느 한 단추가 아니라 손님 종이를 가리킴")
		await frames(1)
		_go(0.1)
		ok(not ui.tutorial.get_global_rect().intersects(ui.news.guest.get_global_rect()), "손님 종이를 덮지 않음")
		if take:
			await _putting_off("guest")
			ui.refresh()
			await frames(1)
		var money := float(Game.state.money)
		(ui.news.guest.find_child("GuestTake" if take else "GuestSend", true, false) as Button).pressed.emit()
		_go(0.1)
		eq(float(Game.state.money) - money, 8.0 if take else 0.0, "말한 값대로")
		_finished("guest")
		L._les().erase("later")
	await _end()
	return true


## 손님을 두고 하룻밤이 지나면(손님이 떠남) 조용히 거두고, 다음 손님 때 다시 뜸
func test_손님이_떠나면_거둠() -> bool:
	await _boot()
	_only("guest")
	_z().guest = {"state": "waiting"}
	ui.refresh()
	await frames(1)
	_go(1.0)
	eq(L.now(), "guest", "떴음")
	_z().guest = null
	_go(11.0)
	ok(L.now() == "" and not L.done("guest") and not L.later("guest"), "거둠")
	await _end()
	return true


# ---------------------------------------------------------------- 목록

func test_목록에서_못_하는_줄은_까닭() -> bool:
	await _boot()
	Game.state.names = {}
	for k in ["trace", "watch", "stage", "name", "guard", "guest"]:
		ui.open_lessons()
		ui.lesson_list.sel = k
		ui.lesson_list.rebuild()
		var r := ui.lesson_list.body.find_child("Row_" + k, true, false)
		var why := r.find_child("Why", true, false) as Label
		ok(why != null and UiKit.plain(why.text).ends_with("해 볼 수 있어요."), k + ": 무엇이 있어야 하는지")
		ok(r.find_child("Go", true, false) == null, k + ": 단추 없음")
		ui.lesson_list.close()
	await _end()
	return true
