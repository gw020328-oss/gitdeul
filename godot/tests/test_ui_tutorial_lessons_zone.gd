extends LessonCase
## 해 보기 3차(GD-46): 다른 구역에서 처음 마주치는 것(바탕은 lesson_case.gd). 앞의 해 보기가 세 구역에서도 되는지는 test_ui_tutorial_lessons_zones_all.gd


func _name(zid: String) -> String:
	return str(Game.content.zone(zid).name)


# ---------------------------------------------------------------- 건너가기

func test_다른_구역으로_가기() -> bool:
	await _boot()
	_only("travel")
	_go(1.0)
	eq(L.now(), "", "들녘만 열렸으면 안 뜸")
	eq(L.cannot("travel"), UiTutorialWords.LESSONS.travel.cannot, "까닭 한 줄")
	Game.state.z.stream.open = true
	_go(1.0)
	eq(_said(), str(UiTutorialWords.LESSON_GO.map[1]), "다음 구역이 열리면 뜸")
	eq(ui.tutorial.coach.target, ui.top.find_child("Screen_map", true, false), "지도 단추를 가리킴")
	await _putting_off("travel")
	ui.open_map()
	await frames(4)
	_go(0.1)
	eq(_said(), "옆으로 넘겨 봄 냇가를 찾아요.", "지도 위에서 말함")
	ok(ui.tutorial.get_index() > ui.map.get_index(), "종이가 지도 앞에 있음")
	eq(ui.tutorial.coach.target, ui.map.body.find_child("Next", true, false), "넘기는 단추를 가리킴")
	ui.map.pager.go_to(1)
	await frames(30)
	_go(0.1)
	eq(ui.map.current_zone(), "stream", "넘어감")
	eq(_said(), "'봄 냇가로 가기'를 눌러 건너가요.", "그 구역의 카드가 보이면 가기")
	var go := ui.map.body.find_child("Zone_stream", true, false).find_child("Go", true, false) as Button
	eq(go.text, "봄 냇가로 가기", "단추의 말과 같음")
	eq(ui.tutorial.coach.target, go, "가기 단추를 가리킴")
	await frames(2)
	_go(0.1)
	var r := ui.tutorial.get_global_rect()
	for c in [go, ui.map.sheet.find_child("Close", true, false), ui.map.body.find_child("Zone_stream", true, false).find_child("Name", true, false)]:
		ok(not r.intersects((c as Control).get_global_rect()), "종이가 %s 를 덮지 않음 %s %s" % [c.name, r, (c as Control).get_global_rect()])
	# 지도를 닫으면 다시 여는 말로
	ui.map.close()
	_go(0.1)
	eq(_said(), str(UiTutorialWords.LESSON_GO.map[1]), "닫으면 다시 열기")
	ui.open_map()
	await frames(4)
	(ui.map.body.find_child("Zone_stream", true, false).find_child("Go", true, false) as Button).pressed.emit()
	for i in 600:
		await frames(1)
		_go(0.1)
		if not ui.going():
			break
	eq(ui.zone_id(), "stream", "건너감")
	_go(0.1)
	_finished("travel")
	await _end()
	return true


func test_가_본_사람은_해_본_것() -> bool:
	await _boot()
	_only("travel")
	Game.state.z.stream.open = true
	Game.state.rec["pirami"] = 1
	_go(1.0)
	ok(L.done("travel"), "냇가의 이웃을 적은 저장")
	await _end()
	return true


# ---------------------------------------------------------------- 구역마다

