extends LessonCase
## 해 보기의 걷기와 가꾸기 갈래(바탕은 lesson_case.gd)

func test_폐비닐() -> bool:
	await _boot()
	_only("trash")
	var p := Vector2(w.pos.x / 2.7, w.pos.y / 2.7)
	_z().trash = [{"x": p.x + 20.0, "z": p.y}]
	_go(2.0)
	eq(L.now(), "", "멀면 안 뜸")
	_z().trash = [{"x": p.x + 2.0, "z": p.y}]
	_go(1.0)
	eq(_said(), _line("trash", "pick"), "가까이 가면 뜸")
	ok(is_instance_valid(ui.tutorial._mark) and ui.tutorial._mark.visible, "땅 위의 고리")
	await _putting_off("trash")
	_z().trash[0].got = 1
	Game.sim.tally("trash")
	_go(0.1)
	_finished("trash")
	ok(not ui.tutorial._mark.visible, "고리를 거둠")
	L.cannot("trash")
	eq(L.cannot("trash"), UiTutorialWords.LESSONS.trash.cannot, "폐비닐이 없으면 까닭 한 줄")
	await _end()
	return true


func test_탐조대() -> bool:
	await _boot()
	_only("hide")
	var h := L._hide_at(INF)
	ok(h != Vector2.INF, "들녘에 탐조대가 있음")
	_stand(h, 30.0)
	_go(1.5)
	eq(L.now(), "", "멀면 안 뜸")
	_stand(h, 7.0)
	_go(1.0)
	eq(_said(), _line("hide", "go"), "가까이 가면 뜸")
	await _putting_off("hide")
	_stand(h, 0.0)
	w.hide = "hide"
	_go(0.1)
	eq(_said(), _line("hide", "sit"), "안에 들어가면 앉기")
	eq(ui.tutorial.coach.target, ui.walkbar.buttons.find_child("Sit", true, false), "기다리기 단추를 가리킴")
	w.hide = ""
	_go(0.1)
	eq(_said(), _line("hide", "go"), "나가면 앞 걸음으로")
	w.hide = "hide"
	w.set_sit(true)
	await frames(1)
	_go(1.0)
	eq(_said(), _line("hide", "wait"), "앉으면 무슨 일이 되는지")
	_go(4.0)
	ok(L.done("hide"), "4초 기다리면 끝남")
	_go(3.0)
	_only("hide")
	L._les().done.erase("hide")
	L._own.sit = 0.0
	_go(5.0)
	ok(L.done("hide"), "안내 없이 스스로 앉아도 해 본 것")
	await _end()
	return true


func test_쌍안경() -> bool:
	await _boot()
	_only("binoc")
	var a := _bird(5.0)
	_go(1.5)
	eq(L.now(), "", "맨눈으로 볼 거리면 안 뜸")
	a.queue_free()
	await frames(1)
	_bird(15.0)
	_go(1.0)
	eq(_said(), _line("binoc", "raise"), "먼 이웃이 앞에 있으면 뜸")
	await _putting_off("binoc")
	w.set_binoc(true)
	_go(0.1)
	eq(_said(), _line("binoc", "watch"), "들면 바라보기")
	w.look_sp = "wfgoose"
	_go(1.3)
	_finished("binoc")
	await _end()
	return true


func test_사진() -> bool:
	await _boot()
	_only("photo")
	Game.release = Release.all_open()
	ui.relayout()
	ui.tutorial.set_process(false)
	_bird(8.0)
	_go(1.0)
	eq(_said(), _line("photo", "raise"), "이웃이 가까우면 뜸")
	eq(ui.tutorial.coach.target, ui.walkbar.buttons.find_child("Camera", true, false), "사진기 단추를 가리킴")
	await _putting_off("photo")
	w.set_cam(true)
	await frames(2)
	_go(0.1)
	eq(_said(), _line("photo", "shoot"), "들면 찍기")
	Bus.photo.emit({"none": true})
	_go(0.1)
	eq(_said(), _line("photo", "shoot"), "아무도 없는 사진은 세지 않음")
	Bus.photo.emit({"sp": "wfgoose", "stars": 2})
	_go(0.1)
	eq(_said(), _line("photo", "stars"), "별의 뜻")
	# 방금 찍은 사진의 카드와 겹치지 않음(폰과 PC)
	var rig := main.get_node("Photo") as PhotoRig
	for kind in [UiLayout.PHONE, UiLayout.PC]:
		UiLayout.override_kind = kind
		ui.relayout()
		ui.tutorial.set_process(false)
		rig._layout()
		rig._show_card({"sp": "wfgoose", "st": 2, "tip": "조금 더 가까이 가 봐요.", "kept": {}}, rig._blank(Vector2i(300, 200)))
		await frames(2)
		_go(0.1)
		await frames(1)
		_go(0.1)
		ok(rig.card.is_visible_in_tree(), str(kind) + ": 사진 카드가 떠 있음")
		var pr := ui.tutorial.get_global_rect()
		var cr := rig.card.get_global_rect()
		ok(not pr.intersects(cr), "%s: 종이와 사진 카드가 겹치지 않음 %s %s" % [kind, pr, cr])
		ok(not pr.intersects(rig.shutter_btn.get_global_rect()) and not pr.intersects(rig.close_btn.get_global_rect()), str(kind) + ": 셔터와 내리기를 덮지 않음")
		ok(rig._over_ui(pr.get_center()), str(kind) + ": 종이를 누른 것은 찍기가 아님")
	UiLayout.override_kind = UiLayout.PHONE
	ui.relayout()
	ui.tutorial.set_process(false)
	w.set_cam(false)
	_go(0.1)
	eq(_said(), _line("photo", "stars"), "사진기를 내려도 돌아가지 않음")
	_hit_btn(UiTutorialWords.BTN_NEXT)
	eq(_said(), _line("photo", "album"), "사진첩")
	eq(ui.tutorial.coach.target, ui.top.find_child("Screen_album", true, false), "사진첩 단추를 가리킴")
	ui.open_album()
	_go(0.1)
	ui.album.close()
	_go(0.1)
	_finished("photo")
	await _end()
	Game.release = Release.load_file()
	return true


