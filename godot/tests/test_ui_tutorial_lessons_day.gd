extends LessonCase
## 해 보기의 집과 하루 갈래, 함께 지키는 것(한 번에 하나, 틈, 목록, 옛 저장)(바탕은 lesson_case.gd)

func _room() -> RoomRoot:
	var r := main.get_node("Room") as RoomRoot
	r.fade_sec = 0.0
	return r


func _at_door() -> void:
	var d := RoomRules.door_spot(Game.state)
	w.pos = Vector2(d.x, d.z)
	w.yaw = float(d.yaw)
	await frames(2)


func test_집() -> bool:
	await _boot()
	_only("home")
	var room := _room()
	_go(1.0)
	eq(L.now(), "", "문 앞이 아니면 안 뜸")
	var told := []
	var on := func(msg: String, _s: String, _ms: int) -> void: told.append(msg)
	Bus.toast.connect(on)
	L.gap = 0.0
	await _at_door()
	ok(room.near, "문 앞")
	ok(not ("집 문 앞이에요" in told), "해 보기가 짚어 주므로 같은 말의 알림은 안 뜸")
	Bus.toast.disconnect(on)
	_go(1.0)
	eq(_said(), _line("home", "enter"), "문 앞에 서면 뜸")
	eq(ui.tutorial.coach.target, room.hud.door_btn, "들어가기 단추를 가리킴")
	await _putting_off("home")
	w.pos += Vector2(8, 8)
	await frames(2)
	_go(0.1)
	eq(_said(), _line("home", "door"), "문에서 멀어지면 고리로 이끎")
	await _at_door()
	ok(room.enter(), "들어감")
	await frames(2)
	ui.tutorial.set_process(false)
	_go(0.1)
	eq(_said(), _line("home", "write"), "방 안에서도 안내가 보임")
	eq(ui.tutorial.coach.target, room.hud.tags.rest, "일지 꼬리표를 가리킴")
	room.act("rest")
	_go(0.1)
	Journal.write(Game.state)
	room.journal_sheet.close()
	_go(0.1)
	# GD-46: 쓴 뒤 저절로 쉬지 않고 "쉬기"를 눌러야 쉼. 닫기만 했으면 쉬는 걸음을 건너뜀
	eq(_said(), _line("home", "bed"), "쓰고 닫기만 하면 잠자리의 말")
	ok(room.rest(), "쉼")
	_go(0.1)
	eq(_said(), _line("home", "rest"), "쉬는 동안의 말")
	eq(ui.tutorial.coach.target, room.hud.stand_btn, "일어나기를 가리킴")
	room.stop_rest()
	_go(1.0)
	eq(_said(), _line("home", "bed"), "일어나면 잠자리")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("home")
	room.exit_now(false)
	# 오늘 이미 썼으면 지난 쪽을 보는 말
	await _from_list("home", true)
	await _at_door()
	room.enter()
	await frames(2)
	_go(0.1)
	eq(_said(), _line("home", "read"), "오늘 쓴 뒤 다시 하면")
	room.act("rest")
	_go(0.1)
	room.journal_sheet.close()
	_go(0.1)
	eq(_said(), _line("home", "bed"), "펴 보면 넘어감(쉬지 않았으니 잠자리로)")
	room.exit_now(false)
	await _end()
	return true


func test_사진_벽() -> bool:
	await _boot()
	_only("wall")
	var room := _room()
	RoomPhotos.set_source(RoomPhotos.fake(0))
	room.enter_now()
	await frames(2)
	ui.tutorial.set_process(false)
	_go(1.0)
	eq(L.now(), "", "오늘 찍은 사진이 없으면 안 뜸")
	eq(L.cannot("wall"), UiTutorialWords.LESSONS.wall.cannot, "까닭 한 줄")
	RoomPhotos.set_source(RoomPhotos.fake(3))
	_go(1.0)
	eq(_said(), _line("wall", "hang"), "사진이 있으면 뜸")
	eq(ui.tutorial.coach.target, room.hud.tags.wall, "사진 벽을 가리킴")
	await _putting_off("wall")
	ok(room.hang(RoomPhotos.today(tree)[0]), "검")
	_go(0.1)
	_finished("wall")
	room.exit_now(false)
	await _end()
	return true