## 구역의 돌봄 하나: 뜨고, 미루고, 놓으면 끝남
func _item(zid: String, id: String, on: String) -> void:
	await _boot()
	_only(id)
	Game.state.money = 50
	await _tend_mode()
	_go(1.0)
	eq(L.now(), "", id + ": 들녘에서는 안 뜸")
	eq(L.cannot(id), _name(zid) + "에 가면 해 볼 수 있어요.", id + ": 어디로 가면 되는지")
	await _zone_to(zid)
	await _tend_mode()
	Game.state.money = 3
	_go(1.0)
	eq(L.now(), "", id + ": 돈이 모자라면 안 뜸")
	Game.state.money = 50
	_go(1.0)
	eq(_said(), _line("guard", "tab"), id + ": 가꾸는 화면에 오면 뜸")
	eq(ui.tutorial.coach.target, ui.tools.find_child("Tab_care", true, false), id + ": 돌봄을 가리킴")
	ok(L.covers("care"), id + ": 돌봄의 알림을 겹쳐 띄우지 않음")
	await _putting_off(id)
	(ui.tools.find_child("Tab_care", true, false) as Button).pressed.emit()
	await frames(1)
	_go(0.1)
	eq(_said(), _line(id, "pick"), id + ": 고르기")
	var chip := ui.tools.find_child("Chip_" + id, true, false)
	ok(chip != null and _said().contains(str(Game.content.zone(zid).item[id].name)), id + ": 단추의 이름과 같음")
	eq(ui.tutorial.coach.target, chip, id + ": 그 단추를 가리킴")
	tend.set_tool_dict({"t": "item", "id": "rest"})
	_use({"t": "item", "id": "rest"}, [])
	_go(0.1)
	eq(L.now(), id, id + ": 다른 돌봄을 놓은 것은 세지 않음")
	tend.set_tool_dict({"t": "item", "id": id})
	_go(0.1)
	eq(_said(), _line(id, "place"), id + ": 놓기")
	_use({"t": "item", "id": id}, [on])
	_go(0.1)
	_finished(id)
	# 놓을 칸이 하나도 없으면
	for k in _z().tiles:
		if _z().tiles[k] in Game.content.zone(zid).item[id].placeOn:
			_z().tiles[k] = "__"
	ok(L.cannot(id).ends_with("칸이 있으면 해 볼 수 있어요."), id + ": 놓을 칸이 없을 때 " + L.cannot(id))
	await _end()


func test_물가_풀숲() -> bool:
	await _item("stream", "bankgrass", "bankwood")
	return true


func test_둥지_상자() -> bool:
	await _item("forest", "nestbox", "broadleaf")
	return true


func test_물길_트기() -> bool:
	await _item("coast", "channelopen", "channel")
	return true


## 구역의 보는 자리: 가까이나 보는 쪽에 있으면 뜨고, 그 자리에 서야 넘어감
func _cam(zid: String, key: String) -> void:
	await _boot()
	_only(key)
	eq(L.cannot(key), _name(zid) + "에 가면 해 볼 수 있어요.", key + ": 어디로 가면 되는지")
	await _zone_to(zid)
	var p := L._cam_at(key)
	ok(p != Vector2.INF, key + ": 자리가 있음")
	eq(w.world.hide_at(p.x, p.y), key, key + ": 그 자리의 이름")
	w.pos = p + Vector2(0, 16)
	w.yaw = PI
	_go(1.0)
	eq(L.now(), "", key + ": 멀고 등지고 있으면 안 뜸")
	w.yaw = 0.0
	_go(1.0)
	eq(_said(), _line(key, "go"), key + ": 보는 쪽에 있으면 뜸")
	ok(ui.tutorial._mark.visible and Vector2(ui.tutorial._mark.position.x, ui.tutorial._mark.position.z).distance_to(p) < 0.1, key + ": 그 자리에 고리")
	var wa: Dictionary = w.world.water_at(p.x, p.y)
	ok(float(wa.depth) <= 0.0 or ui.tutorial._mark.position.y > float(wa.level) + 0.3, key + ": 물이 덮어도 고리는 물낯 위")
	await _putting_off(key)
	w.pos = p
	w.hide = w.world.hide_at(p.x, p.y)
	_go(0.1)