# ---------------------------------------------------------------- 가꾸기

func test_되돌리기() -> bool:
	await _boot()
	_only("undo")
	Game.state.money = 100
	await _tend_mode()
	_go(1.0)
	eq(L.now(), "", "칠하기 전에는 안 뜸")
	_use({"t": "tile", "id": "marsh"}, ["paddy"])
	_go(1.0)
	eq(_said(), _line("undo", "undo"), "칠한 바로 뒤에 뜸")
	eq(ui.tutorial.coach.target, ui.tools.undo_btn, "되돌리기를 가리킴")
	# 저장을 다시 열면 되돌릴 붓이 없으므로(가꾸는 화면이 붓을 비움) 칠하기부터
	await _putting_off("undo", _line("undo", "paint"))
	_use({"t": "tile", "id": "marsh"}, ["paddy"])
	_go(0.1)
	eq(_said(), _line("undo", "undo"), "다시 칠하면 되돌리기")
	ui.tools.undo_btn.pressed.emit()
	await frames(1)
	_go(0.1)
	eq(_said(), _line("undo", "turn"), "되돌리면 판 돌리기")
	tend.turn(0.4)
	_go(0.1)
	_finished("undo")
	# 다시 해 볼 때는 칠하기부터
	await _from_list("undo", true)
	eq(_said(), _line("undo", "paint"), "다시 해 보면 칠하기부터")
	await _end()
	return true


func test_돌봄() -> bool:
	await _boot()
	_only("care")
	Game.state.money = 3
	await _tend_mode()
	(ui.tools.find_child("Tab_care", true, false) as Button).pressed.emit()
	await frames(1)
	_go(1.0)
	eq(L.now(), "", "돈이 모자라면 안 뜸")
	ok(L.cannot("care").contains("6"), "얼마가 있어야 하는지: " + L.cannot("care"))
	Game.state.money = 50
	_go(1.0)
	eq(_said(), "물꼬, 쉴 자리 가운데 하나를 골라요.", "돌봄을 열면 뜸")
	await _putting_off("care")
	tend.set_tool_dict({"t": "item", "id": "rest"})
	_go(0.1)
	eq(_said(), _line("care", "rest"), "쉴 자리를 들었을 때의 말")
	tend.set_tool_dict({"t": "item", "id": "watergate"})
	_go(0.1)
	eq(_said(), _line("care", "watergate"), "물꼬를 들었을 때의 말")
	_use({"t": "item", "id": "watergate"}, ["paddy"])
	_go(0.1)
	_finished("care")
	await _end()
	return true


func test_꾸밈() -> bool:
	await _boot()
	_only("decor")
	Game.state.money = 50
	await _tend_mode()
	(ui.tools.find_child("Tab_decor", true, false) as Button).pressed.emit()
	await frames(1)
	_go(1.0)
	eq(_said(), "가장 싼 싸리 울타리를 골라 봐요.", "꾸밈을 열면 뜸")
	eq(ui.tutorial.coach.target, ui.tools.find_child("Chip_fence", true, false), "가장 싼 것을 가리킴")
	await _putting_off("decor")
	_use({"t": "decor", "id": "fence"}, [])
	_go(0.1)
	eq(_said(), _line("decor", "kinds"), "놓으면 초록과 갈색의 뜻")
	_hit_btn(UiTutorialWords.BTN_GOT)
	_finished("decor")
	await _end()
	return true


func _wait_chip() -> void:
	for i in 600:
		if L._hint_chip() != null:
			return
		await frames(1)


func test_귀띔() -> bool:
	await _boot()
	_only("hint")
	Game.state.money = 200
	await _tend_mode()
	_go(1.0)
	eq(L.now(), "", "귀띔을 보기 전에는 안 뜸")
	ui.state.ai_open = true
	# 셈이 끝나 귀띔 단추가 나온 이웃을 찾음
	for sp in L._hint_list():
		ui.state.sel_sp = sp
		ui.refresh()
		await frames(2)
		for i in 600:
			if not bool(ui.ai._exp.busy):
				break
			await frames(1)
		ui.refresh()
		if L._hint_chip() != null:
			break
	ok(L._hint_chip() != null, "귀띔 단추가 있는 이웃")
	if L._hint_chip() == null:
		await _end()
		return true
	_go(1.0)
	eq(_said(), _line("hint", "chip"), "귀띔 단추가 나오면 뜸")
	await _putting_off("hint")
	var chip := L._hint_chip()
	eq(ui.tutorial.coach.target, chip, "귀띔 단추를 가리킴")
	var tool: Dictionary = chip.get_meta("tool")
	chip.pressed.emit()
	await frames(1)
	_go(0.1)
	eq(_said(), _line("hint", "paint"), "누르면 땅 칠하기")
	tend.set_tool_dict({})
	_go(0.1)
	eq(_said(), _line("hint", "open"), "도구를 내려놓으면 앞 걸음으로(폰은 예보가 닫힘)")
	ui.state.ai_open = true
	ui.refresh()
	_go(0.1)
	eq(_said(), _line("hint", "chip"), "예보를 열면 귀띔 단추")
	L._hint_chip().pressed.emit()
	_use(tool, [])
	_go(0.1)
	_finished("hint")
	await _end()
	return true