func test_소식() -> bool:
	await _boot()
	_only("news")
	Game.state.today.news = [{"id": "x", "text": "볏짚을 남겨 보세요."}]
	_go(1.0)
	eq(L.now(), "", "첫날에는 안 뜸")
	Game.state.day = 2
	ui.refresh()
	_go(1.0)
	eq(_said(), _line("news", "open"), "둘째 날 소식이 있으면 뜸")
	eq(ui.tutorial.coach.target, ui.news.head_btn, "소식 단추를 가리킴")
	await _putting_off("news")
	ui.news.head_btn.pressed.emit()
	_go(0.1)
	eq(_said(), _line("news", "read"), "펴면 읽는 법")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("news")
	await _end()
	return true


func test_지도() -> bool:
	await _boot()
	_only("map")
	Game.release = Release.all_open()
	ui.relayout()
	ui.tutorial.set_process(false)
	Game.state.day = 2
	_go(1.0)
	eq(L.now(), "", "둘째 날에는 안 뜸")
	Game.state.day = 3
	_go(1.0)
	eq(_said(), _line("map", "open"), "셋째 날에 뜸")
	await _putting_off("map")
	ui.open_map()
	_go(0.1)
	ui.map.close()
	_go(0.1)
	eq(_said(), _line("map", "read"), "닫으면 다음 구역을 여는 법")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("map")
	await _end()
	Game.release = Release.load_file()
	return true


# ---------------------------------------------------------------- 함께 지키는 것

func test_한_번에_하나_틈_막지_않음() -> bool:
	await _boot()
	Game.state.money = 100
	var p := Vector2(w.pos.x / 2.7, w.pos.y / 2.7)
	_z().trash = [{"x": p.x + 2.0, "z": p.y}]
	_bird(8.0)
	Game.state.tut = {"done": false, "step": 1, "day0": 1, "year0": 1, "g": {}}
	_go(1.0)
	eq(L.now(), "", "첫 아침 동안에는 안 뜸")
	ok(L.cannot("photo") == UiTutorialWords.LESSON_FIRST, "첫 아침 동안 목록은 까닭 한 줄")
	L._put("done", "hide")   # 처음 서는 자리가 탐조대 곁이라 이것이 앞섬
	ui.tutorial.finish(true)
	ok(not L.chapter_done(1) and not L.chapter_done(5), "건너뛴 장은 안 해 본 것")
	_go(50.0)
	eq(L.now(), "", "첫 아침 바로 뒤에는 숨을 돌림")
	_go(12.0)
	eq(L.now(), "trash", "1분 뒤, 건너뛴 사람에게도 뜸. 자리에 묶인 것이 먼저")
	await frames(1)
	ok(ui.map_available() == (GameUi.shown_zone_ids().size() > 1), "지도를 막지 않음")
	ui.refresh()
	ok(ui.news.visible, "소식을 막지 않음")
	eq(ui.tutorial.mouse_filter, Control.MOUSE_FILTER_STOP, "종이만 누름을 받음")
	var r := ui.tutorial.get_global_rect()
	ok(not r.intersects(ui.news.head_btn.get_global_rect()), "소식 단추를 덮지 않음")
	for nm in ["Sit", "Binoc", "Camera"]:
		ok(not r.intersects((ui.walkbar.buttons.find_child(nm, true, false) as Control).get_global_rect()), nm + " 단추를 덮지 않음")
	ui.tutorial.skip_btn.pressed.emit()
	_go(15.0)
	eq(L.now(), "", "미룬 뒤 20초는 쉼")
	_go(6.5)
	eq(L.now(), "photo", "그 뒤 다음 것")
	# 저절로 뜬 것은 다른 화면으로 가면 거둬지고 해 본 것도 미룬 것도 아님
	await _tend_mode()
	_go(0.2)
	eq(_said(), "", "다른 화면에서는 숨음")
	_go(11.0)
	ok(L.now() == "" and not L.later("photo") and not L.done("photo"), "거둠")
	await _from_list("photo", false)
	eq(_said(), str(UiTutorialWords.LESSON_GO.walk[1]), "목록에서 연 것은 화면부터 이끎")
	await _end()
	return true


func test_걸어서_자리를_옮기면_숨_돌리기가_끝남() -> bool:
	await _boot()
	_only("photo")
	Game.state.tut = {"done": false, "step": 8, "day0": 1, "year0": 1, "g": {}}
	ui.tutorial.finish(false)
	var p := w.pos
	w.pos = p + Vector2(20, 0)
	_bird(8.0)
	_go(8.0)
	eq(L.now(), "", "옮겼어도 10초는 쉼")
	w.pos = p + Vector2(5, 0)
	_bird(8.0)
	_go(10.0)
	eq(L.now(), "", "가까이에서 서성이면 쉼")
	w.pos = p + Vector2(20, 0)
	_bird(8.0)
	_go(1.5)
	eq(L.now(), "photo", "걸어서 자리를 옮기면 뜸")
	await _end()
	return true