func test_물속_카메라() -> bool:
	await _cam("stream", "water_cam")
	eq(_said(), _line("water_cam", "look"), "서면 무엇을 하는지")
	var cam: Node = w.world.find_child("StreamCam", true, false)
	await frames(3)
	ok(int(cam.open_i) >= 0, "창이 열림")
	var bar: Rect2 = ui.walkbar.buttons.get_global_rect()
	ok(not (cam._panel as Control).get_global_rect().intersects(bar), "창이 오른쪽 단추를 가리지 않음")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("water_cam")
	await _end()
	return true


func test_나무_위_관찰대() -> bool:
	await _cam("forest", "tree_hide")
	eq(_said(), _line("tree_hide", "raise"), "올라가면 쌍안경")
	eq(ui.tutorial.coach.target, ui.walkbar.buttons.find_child("Binoc", true, false), "쌍안경 단추를 가리킴")
	w.set_binoc(true)
	_go(0.1)
	_finished("tree_hide")
	await _end()
	return true


func test_갯벌_카메라() -> bool:
	await _cam("coast", "mud_cam")
	eq(_said(), _line("mud_cam", "look"), "서면 무엇이 보이는지")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("mud_cam")
	await _end()
	return true


func test_밀물에도_고리가_보임() -> bool:
	await _boot()
	await _zone_to("coast")
	var p: Vector2 = L._cam_at("mud_cam")
	w.world.zone.fixed_level = float(w.world.height_at(p.x, p.y)) / Terrain.U + 0.05
	ui.tutorial.show_mark_at(p)
	var wa: Dictionary = w.world.water_at(p.x, p.y)
	ok(float(wa.depth) > 0.0, "물이 덮음")
	ok(ui.tutorial._mark.position.y > float(wa.level) + 0.3, "고리는 물낯 위")
	ok((ui.tutorial._mark.material_override as Material).render_priority > 0, "비치는 물보다 나중에 그림")
	await _end()
	return true


func test_물때() -> bool:
	await _boot()
	_only("tide")
	eq(L.cannot("tide"), _name("coast") + "에 가면 해 볼 수 있어요.", "어디로 가면 되는지")
	await _zone_to("coast")
	ui.top.tick()
	_go(1.0)
	eq(_said(), "위의 '%s'을 눌러 지금 물때를 봐요." % ui.top.tide.text, "바닷가에 오면 뜸")
	ok(ui.top.tide.text in ["썰물", "밀물"], "위 띠의 글자 그대로")
	eq(ui.tutorial.coach.target, ui.top.tide, "물때를 가리킴")
	await _putting_off("tide")
	ui.top.tide.pressed.emit()
	_go(0.1)
	eq(_said(), _line("tide", "crab"), "누르면 게를 찾는 법")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("tide")
	# 안내 없이 눌러도 해 본 것. 화면 틀을 다시 지어도 이어짐
	L._les().done.erase("tide")
	ui.relayout()
	ui.tutorial.set_process(false)
	L.gap = 100.0
	_go(0.1)
	ui.top.tide.pressed.emit()
	ok(L.done("tide"), "스스로 누름")
	await _end()
	return true


## 하다가 다른 구역으로 가면, 굳은 걸음이 있어도 거두고 나중에 돌아오면 다시 뜸
func test_구역을_떠나면_거둠() -> bool:
	await _boot()
	_only("tide")
	await _zone_to("coast")
	ui.top.tick()
	_go(1.0)
	ui.top.tide.pressed.emit()
	_go(0.1)
	await _zone_to("field")
	L.gap = 0.0
	_go(11.0)
	ok(L.now() == "" and not L.done("tide") and not L.later("tide"), "거둠")
	await _zone_to("coast")
	ui.top.tick()
	_go(11.0)
	eq(L.now(), "tide", "돌아오면 다시 뜸")
	await _end()
	return true


# ---------------------------------------------------------------- 숨은 이웃, 때, 불청객

func _hidden(sp: String, at: Vector2) -> Dictionary:
	return {"sp": sp, "type": "hidden", "what": str(Game.content.sp[sp].traces[0]), "cell": "0,0", "x": at.x / 2.7, "z": at.y / 2.7, "found": false}


func test_숨은_이웃() -> bool:
	for pair in [["stream", "otter", "수달은 이제 해 질 녘과 밤에 모습을 보여요."], ["forest", "badger", "오소리는 이제 밤에 모습을 보여요."]]:
		await _boot()
		_only("hidden")
		eq(L.cannot("hidden"), UiTutorialWords.LESSONS.hidden.cannot, "까닭 한 줄")
		await _zone_to(pair[0])
		var sp: String = pair[1]
		_z().here[sp] = {"cell": "0,0"}
		Game.state.met[sp] = true
		var p: Vector2 = w.pos + Vector2(6, 0)
		_z().traces = [_hidden(sp, p)]
		_z().traces[0].type = "passed"
		_go(1.0)
		eq(L.now(), "", sp + ": 다녀간 흔적에는 안 뜸")
		_z().traces[0].type = "hidden"
		_go(1.0)
		eq(_said(), _line("hidden", "go"), sp + ": 숨은 이웃의 흔적이 있으면 뜸")
		ok(ui.tutorial._mark.visible, sp + ": 흔적에 고리")
		await _putting_off("hidden")
		w.pos = p + Vector2(1, 0)
		w.survey.step(DT, true)
		_go(0.1)
		eq(_said(), _line("hidden", "look"), sp + ": 손이 닿으면 살피기")
		ok(w.survey.start(0), sp + ": 살피기 시작")
		for i in 20:
			w.survey.step(DT, true)
		_go(0.1)
		eq(float(Game.state.rec.get(sp, 0)), 1.0, sp + ": 흔적으로 도감에 적힘(게임의 규칙 그대로)")
		eq(_said(), pair[2], sp + ": 언제 나오는지")
		_hit_btn(UiTutorialWords.BTN_GOT)
		_finished("hidden")
		await _end()
	return true


func test_때에_맞춰_찾기() -> bool:
	await _boot()
	_only("time")
	_go(1.0)
	eq(L.cannot("time"), UiTutorialWords.LESSONS.time.cannot, "들녘은 모두 낮에도 나와 까닭 한 줄")
	await _zone_to("forest")
	_z().here = {"badger": {"cell": "0,0"}}
	Game.state.met["badger"] = true
	Game.state.clock = Game.sim.phase_start("dusk") - 20.0
	_go(1.0)
	eq(L.now(), "", "흔적을 못 찾은 숨은 이웃은 말하지 않음")
	_z().here["flyingsquirrel"] = {"cell": "0,0"}
	Game.state.met["flyingsquirrel"] = true
	Game.state.clock = Game.sim.phase_start("day") + 1.0
	_go(1.0)
	eq(L.now(), "", "나올 때까지 많이 남았으면 안 뜸")
	Game.state.clock = Game.sim.phase_start("dusk") - 60.0
	_go(1.0)
	eq(_said(), "하늘다람쥐는 해 질 녘과 밤에 나오니, '기다리기'로 앉아 시간을 보내요.", "때가 가까우면 뜸")
	eq(ui.tutorial.coach.target, ui.walkbar.buttons.find_child("Sit", true, false), "기다리기 단추를 가리킴")
	await _putting_off("time")
	w.look_sp = "flyingsquirrel"
	_go(2.0)
	eq(L.now(), "time", "때가 되기 전에는 안 끝남")
	w.look_sp = ""
	Game.state.clock = Game.sim.phase_start("dusk") + 1.0
	_go(0.1)
	eq(_said(), "이제 나올 때가 됐으니 하늘다람쥐를 찾아 바라봐요.", "때가 되면 찾기")
	w.look_sp = "flyingsquirrel"
	_go(1.3)
	_finished("time")
	await _end()
	return true