func test_접은_띠는_한_번만_폄() -> bool:
	await _boot()
	_only("binoc")
	ui.set_bars_folded(true)
	_bird(15.0)
	_go(1.0)
	ok(not ui.bars_folded(), "걸음에 들 때 한 번 폄")
	ui.set_bars_folded(true)
	_go(0.5)
	ok(ui.bars_folded(), "다시 접으면 접힌 대로 둠")
	eq(ui.tutorial.coach.target, ui.walkbar.fold_btn, "펴기 단추를 가리킴")
	await _end()
	return true


func test_첫_아침_장_하나만_다시() -> bool:
	await _boot()
	ui.tutorial.start(true, 2)
	await frames(2)
	ui.tutorial.set_process(false)
	eq(ui.tutorial.chapter(), 2, "둘째 장부터")
	ui.tutorial._set_step(5)
	ok(ui.tutorial.active(), "장 안에서는 이어짐")
	ui.tutorial._set_step(6)
	ok(not ui.tutorial.active(), "그 장이 끝나면 끝남")
	ok(L.chapter_done(1) and L.chapter_done(5), "앞서 마친 장은 해 본 것 그대로")
	ui.tutorial.start(true, 4)
	await frames(2)
	eq(ui.tutorial.chapter(), 4, "넷째 장부터")
	ui.tutorial.finish(true)
	ui.tutorial.start(true, 5)
	await frames(2)
	eq(ui.tutorial.chapter(), 5, "다섯째 장부터")
	ok(Game.sim.can_sleep(), "해 질 녘")
	await _end()
	return true


## 1.0(tut 와 les 없음)과 1.1.0(tut.done, les 없음)의 저장: 그대로 열리고, 이미 한 것은 해 본 것
func test_옛_저장() -> bool:
	await _boot()
	for old in ["1.0", "1.1.0"]:
		_reopen(func(s):
			s.erase("les")
			s.day = 9
			s.money = 40
			s.tally = {"tiles": 20, "items": 2, "trash": 3}
			if old == "1.0":
				for k in ["tut", "house", "photo", "journal"]:
					s.erase(k))
		_go(0.6)
		ok(L.done("trash") and L.done("care"), old + ": 주운 것과 놓은 것은 해 본 것")
		ok(not L.tried("map") and not L.tried("photo") and not L.tried("wall"), old + ": 안 한 것은 안 해 본 것")
		ok(range(1, 6).all(func(i): return L.chapter_done(i)), old + ": 첫 아침 다섯 장은 해 본 것")
		ui.open_lessons()
		ok(ui.lesson_list.body.find_child("Row_map", true, false) != null, old + ": 목록이 열림")
		ui.lesson_list.close()
	ok(not Game.store.fresh().has("les"), "새 판에는 열쇠가 없음")
	await _end()
	return true


func test_표와_말이_맞음() -> bool:
	await _boot()
	for r in L._rows:
		ok(UiTutorialWords.LESSONS.has(r.key), str(r.key) + ": 말이 있음")
		for st in r.steps:
			if st.line is String:
				ok(UiTutorialWords.LESSONS[st.get("of", r.key)].lines.has(st.line), "%s: %s 줄" % [r.key, st.line])
			ok(st.has("ok") or st.has("btn"), str(r.key) + ": 끝나는 일이 있음")
		ok(r.steps.size() <= 5 and r.steps.filter(func(s): return not s.has("of")).size() <= 4, str(r.key) + ": 걸음은 많아야 넷")
		ok(ResourceLoader.exists("res://ui/theme/icons/%s.svg" % UiTutorialWords.LESSONS[r.key].icon), str(r.key) + ": 기호")
	eq(L.keys().size(), UiTutorialWords.LESSONS.size(), "표와 말의 수")
	var bad := RegEx.create_from_string("모델|예측|확률|임베딩|[→←↑↓]")
	for k in UiTutorialWords.LESSONS:
		var d: Dictionary = UiTutorialWords.LESSONS[k]
		var all: Array = [d.tell, d.cannot]
		for ln in d.lines.values():
			all.append_array(ln)
			if ln.size() > 1:
				ok(RegEx.create_from_string("[A-Z]").search(ln[1]) == null, "%s: 손가락 줄에 글쇠 없음" % k)
		for t in all:
			ok(bad.search(t) == null and t.count(".") <= 1, "%s: 쉬운 한 문장 %s" % [k, t])
	await _end()
	return true