## 기다리던 이웃이 떠나거나 밤이 지나면 굳은 걸음이 있어도 거둠
func test_기다리던_이웃이_떠나면_거둠() -> bool:
	await _boot()
	_only("time")
	await _zone_to("forest")
	_z().here = {"hare": {"cell": "0,0"}}
	Game.state.met["hare"] = true
	Game.state.clock = Game.sim.phase_start("dusk") - 20.0
	_go(1.0)
	Game.state.clock = Game.sim.phase_start("dusk") + 1.0
	_go(0.1)
	eq(L.now(), "time", "하는 중")
	_z().here = {}
	_go(11.0)
	ok(L.now() == "" and not L.done("time") and not L.later("time"), "거둠")
	await _end()
	return true


func test_불청객() -> bool:
	for pair in [["stream", "bass"], ["coast", "spartina"]]:
		for fix in [true, false]:
			await _boot()
			_only("intruder")
			await _zone_to(pair[0])
			Game.state.money = 50
			_go(1.0)
			eq(L.now(), "", "불청객이 없으면 안 뜸")
			eq(L.cannot("intruder"), UiTutorialWords.LESSONS.intruder.cannot, "까닭 한 줄")
			_z().intruder = {"id": pair[1], "days": 1}
			ui.refresh()
			await frames(1)
			_go(1.0)
			eq(_said(), "두면 날마다 이웃의 편안함이 6 깎이고 뽑는 값도 올라요. 빨리 뽑을수록 싸요." if pair[0] == "coast" else "두면 날마다 이웃의 편안함이 6 깎이고, 걷어 내면 더 깎이지 않아요.", "불청객이 오면 뜸")
			ok(UiKit.plain((ui.news.guest.find_child("IntruderWhy", true, false) as Label).text).length() > 0, "까닭 한 줄")
			eq(ui.tutorial.coach.target, ui.news.guest.find_child("IntruderFix", true, false), "걷어 내는 단추를 가리킴")
			await frames(1)
			_go(0.1)
			ok(not ui.tutorial.get_global_rect().intersects(ui.news.guest.get_global_rect()), "불청객 종이를 덮지 않음")
			if fix:
				await _putting_off("intruder")
				(ui.news.guest.find_child("IntruderFix", true, false) as Button).pressed.emit()
				_go(0.1)
				eq(_z().intruder, null, "걷어 냄")
			else:
				_hit_btn(UiTutorialWords.LESSON_SIDE)
				ok(_z().intruder is Dictionary, "그대로 둠")
			_finished("intruder")
			await _end()
	return true


# ---------------------------------------------------------------- 목록

func test_목록의_다른_구역() -> bool:
	await _boot()
	ui.open_lessons()
	ok(ui.lesson_list.body.find_child("Group_zone", true, false) != null, "네 구역 판에는 갈래가 있음")
	for k in L.keys():
		if not L.row(k).has("zone"):
			continue
		ui.lesson_list.sel = k
		ui.lesson_list.rebuild()
		var why := ui.lesson_list.body.find_child("Row_" + k, true, false).find_child("Why", true, false) as Label
		ok(why != null and UiKit.plain(why.text).contains(_name(str(L.row(k).zone))), k + ": 어디로 가면 되는지")
		ok(why != null and why.get_theme_color("font_color") != NotebookTheme.C.stamp, k + ": 붉은 글씨가 아님")
	ui.lesson_list.close()
	# 들녘만 담은 판에는 다른 구역의 줄이 하나도 없음
	Game.release = Release.load_file("res://tests/fixtures/core/release_first.json")
	Game.sim.release = Game.release
	ui.open_lessons()
	ok(ui.lesson_list.body.find_child("Group_zone", true, false) == null, "들녘만 담은 판에는 없음")
	ui.lesson_list.close()
	Game.release = Release.load_file()
	Game.sim.release = Game.release
	await _end()
	return true
